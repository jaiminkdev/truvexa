import { NextResponse } from "next/server";
import { createServerClient } from "@supabase/ssr";

export async function proxy(request) {
  let response = NextResponse.next({ request });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll();
        },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value }) => request.cookies.set(name, value));
          response = NextResponse.next({ request });
          cookiesToSet.forEach(({ name, value, options }) =>
            response.cookies.set(name, value, options)
          );
        }
      }
    }
  );

  // Refresh the session and reject Auth sessions revoked by a Master Admin.
  const { data: { user } } = await supabase.auth.getUser();

  if (user) {
    const { data: sessionValid, error } = await supabase.rpc("is_current_auth_session_valid");

    if (error) {
      return new NextResponse("Session verification is temporarily unavailable.", { status: 503 });
    }

    if (!sessionValid) {
      await supabase.auth.signOut({ scope: "local" });
      const redirectResponse = NextResponse.redirect(new URL("/login?reason=session-ended", request.url));
      response.cookies.getAll().forEach(({ name, value, ...options }) =>
        redirectResponse.cookies.set(name, value, options)
      );
      return redirectResponse;
    }
  }

  return response;
}

export const config = {
  matcher: [
    "/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)"
  ]
};

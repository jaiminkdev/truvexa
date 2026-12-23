import { NextResponse } from "next/server";
import { createClient } from "@/lib/supabase/server";
import { ensureMyProfile } from "@/lib/auth/profile-recovery";

export async function GET(request) {
  const { searchParams, origin } = new URL(request.url);
  const code = searchParams.get("code");
  const tokenHash = searchParams.get("token_hash");
  const type = searchParams.get("type");
  const requestedNext = searchParams.get("next") || "/company-setup";
  const target = new URL(requestedNext, origin);
  const next = target.origin === origin ? target : new URL("/company-setup", origin);
  const supportedOtpTypes = new Set(["signup", "email", "email_change", "invite", "magiclink", "recovery"]);

  if (code || tokenHash) {
    const supabase = await createClient();
    const result = code
      ? await supabase.auth.exchangeCodeForSession(code)
      : supportedOtpTypes.has(type)
        ? await supabase.auth.verifyOtp({ token_hash: tokenHash, type })
        : { error: new Error("Unsupported confirmation type") };

    if (!result.error) {
      await ensureMyProfile(supabase, result.data?.user?.id);
      return NextResponse.redirect(next);
    }
  }

  if (type === "recovery" || next.pathname === "/reset-password") {
    const resetTarget = next.pathname === "/reset-password"
      ? next
      : new URL("/reset-password", origin);
    return NextResponse.redirect(resetTarget);
  }

  return NextResponse.redirect(`${origin}/login?error=confirmation`);
}

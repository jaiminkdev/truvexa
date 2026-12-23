import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { JoinCompanyForm } from "@/features/auth/components/join-company-form";
import { LogoutButton } from "@/features/auth/components/logout-button";
import { ensureMyProfile } from "@/lib/auth/profile-recovery";

export default async function JoinCompanyPage({ searchParams }) {
  const { invite } = await searchParams;
  const token = typeof invite === "string" ? invite : "";
  const validToken = /^[0-9a-fA-F]{64}$/.test(token);
  const supabase = await createClient();
  let invitationResult = { data: false, error: null };
  if (validToken) {
    try {
      invitationResult = await supabase.rpc("is_company_invitation_valid", { p_token: token });
    } catch (error) {
      invitationResult = { data: false, error };
    }
  }
  const invitationValid = !invitationResult.error && invitationResult.data === true;
  const { data: { user } } = await supabase.auth.getUser();

  if (!invitationValid) {
    const message = invitationResult.error
      ? "Unable to verify this invitation. Please retry or contact the Master Admin."
      : "This invitation is invalid, expired or already used. Request a new link from the Master Admin.";
    return (
      <main className="flex min-h-screen items-center justify-center px-4 py-10">
        <section className="card w-full max-w-md p-7 sm:p-8">
          <Brand />
          <h1 className="mt-8 text-2xl font-bold text-black">Accept invitation</h1>
          <p role="alert" className="notice-error mt-5 p-3 text-sm">{message}</p>
          <Link href="/login" className="mt-5 block text-center text-sm font-semibold text-[#009B59]">Back to sign in</Link>
        </section>
      </main>
    );
  }

  const loginHref = `/login?invite=${encodeURIComponent(token)}`;
  const registerHref = `/register?invite=${encodeURIComponent(token)}`;

  if (!user) {
    return (
      <main className="flex min-h-screen items-center justify-center px-4 py-10">
        <section className="card w-full max-w-md p-7 sm:p-8">
          <Brand />
          <h1 className="mt-8 text-2xl font-bold text-black">Accept company invitation</h1>
          <p className="mt-2 text-sm leading-6 text-[#687B70]">Sign in to join, or create an account with this invitation.</p>
          <div className="mt-6 grid gap-3">
            <Link className="btn w-full text-center" href={loginHref}>I have an account · Sign in</Link>
            <Link className="btn-secondary w-full text-center" href={registerHref}>New to Truvexa · Create account</Link>
          </div>
          <p className="mt-5 text-center text-xs leading-5 text-[#687B70]">Single-use invitation · Expires in 1 hour.</p>
        </section>
      </main>
    );
  }

  await ensureMyProfile(supabase, user.id);

  const { data: membership, error } = await supabase
    .from("company_members")
    .select("id")
    .eq("user_id", user.id)
    .eq("status", "active")
    .maybeSingle();

  if (error) throw new Error(`Unable to check company membership: ${error.message}`);
  if (membership) redirect("/dashboard");

  return (
    <main className="flex min-h-screen items-center justify-center px-4 py-10">
      <section className="card w-full max-w-md p-7 sm:p-8">
        <Brand />
        <h1 className="mt-8 text-2xl font-bold text-black">Join your company</h1>
        <p className="mt-2 text-sm leading-6 text-[#687B70]">Join as a Manager or Salesman using the invited email.</p>
        <JoinCompanyForm token={token} email={user.email || ""} />
        <div className="mt-4 flex justify-center"><LogoutButton redirectTo={loginHref} /></div>
        <p className="mt-5 text-center text-xs leading-5 text-[#687B70]">Single-use link · Expires in 1 hour.</p>
      </section>
    </main>
  );
}

function Brand() {
  return <Link href="/" className="flex items-center gap-3 font-bold text-[#142B20]"><span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#00B86B] text-lg text-white">T</span> Truvexa</Link>;
}

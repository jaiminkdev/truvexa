import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { RegisterForm } from "@/features/auth/components/register-form";

export default async function RegisterPage({ searchParams }) {
  const { invite } = await searchParams;
  const invitationToken = typeof invite === "string" ? invite : null;
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  if (user) {
    if (invitationToken) redirect(`/join?invite=${encodeURIComponent(invitationToken)}`);

    const { data: membership, error } = await supabase
      .from("company_members")
      .select("id")
      .eq("user_id", user.id)
      .eq("status", "active")
      .maybeSingle();

    if (error) throw new Error(`Unable to check your company membership: ${error.message}`);
    redirect(membership ? "/dashboard" : "/company-setup");
  }

  if (invitationToken) {
    let invitationValidation;
    try {
      invitationValidation = await supabase.rpc("is_company_invitation_valid", {
        p_token: invitationToken
      });
    } catch (error) {
      invitationValidation = { data: false, error };
    }
    const { data: invitationValid, error } = invitationValidation;

    if (error || invitationValid !== true) {
      return (
        <div className="card p-7 sm:p-8">
          <Link href="/" className="flex items-center gap-3 font-bold"><span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#00B86B] text-lg text-white">T</span> Truvexa</Link>
          <h1 className="mt-8 text-2xl font-bold">Invitation required</h1>
          <p role="alert" className="notice-error mt-5 p-3 text-sm">
            {error ? "Unable to verify this invitation. Please retry." : "This invitation is invalid, expired or already used. Request a new link from the Master Admin."}
          </p>
          <Link className="mt-5 block text-center text-sm font-semibold text-[#009B59]" href={`/join?invite=${encodeURIComponent(invitationToken)}`}>Return to invitation</Link>
        </div>
      );
    }
  }

  const signInHref = invitationToken
    ? `/login?invite=${encodeURIComponent(invitationToken)}`
    : "/login";

  return (
    <div className="card p-7 sm:p-8">
      <Link href="/" className="flex items-center gap-3 font-bold"><span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#00B86B] text-lg text-white">T</span> Truvexa</Link>
      <h1 className="mt-8 text-2xl font-bold">Create your account</h1>
      <p className="mt-2 text-sm text-[#687B70]">{invitationToken ? "Create an account to accept your company invitation." : "Create an account to set up your company."}</p>
      <RegisterForm invitationToken={invitationToken} />
      <p className="mt-5 text-center text-sm text-[#687B70]">Have an account? <Link className="font-semibold text-[#009B59]" href={signInHref}>{invitationToken ? "Sign in to join" : "Sign in"}</Link></p>
    </div>
  );
}

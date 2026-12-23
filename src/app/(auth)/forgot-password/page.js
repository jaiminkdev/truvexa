import Link from "next/link";
import { ForgotPasswordForm } from "@/features/auth/components/forgot-password-form";

export default async function ForgotPasswordPage({ searchParams }) {
  const { invite } = await searchParams;
  const invitationToken = typeof invite === "string" ? invite : null;
  const signInHref = invitationToken
    ? `/login?invite=${encodeURIComponent(invitationToken)}`
    : "/login";

  return (
    <div className="card p-7 sm:p-8">
      <Link href="/" className="font-bold">Truvexa</Link>
      <h1 className="mt-8 text-2xl font-bold">Reset your password</h1>
      <ForgotPasswordForm invitationToken={invitationToken} />
      <Link href={signInHref} className="mt-5 block text-center text-sm text-[#009B59]">Back to sign in</Link>
    </div>
  );
}

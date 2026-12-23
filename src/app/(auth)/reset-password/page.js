import Link from "next/link";
import { ResetPasswordForm } from "@/features/auth/components/reset-password-form";

export default async function ResetPasswordPage({ searchParams }) {
  const { invite } = await searchParams;
  const invitationToken = typeof invite === "string" ? invite : null;

  return (
    <div className="card p-7 sm:p-8">
      <Link href="/" className="font-bold">Truvexa</Link>
      <h1 className="mt-8 text-2xl font-bold">Choose a new password</h1>
      <ResetPasswordForm invitationToken={invitationToken} />
    </div>
  );
}

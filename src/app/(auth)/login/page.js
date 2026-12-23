import Link from "next/link";
import { LoginForm } from "@/features/auth/components/login-form";

export default async function LoginPage({ searchParams }) {
  const { invite, error, reason } = await searchParams;
  const invitationToken = typeof invite === "string" ? invite : null;
  const inviteQuery = invitationToken ? `?invite=${encodeURIComponent(invitationToken)}` : "";
  const registerHref = invitationToken
    ? `/register${inviteQuery}`
    : "/register";
  return (
    <div className="card p-7 sm:p-8">
      <Brand />
      <h1 className="mt-8 text-2xl font-bold">Welcome back</h1>
      {error === "confirmation" && <p role="alert" className="notice-error mt-5 p-3 text-sm">Confirmation link invalid or expired. Request a new email.</p>}
      {reason === "session-ended" && <p role="status" className="notice-info mt-5 p-3 text-sm">Your session ended. Sign in again to continue.</p>}
      <LoginForm invitationToken={invitationToken} />
      <div className="mt-5 flex flex-wrap items-center justify-between gap-x-4 gap-y-2 text-sm">
        <Link className="text-[#009B59] hover:underline" href={`/forgot-password${inviteQuery}`}>Forgot password?</Link>
        <Link className="text-[#009B59] hover:underline" href={registerHref}>New to Truvexa? Create account</Link>
      </div>
    </div>
  );
}

function Brand() {
  return <Link href="/" className="flex items-center gap-3 font-bold"><span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#00B86B] text-lg text-white">T</span> Truvexa</Link>;
}

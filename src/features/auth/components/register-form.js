"use client";

import { useState } from "react";
import Link from "next/link";
import { createClient } from "@/lib/supabase/client";

export function RegisterForm({ invitationToken }) {
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  async function handleSubmit(event) {
    event.preventDefault();
    setLoading(true);
    setMessage("");
    setError("");

    try {
      const next = invitationToken
        ? `/join?invite=${encodeURIComponent(invitationToken)}`
        : "/company-setup";
      const emailRedirectTo = new URL("/auth/callback", process.env.NEXT_PUBLIC_APP_URL || window.location.origin);
      emailRedirectTo.searchParams.set("next", next);

      const supabase = createClient();
      const { data, error } = await supabase.auth.signUp({
        email,
        password,
        options: {
          data: { full_name: name },
          emailRedirectTo: emailRedirectTo.toString()
        }
      });

      if (error) {
        setError(error.code === "user_already_exists"
          ? "An account may already exist for this email. Sign in or reset your password to continue."
          : error.message);
        return;
      }

      if (data.session) {
        window.location.assign(next);
        return;
      }

      setMessage("If this is a new account, check your email to confirm it. Already registered? Sign in or reset your password.");
    } catch {
      setError("Unable to create the account. Check your connection and try again.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="mt-7 space-y-4">
      <label className="block text-sm font-medium">Full name
        <input className="field mt-2" required maxLength={100} value={name} onChange={e => setName(e.target.value)} placeholder="Your name" />
      </label>
      <label className="block text-sm font-medium">Work email
        <input className="field mt-2" type="email" autoComplete="email" required value={email} onChange={e => setEmail(e.target.value)} placeholder="you@company.com" />
      </label>
      <label className="block text-sm font-medium">Password
        <input className="field mt-2" type="password" autoComplete="new-password" minLength={8} required value={password} onChange={e => setPassword(e.target.value)} placeholder="At least 8 characters" />
      </label>
      {error && <p role="alert" className="notice-error p-3 text-sm">{error}</p>}
      {message && <div className="notice-info p-3 text-sm">{message} <Link className="font-semibold underline" href={invitationToken ? `/login?invite=${encodeURIComponent(invitationToken)}` : "/login"}>Sign in</Link> · <Link className="font-semibold underline" href={invitationToken ? `/forgot-password?invite=${encodeURIComponent(invitationToken)}` : "/forgot-password"}>Forgot password?</Link></div>}
      <button className="btn w-full" disabled={loading}>{loading ? "Creating account..." : "Create account"}</button>
    </form>
  );
}

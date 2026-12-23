"use client";

import { useState } from "react";
import { createClient } from "@/lib/supabase/client";

export function ForgotPasswordForm({ invitationToken }) {
  const [email, setEmail] = useState("");
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  async function submit(event) {
    event.preventDefault();
    setLoading(true);
    setError("");
    setMessage("");

    try {
      const supabase = createClient();
      const next = invitationToken
        ? `/reset-password?invite=${encodeURIComponent(invitationToken)}`
        : "/reset-password";
      const redirectTo = new URL("/auth/callback", process.env.NEXT_PUBLIC_APP_URL || window.location.origin);
      redirectTo.searchParams.set("next", next);
      const { error } = await supabase.auth.resetPasswordForEmail(email, { redirectTo: redirectTo.toString() });

      if (error) setError(error.message);
      else setMessage("If the account exists, a reset link was sent.");
    } catch {
      setError("Unable to send the reset link. Check your connection and try again.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <form onSubmit={submit} className="mt-7 space-y-4">
      <label className="block text-sm font-medium">Email address
        <input className="field mt-2" type="email" required value={email} onChange={e => setEmail(e.target.value)} placeholder="you@company.com" />
      </label>
      {error && <p role="alert" className="text-error text-sm">{error}</p>}
      {message && <p className="notice-success p-3 text-sm">{message}</p>}
      <button className="btn w-full" disabled={loading}>{loading ? "Sending..." : "Send reset link"}</button>
    </form>
  );
}

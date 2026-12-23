"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";

export function ResetPasswordForm({ invitationToken }) {
  const router = useRouter();
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [sessionState, setSessionState] = useState("checking");
  const [loading, setLoading] = useState(false);
  const forgotPasswordHref = invitationToken
    ? `/forgot-password?invite=${encodeURIComponent(invitationToken)}`
    : "/forgot-password";

  useEffect(() => {
    let active = true;

    async function verifySession() {
      try {
        const supabase = createClient();
        const { data: { user }, error: sessionError } = await supabase.auth.getUser();
        if (!active) return;

        if (user) {
          setSessionState("ready");
        } else if (sessionError?.name === "AuthRetryableFetchError") {
          setSessionState("unavailable");
        } else {
          setSessionState("expired");
        }
      } catch {
        if (active) setSessionState("unavailable");
      }
    }

    verifySession();
    return () => { active = false; };
  }, []);

  async function submit(event) {
    event.preventDefault();
    if (sessionState !== "ready") return;
    setLoading(true);
    setError("");

    try {
      const supabase = createClient();
      const { error } = await supabase.auth.updateUser({ password });

      if (error) {
        setError(error.message);
        return;
      }

      const destination = invitationToken
        ? `/join?invite=${encodeURIComponent(invitationToken)}`
        : "/dashboard";
      router.replace(destination);
      router.refresh();
    } catch {
      setError("Unable to update your password. Check your connection and try again.");
    } finally {
      setLoading(false);
    }
  }

  if (sessionState === "checking") {
    return <p role="status" className="mt-7 text-sm text-[#687B70]">Checking reset link...</p>;
  }

  if (sessionState === "expired") {
    return (
      <div className="mt-7 space-y-4">
        <p role="alert" className="notice-error p-3 text-sm">This reset link is invalid or expired. Request a new one.</p>
        <Link className="btn w-full" href={forgotPasswordHref}>Request a new reset link</Link>
      </div>
    );
  }

  if (sessionState === "unavailable") {
    return (
      <div className="mt-7 space-y-4">
        <p role="alert" className="notice-error p-3 text-sm">Unable to verify the reset link. Check your connection and reload this page.</p>
        <Link className="btn-secondary block w-full text-center" href={forgotPasswordHref}>Back</Link>
      </div>
    );
  }

  return (
    <form onSubmit={submit} className="mt-7 space-y-4">
      <label className="block text-sm font-medium">New password
        <input className="field mt-2" type="password" autoComplete="new-password" minLength={8} required value={password} onChange={e => setPassword(e.target.value)} />
      </label>
      {error && <p role="alert" className="text-error text-sm">{error}</p>}
      <button className="btn w-full" disabled={loading}>{loading ? "Updating..." : "Update password"}</button>
    </form>
  );
}

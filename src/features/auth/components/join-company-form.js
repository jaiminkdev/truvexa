"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { acceptCompanyInvitation } from "@/app/join/actions";

export function JoinCompanyForm({ token, email }) {
  const router = useRouter();
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  async function submit(event) {
    event.preventDefault();
    setLoading(true);
    setError("");

    try {
      const result = await acceptCompanyInvitation(token);
      if (result.status === "error") {
        setError(result.message);
        return;
      }

      router.replace("/dashboard");
      router.refresh();
    } catch {
      setError("Unable to accept the invitation. Check your connection and try again.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <form onSubmit={submit} className="mt-6 space-y-4">
      <div className="rounded-xl border border-[#DDEFE4] bg-[#F7FDF9] p-4 text-sm">
        <p className="text-[#687B70]">Signed in as</p>
        <p className="mt-1 break-all font-semibold text-[#142B20]">{email}</p>
      </div>
      {error && <p role="alert" className="notice-error p-3 text-sm">{error}</p>}
      <button className="btn w-full" disabled={loading}>{loading ? "Joining..." : "Accept invitation"}</button>
    </form>
  );
}

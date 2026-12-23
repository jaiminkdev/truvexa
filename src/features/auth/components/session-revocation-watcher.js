"use client";

import { useEffect } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";

export function SessionRevocationWatcher() {
  const router = useRouter();

  useEffect(() => {
    const supabase = createClient();
    let checking = false;
    let terminated = false;

    async function checkSession() {
      if (checking || terminated || document.visibilityState === "hidden") return;
      checking = true;

      const { data: valid, error } = await supabase.rpc("is_current_auth_session_valid");

      if (!error && valid === false) {
        terminated = true;
        await supabase.auth.signOut({ scope: "local" });
        router.replace("/login?reason=session-ended");
        router.refresh();
      }

      checking = false;
    }

    const intervalId = window.setInterval(checkSession, 15000);
    document.addEventListener("visibilitychange", checkSession);

    return () => {
      window.clearInterval(intervalId);
      document.removeEventListener("visibilitychange", checkSession);
    };
  }, [router]);

  return null;
}

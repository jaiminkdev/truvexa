const reportedFailures = new Set();

function warnOnce(key, message) {
  if (reportedFailures.has(key)) return;
  reportedFailures.add(key);
  console.warn(message);
}

export async function ensureMyProfile(supabase, userId) {
  if (!userId) return false;

  try {
    const { data: profile, error: lookupError } = await supabase
      .from("profiles")
      .select("id")
      .eq("id", userId)
      .maybeSingle();

    if (!lookupError && profile) return true;

    const { error } = await supabase.rpc("ensure_my_profile");
    if (!error) return true;

    const code = error.code || "unknown";
    const message = error.message || "No database error details were returned.";
    const missingRpc = code === "PGRST202" || code === "42883";
    warnOnce(
      `${code}:${message}`,
      missingRpc
        ? `Profile is missing and ensure_my_profile is unavailable (${code}). Apply supabase/migrations/202612180002_auth_profile_invitation_recovery.sql to restore it.`
        : `Authenticated profile recovery failed (${code}): ${message}`
    );
  } catch (error) {
    const message = error instanceof Error ? error.message : "Unexpected recovery error";
    warnOnce(`unexpected:${message}`, `Authenticated profile recovery failed: ${message}`);
  }

  return false;
}

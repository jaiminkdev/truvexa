import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { ensureMyProfile } from "@/lib/auth/profile-recovery";

export async function requireUser() {
  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();

  if (error || !user) redirect("/login");
  return { supabase, user };
}

export async function getCurrentMembership() {
  const { supabase, user } = await requireUser();

  const { data: membership, error } = await supabase
    .from("company_members")
    .select("id, company_id, role_id, status, roles(key, name)")
    .eq("user_id", user.id)
    .eq("status", "active")
    .maybeSingle();

  if (error) throw new Error(`Unable to load company membership: ${error.message}`);
  return { supabase, user, membership };
}

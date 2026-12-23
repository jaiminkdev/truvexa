import { getCurrentMembership } from "@/lib/auth/session";

export async function requirePermission(permissionKey) {
  const { supabase, user, membership } = await getCurrentMembership();

  if (!membership) {
    const error = new Error("Company setup is required.");
    error.code = "COMPANY_SETUP_REQUIRED";
    throw error;
  }

  const { data, error } = await supabase.rpc("has_company_permission", {
    p_company_id: membership.company_id,
    p_permission_key: permissionKey
  });

  if (error) throw new Error(`Permission check failed: ${error.message}`);
  if (!data) {
    const forbidden = new Error("You do not have permission to perform this action.");
    forbidden.code = "FORBIDDEN";
    throw forbidden;
  }

  return { supabase, user, membership };
}

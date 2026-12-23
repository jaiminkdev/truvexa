import { redirect } from "next/navigation";
import { requireUser } from "@/lib/auth/session";
import { LogoutButton } from "@/features/auth/components/logout-button";
import { SessionRevocationWatcher } from "@/features/auth/components/session-revocation-watcher";
import { DashboardNavigation } from "@/features/dashboard/components/dashboard-navigation";
import { getRoleDisplayName } from "@/lib/roles/labels";
import { ensureMyProfile } from "@/lib/auth/profile-recovery";

export default async function DashboardLayout({ children }) {
  const { supabase, user } = await requireUser();
  await ensureMyProfile(supabase, user.id);

  const { data: membership, error } = await supabase
    .from("company_members")
    .select("company_id, role_id, roles(key,name)")
    .eq("user_id", user.id)
    .eq("status", "active")
    .maybeSingle();

  if (error) throw new Error(`Unable to load workspace: ${error.message}`);
  if (!membership) redirect("/company-setup");

  const { data: rolePermissions, error: permissionsError } = await supabase
    .from("role_permissions")
    .select("permissions(key)")
    .eq("company_id", membership.company_id)
    .eq("role_id", membership.role_id);

  if (permissionsError) throw new Error(`Unable to load workspace permissions: ${permissionsError.message}`);
  const allowedPermissions = rolePermissions.map(({ permissions }) => permissions.key);

  const { data: company, error: companyError } = await supabase
    .from("companies")
    .select("name")
    .eq("id", membership.company_id)
    .single();

  if (companyError) throw new Error(`Unable to load company: ${companyError.message}`);

  return (
    <div className="min-h-screen lg:flex">
      <SessionRevocationWatcher />
      <aside className="hidden w-64 shrink-0 flex-col border-r border-[#DDEFE4] bg-white lg:flex">
        <div className="flex h-16 items-center gap-3 border-b border-[#DDEFE4] px-6">
          <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[#00B86B] text-lg font-bold text-white">T</span>
          <span className="text-lg font-bold text-[#142B20]">Truvexa</span>
        </div>
        <div className="px-4 py-5">
          <p className="mb-2 px-3 text-[11px] font-semibold uppercase tracking-widest text-[#687B70]">Workspace</p>
          <p className="truncate px-3 text-sm font-semibold text-[#142B20]">{company.name}</p>
        </div>
        <DashboardNavigation allowedPermissions={allowedPermissions} />
        <div className="border-t border-[#DDEFE4] p-4">
          <div className="flex items-center justify-between gap-2 px-2">
            <div className="min-w-0">
              <p className="truncate text-sm font-medium text-[#142B20]">{user.user_metadata?.full_name || user.email}</p>
              <p className="mt-0.5 text-xs font-semibold text-black">{getRoleDisplayName(membership.roles)}</p>
            </div>
            <LogoutButton />
          </div>
        </div>
      </aside>

      <div className="min-w-0 flex-1">
        <div className="lg:hidden">
          <DashboardNavigation mobile allowedPermissions={allowedPermissions} />
          <div className="flex items-center justify-between gap-3 border-b border-[#DDEFE4] bg-white px-4 py-3">
            <div className="min-w-0">
              <p className="truncate text-sm font-semibold text-[#142B20]">{user.user_metadata?.full_name || user.email}</p>
              <p className="truncate text-xs text-black">{company.name} · {getRoleDisplayName(membership.roles)}</p>
            </div>
            <LogoutButton />
          </div>
        </div>
        <main className="p-5 sm:p-8">{children}</main>
      </div>
    </div>
  );
}

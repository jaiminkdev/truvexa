import { redirect } from "next/navigation";
import { Building2, CircleDollarSign, Users } from "lucide-react";
import { getCurrentMembership } from "@/lib/auth/session";
import { CompanyPreferencesForm, CompanyProfileForm, DefaultRolePermissionsForm, EmployeeInvitationForm, ForceSignOutForm } from "@/features/companies/components/settings-forms";
import { getRoleDisplayName } from "@/lib/roles/labels";

const roleDescriptions = {
  owner: "Company administration.",
  manager: "Broad operational access.",
  salesman: "Sales-focused access to assigned business areas."
};

function SectionCard({ icon: Icon, title, description, children }) {
  return (
    <section className="card overflow-hidden">
      <div className="flex items-start gap-3 border-b border-[#DDEFE4] px-5 py-4 sm:px-6">
        <span className="mt-0.5 rounded-lg bg-[#DDF8EA] p-2 text-[#009B59]"><Icon size={18} aria-hidden="true" /></span>
        <div>
          <h2 className="font-semibold text-black">{title}</h2>
          {description && <p className="mt-1 text-sm leading-5 text-[#687B70]">{description}</p>}
        </div>
      </div>
      <div className="p-5 sm:p-6">{children}</div>
    </section>
  );
}

export default async function SettingsPage() {
  const { supabase, membership } = await getCurrentMembership();
  if (!membership) redirect("/company-setup");

  const [
    { data: canViewSettings, error: viewError },
    { data: canManageSettings, error: manageError },
    { data: canInviteEmployees, error: inviteError },
    { data: canManageRolePermissions, error: rolePermissionsError }
  ] = await Promise.all([
    supabase.rpc("has_company_permission", {
      p_company_id: membership.company_id,
      p_permission_key: "settings.view"
    }),
    supabase.rpc("has_company_permission", {
      p_company_id: membership.company_id,
      p_permission_key: "settings.manage"
    }),
    supabase.rpc("has_company_permission", {
      p_company_id: membership.company_id,
      p_permission_key: "employees.manage"
    }),
    supabase.rpc("has_company_permission", {
      p_company_id: membership.company_id,
      p_permission_key: "permissions.manage"
    })
  ]);

  if (viewError || manageError || inviteError || rolePermissionsError) throw new Error("Unable to verify settings permissions.");

  if (!canViewSettings) {
    return (
      <section className="card mx-auto max-w-2xl p-7">
        <h1 className="text-xl font-bold text-black">Settings access required</h1>
        <p className="mt-2 text-sm leading-6 text-[#687B70]">You don’t have access to settings.</p>
      </section>
    );
  }

  const [companyResult, settingsResult, membersResult, activeMemberCountResult, rolesResult] = await Promise.all([
    supabase.from("companies").select("name,legal_name,email,phone,gstin,address_line_1,address_line_2,city,state,pincode").eq("id", membership.company_id).single(),
    supabase.from("company_settings").select("currency_code,tax_system,invoice_prefix").eq("company_id", membership.company_id).single(),
    supabase.from("company_members").select("id,status,role_id,roles(key,name)").eq("company_id", membership.company_id),
    supabase.from("company_members").select("id", { count: "exact", head: true }).eq("company_id", membership.company_id).eq("status", "active"),
    supabase.from("roles").select("id,key,name").eq("company_id", membership.company_id).order("created_at")
  ]);

  const queryError = companyResult.error || settingsResult.error || membersResult.error || activeMemberCountResult.error || rolesResult.error;
  if (queryError) throw new Error(`Unable to load settings: ${queryError.message}`);

  const rolePermissionData = canManageRolePermissions
    ? await Promise.all([
      supabase.from("permissions").select("key,description").order("description"),
      supabase.from("role_permissions").select("role_id,permissions(key)").eq("company_id", membership.company_id)
    ])
    : null;
  if (rolePermissionData?.some(result => result.error)) {
    const error = rolePermissionData.find(result => result.error)?.error;
    throw new Error(`Unable to load role permissions: ${error.message}`);
  }

  const editablePermissions = (rolePermissionData?.[0].data || []).filter(permission =>
    !["employees.manage", "permissions.manage"].includes(permission.key)
  );
  const selectedPermissionKeysByRole = new Map();
  for (const mapping of rolePermissionData?.[1].data || []) {
    const permissionKey = mapping.permissions?.key;
    if (!permissionKey) continue;
    const keys = selectedPermissionKeysByRole.get(mapping.role_id) || [];
    keys.push(permissionKey);
    selectedPermissionKeysByRole.set(mapping.role_id, keys);
  }

  const invitationsResult = canInviteEmployees
    ? await supabase.from("invitations").select("id,email,status,role_id,expires_at,created_at").eq("company_id", membership.company_id).order("created_at", { ascending: false }).limit(10)
    : { data: [], error: null };
  if (invitationsResult.error) throw new Error(`Unable to load employee invitations: ${invitationsResult.error.message}`);

  const membersForAdminResult = canInviteEmployees
    ? await supabase.rpc("list_company_members_for_admin")
    : { data: [], error: null };
  if (membersForAdminResult.error) {
    const rpcError = membersForAdminResult.error;
    const rpcCode = rpcError.code || "unknown code";
    const rpcMessage = rpcError.message || String(rpcError);
    const rpcDetails = [rpcError.details, rpcError.hint].filter(Boolean).join(" | ");
    console.warn(`Company session controls RPC failed (${rpcCode}): ${rpcMessage}${rpcDetails ? ` | ${rpcDetails}` : ""}`);
  }
  const sessionControlsUnavailableMessage = membersForAdminResult.error
    ? membersForAdminResult.error.code === "PGRST202" || membersForAdminResult.error.code === "42883"
      ? "Session controls are not installed yet. Apply migration 202612160006_invite_expiry_and_session_controls.sql, then retry."
      : "Session controls could not be loaded. Check the server log for the Supabase error." 
    : "";

  const activeMembers = membersResult.data.filter(member => member.status === "active");
  const userSessions = (membersForAdminResult.data || []).filter(member => member.role_key !== "owner");
  const roleCounts = activeMembers.reduce((counts, member) => {
    const roleKey = member.roles?.key || "other";
    counts[roleKey] = (counts[roleKey] || 0) + 1;
    return counts;
  }, {});

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <header className="mb-2">
        <h1 className="mt-1 text-2xl font-bold tracking-tight text-black">Settings</h1>
      </header>

      <SectionCard icon={Building2} title="Company profile" description="Company details.">
        <CompanyProfileForm company={companyResult.data} canManage={canManageSettings} />
      </SectionCard>

      <SectionCard icon={CircleDollarSign} title="Tax and invoice settings" description="Tax and invoice defaults.">
        <CompanyPreferencesForm settings={settingsResult.data} canManage={canManageSettings} />
      </SectionCard>

      <SectionCard icon={Users} title="Employees and access" description="Members, roles and invitations.">
        <div className="mb-5 grid gap-3 sm:grid-cols-2">
          <div className="rounded-xl border border-[#DDEFE4] bg-[#FFFFFF] p-4">
            <p className="text-sm text-[#687B70]">Active members</p>
            <p className="mt-1 text-2xl font-semibold text-[#142B20]">{activeMemberCountResult.count ?? 0}</p>
          </div>
          <div className="rounded-xl border border-[#DDEFE4] bg-[#FFFFFF] p-4">
            <p className="text-sm text-[#687B70]">Your role</p>
            <p className="mt-1 text-lg font-semibold text-black">{getRoleDisplayName(membership.roles)}</p>
          </div>
        </div>
        <h3 className="mb-3 text-sm font-semibold text-black">Roles</h3>
        <div className="grid gap-3 md:grid-cols-3">
          {rolesResult.data.map(role => (
            <div key={role.id} className="rounded-xl border border-[#DDEFE4] p-4">
              <div className="flex items-center justify-between gap-2">
                <p className="text-sm font-semibold text-black">{getRoleDisplayName(role)}</p>
                <span className="rounded-full bg-[#DDF8EA] px-2.5 py-1 text-xs font-semibold text-[#009B59]">{roleCounts[role.key] || 0} active</span>
              </div>
              <p className="mt-2 text-xs leading-5 text-[#687B70]">{roleDescriptions[role.key] || "Custom role."}</p>
            </div>
          ))}
        </div>
        {canManageRolePermissions && (
          <div className="mt-6 space-y-4 border-t border-[#DDEFE4] pt-6">
            <h3 className="text-sm font-semibold text-black">Role permissions</h3>
            {rolesResult.data.filter(role => ["manager", "salesman"].includes(role.key)).map(role => (
              <DefaultRolePermissionsForm
                key={role.id}
                role={role}
                permissions={editablePermissions}
                selectedKeys={selectedPermissionKeysByRole.get(role.id) || []}
              />
            ))}
          </div>
        )}
        {canInviteEmployees ? (
          <div className="mt-6 space-y-5 border-t border-[#DDEFE4] pt-6">
            <div>
              <h3 className="text-sm font-semibold text-black">User/staff sessions</h3>
              {sessionControlsUnavailableMessage ? (
                <p role="alert" className="notice-error mt-3 p-3 text-sm">{sessionControlsUnavailableMessage}</p>
              ) : (
                <div className="mt-3 divide-y divide-[#DDEFE4] rounded-xl border border-[#DDEFE4]">
                  {userSessions.length === 0 ? (
                    <p className="p-4 text-sm text-[#52677F]">No staff members yet.</p>
                  ) : userSessions.map(member => (
                    <div key={member.member_id} className="flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between">
                      <div className="min-w-0">
                        <p className="truncate text-sm font-semibold text-black">{member.full_name || member.email}</p>
                        {member.full_name ? <p className="truncate text-xs text-[#52677F]">{member.email}</p> : null}
                        <p className="mt-1 text-xs text-[#52677F]">{getRoleDisplayName({ key: member.role_key })}</p>
                      </div>
                      {member.has_active_sessions ? (
                        <ForceSignOutForm memberId={member.member_id} />
                      ) : (
                        <span className="text-xs text-[#52677F]">
                          {member.was_force_signed_out ? "Signed out" : "No active session"}
                        </span>
                      )}
                    </div>
                  ))}
                </div>
              )}
            </div>
            <div>
              <h3 className="text-sm font-semibold text-black">Invite an employee</h3>
              <p className="mt-1 text-sm text-[#687B70]">Invite a Manager or Salesman. Limits: 5 Managers and 15 Salesmen per company.</p>
            </div>
            <EmployeeInvitationForm />
            {invitationsResult.data.length > 0 && (
              <div>
                <h3 className="mb-3 text-sm font-semibold text-black">Recent invitations</h3>
                <div className="overflow-x-auto rounded-xl border border-[#DDEFE4]">
                  <table className="w-full min-w-[36rem] text-left text-sm">
                    <thead className="bg-[#F7FDF9] text-xs uppercase tracking-wide text-[#687B70]">
                      <tr><th className="px-4 py-3 font-semibold">Email</th><th className="px-4 py-3 font-semibold">Role</th><th className="px-4 py-3 font-semibold">Status</th><th className="px-4 py-3 font-semibold">Expires</th></tr>
                    </thead>
                    <tbody className="divide-y divide-[#DDEFE4]">
                      {invitationsResult.data.map(invitation => {
                        const role = rolesResult.data.find(item => item.id === invitation.role_id);
                        const expired = invitation.status === "pending" && new Date(invitation.expires_at) <= new Date();
                        const status = expired ? "Expired" : invitation.status;
                        return (
                          <tr key={invitation.id}>
                            <td className="px-4 py-3 font-medium text-[#142B20]">{invitation.email}</td>
                            <td className="px-4 py-3 text-[#687B70]">{getRoleDisplayName(role)}</td>
                            <td className="px-4 py-3 capitalize text-[#687B70]">{status}</td>
                            <td className="px-4 py-3 text-[#687B70]">{new Date(invitation.expires_at).toLocaleString("en-IN", { dateStyle: "short", timeStyle: "short" })}</td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              </div>
            )}
          </div>
        ) : (
          <p className="mt-4 rounded-lg bg-[#F7FDF9] p-3 text-sm leading-5 text-[#687B70]">Only Master Admins can invite employees.</p>
        )}
      </SectionCard>
    </div>
  );
}

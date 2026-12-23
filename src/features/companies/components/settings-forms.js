"use client";

import { useActionState, useEffect, useState } from "react";
import { useFormStatus } from "react-dom";
import { createEmployeeInvitation, forceSignOutCompanyMember, updateCompanyPreferences, updateCompanyProfile, updateDefaultRolePermissions } from "@/app/(dashboard)/settings/actions";

function SaveButton({ children }) {
  const { pending } = useFormStatus();
  return <button className="btn" type="submit" disabled={pending}>{pending ? "Saving..." : children}</button>;
}

function FormStatus({ state }) {
  if (!state) return null;
  const success = state.status === "success";

  return (
    <p
      role={success ? "status" : "alert"}
      aria-live="polite"
      className={`${success ? "notice-success" : "notice-error"} p-3 text-sm`}
    >
      {state.message}
    </p>
  );
}

function Field({ label, name, value = "", required = false, type = "text", maxLength, disabled = false }) {
  return (
    <label className="block text-sm font-medium text-black">
      {label}{required && <span className="ml-1 text-[#DC2626]" aria-hidden="true">*</span>}
      <input
        className="field mt-2"
        name={name}
        type={type}
        defaultValue={value || ""}
        required={required}
        maxLength={maxLength}
        disabled={disabled}
      />
    </label>
  );
}

export function CompanyProfileForm({ company, canManage }) {
  const [state, action] = useActionState(updateCompanyProfile, null);

  return (
    <form action={action} className="space-y-5">
      <div className="grid gap-5 sm:grid-cols-2">
        <Field label="Company / trading name" name="name" value={company.name} required maxLength={120} disabled={!canManage} />
        <Field label="Legal business name" name="legal_name" value={company.legal_name} maxLength={160} disabled={!canManage} />
        <Field label="Business email" name="email" value={company.email} type="email" disabled={!canManage} />
        <Field label="Business phone" name="phone" value={company.phone} maxLength={30} disabled={!canManage} />
        <Field label="GSTIN" name="gstin" value={company.gstin} maxLength={15} disabled={!canManage} />
        <Field label="PIN code" name="pincode" value={company.pincode} maxLength={12} disabled={!canManage} />
        <Field label="Address line 1" name="address_line_1" value={company.address_line_1} maxLength={180} disabled={!canManage} />
        <Field label="Address line 2" name="address_line_2" value={company.address_line_2} maxLength={180} disabled={!canManage} />
        <Field label="City" name="city" value={company.city} maxLength={100} disabled={!canManage} />
        <Field label="State" name="state" value={company.state} maxLength={100} disabled={!canManage} />
      </div>
      <div className="flex flex-col gap-3 border-t border-[#DDEFE4] pt-5 sm:flex-row sm:items-center sm:justify-between">
        <FormStatus state={state} />
        {canManage && <SaveButton>Save profile</SaveButton>}
      </div>
      {!canManage && <p className="text-sm text-[#687B70]">View only.</p>}
    </form>
  );
}

export function CompanyPreferencesForm({ settings, canManage }) {
  const [state, action] = useActionState(updateCompanyPreferences, null);

  return (
    <form action={action} className="space-y-5">
      <div className="grid gap-5 sm:grid-cols-2">
        <label className="block text-sm font-medium text-black">
          Tax system
          <select className="field mt-2" name="tax_system" defaultValue={settings.tax_system} disabled={!canManage}>
            <option value="IN_GST">Indian GST</option>
            <option value="GENERIC">Generic tax</option>
            <option value="NONE">No tax</option>
          </select>
          <span className="mt-2 block text-xs font-normal text-[#687B70]">Tax calculations are configured separately.</span>
        </label>
        <Field label="Invoice prefix" name="invoice_prefix" value={settings.invoice_prefix} required disabled={!canManage} />
        <label className="block text-sm font-medium text-black">
          Currency
          <input className="field mt-2 bg-[#FFFFFF]" value={`${settings.currency_code} — Indian Rupee`} readOnly aria-readonly="true" />
        </label>
      </div>
      <div className="flex flex-col gap-3 border-t border-[#DDEFE4] pt-5 sm:flex-row sm:items-center sm:justify-between">
        <FormStatus state={state} />
        {canManage && <SaveButton>Save settings</SaveButton>}
      </div>
      {!canManage && <p className="text-sm text-[#687B70]">View only.</p>}
    </form>
  );
}

export function DefaultRolePermissionsForm({ role, permissions, selectedKeys }) {
  const [state, action] = useActionState(updateDefaultRolePermissions, null);

  return (
    <details className="group rounded-xl border border-[#DDEFE4] bg-white">
      <summary className="flex cursor-pointer list-none items-center justify-between gap-3 p-4 [&::-webkit-details-marker]:hidden">
        <span className="font-semibold text-black">{role.name}</span>
        <span aria-hidden="true" className="text-sm font-semibold text-[#009B59] group-open:hidden">Edit permissions</span>
        <span aria-hidden="true" className="hidden text-sm font-semibold text-[#009B59] group-open:inline">Collapse</span>
      </summary>
      <form action={action} className="border-t border-[#DDEFE4] p-4">
        <input type="hidden" name="role_key" value={role.key} />
        <PermissionFields role={role} permissions={permissions} selectedKeys={selectedKeys} />
        <div className="mt-4 flex flex-col gap-3 border-t border-[#DDEFE4] pt-4 sm:flex-row sm:items-center sm:justify-between">
          <FormStatus state={state} />
          <SaveButton>Save {role.name} access</SaveButton>
        </div>
      </form>
    </details>
  );
}

function PermissionFields({ role, permissions, selectedKeys }) {
  const { pending } = useFormStatus();

  return (
    <fieldset disabled={pending}>
        <legend className="text-sm font-semibold text-black">{role.name}</legend>
        <div className="mt-3 grid gap-2 sm:grid-cols-2">
          {permissions.map(permission => (
            <label key={permission.key} className="flex min-h-10 items-center gap-2 rounded-lg px-2 py-1.5 text-sm text-black hover:bg-[#F7FDF9]">
              <input
                className="h-4 w-4 accent-[#00B86B]"
                type="checkbox"
                name="permission_key"
                value={permission.key}
                defaultChecked={selectedKeys.includes(permission.key)}
              />
              <span>{permission.description}</span>
            </label>
          ))}
        </div>
      </fieldset>
  );
}

export function EmployeeInvitationForm() {
  const [state, action] = useActionState(createEmployeeInvitation, null);
  const [origin, setOrigin] = useState("");
  const [copied, setCopied] = useState(false);

  useEffect(() => setOrigin(window.location.origin), []);

  const inviteUrl = state?.status === "success" && origin
    ? `${origin}/join?invite=${encodeURIComponent(state.token)}`
    : "";

  async function copyInvite() {
    try {
      await navigator.clipboard.writeText(inviteUrl);
      setCopied(true);
    } catch {
      setCopied(false);
    }
  }

  return (
    <div className="space-y-5">
      <form action={action} className="grid gap-4 sm:grid-cols-[minmax(0,1fr)_12rem_auto] sm:items-end">
        <label className="block text-sm font-medium text-black">
          Employee email
          <input className="field mt-2" name="email" type="email" autoComplete="email" required maxLength={254} placeholder="employee@company.com" />
        </label>
        <label className="block text-sm font-medium text-black">
          Role
          <select className="field mt-2" name="role" defaultValue="manager">
            <option value="manager">Manager</option>
            <option value="salesman">Salesman</option>
          </select>
        </label>
        <InviteButton />
      </form>
      {state && (
        <div role={state.status === "success" ? "status" : "alert"} className={`${state.status === "success" ? "notice-success" : "notice-error"} p-3 text-sm`}>
          <p>{state.status === "success" ? "Invite link created. Expires in 1 hour." : state.message}</p>
          {inviteUrl && (
            <div className="mt-3 flex flex-col gap-2 sm:flex-row">
              <input aria-label="Employee invitation link" className="field min-w-0 flex-1 bg-white" readOnly value={inviteUrl} />
              <button type="button" onClick={copyInvite} className="btn">{copied ? "Copied" : "Copy invite link"}</button>
            </div>
          )}
        </div>
      )}
      <p className="text-xs leading-5 text-[#687B70]">Single-use links expire in 1 hour.</p>
    </div>
  );
}

export function ForceSignOutForm({ memberId }) {
  const [state, action] = useActionState(forceSignOutCompanyMember, null);

  return (
    <form action={action} className="flex flex-wrap items-center gap-3">
      <input type="hidden" name="member_id" value={memberId} />
      <ForceSignOutButton />
      {state ? (
        <span role={state.status === "success" ? "status" : "alert"} className="text-xs text-[#52677F]">
          {state.message}
        </span>
      ) : null}
    </form>
  );
}

function ForceSignOutButton() {
  const { pending } = useFormStatus();
  return (
    <button className="btn-secondary" type="submit" disabled={pending}>
      {pending ? "Signing out..." : "Force sign out"}
    </button>
  );
}

function InviteButton() {
  const { pending } = useFormStatus();
  return <button className="btn" type="submit" disabled={pending}>{pending ? "Creating link..." : "Create invite link"}</button>;
}

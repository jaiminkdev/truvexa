"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { requirePermission } from "@/lib/permissions/authorize";

const companyProfileSchema = z.object({
  name: z.string().trim().min(2, "Company name must contain at least 2 characters.").max(120),
  legal_name: z.string().trim().max(160),
  email: z.union([z.email("Enter a valid email address."), z.literal("")]),
  phone: z.string().trim().max(30),
  gstin: z.string().trim().toUpperCase().regex(/^$|^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$/, "Enter a valid GSTIN."),
  address_line_1: z.string().trim().max(180),
  address_line_2: z.string().trim().max(180),
  city: z.string().trim().max(100),
  state: z.string().trim().max(100),
  pincode: z.string().trim().max(12)
});

const preferencesSchema = z.object({
  tax_system: z.enum(["IN_GST", "GENERIC", "NONE"]),
  invoice_prefix: z.string().trim().min(1, "Invoice prefix cannot be empty.")
});

const invitationSchema = z.object({
  email: z.email("Enter a valid email address.").max(254),
  role: z.enum(["manager", "salesman"])
});

const memberIdSchema = z.uuid();
const rolePermissionsSchema = z.object({
  role_key: z.enum(["manager", "salesman"]),
  permission_keys: z.array(z.string().trim().min(1).max(100)).max(100)
});

export async function updateDefaultRolePermissions(_previousState, formData) {
  const parsed = rolePermissionsSchema.safeParse({
    role_key: formData.get("role_key"),
    permission_keys: formData.getAll("permission_key").map(value => String(value))
  });

  if (!parsed.success) {
    return { status: "error", message: parsed.error.issues[0]?.message || "Review the role permissions." };
  }

  try {
    const { supabase } = await requirePermission("permissions.manage");
    const { error } = await supabase.rpc("update_default_role_permissions", {
      p_role_key: parsed.data.role_key,
      p_permission_keys: [...new Set(parsed.data.permission_keys)]
    });

    if (error) {
      console.error("Default role permission update RPC failed", {
        code: error.code,
        message: error.message,
        details: error.details,
        hint: error.hint
      });
      if (error.code === "PGRST202" || error.code === "42883") {
        return { status: "error", message: "Role permission database function is not installed. Apply migration 20261223103601_manage_default_role_permissions.sql and retry." };
      }
      if (error.code === "42501" || /permission-management access required|permission denied/i.test(error.message || "")) {
        return { status: "error", message: "Your account is not authorized to manage role permissions." };
      }
      if (/unknown permissions|default role not found|cannot be assigned/i.test(error.message || "")) {
        return { status: "error", message: "The role permission selection is invalid. Refresh Settings and try again." };
      }
      return { status: "error", message: "Unable to save role permissions. Refresh and try again." };
    }

    revalidatePath("/settings");
    return { status: "success", message: "Role permissions saved." };
  } catch (error) {
    console.error("Default role permission update action failed", {
      code: error?.code,
      message: error?.message
    });
    return {
      status: "error",
      message: error.code === "FORBIDDEN"
        ? "You do not have permission to manage role permissions."
        : "Unable to save role permissions. Refresh and try again."
    };
  }
}

function invitationErrorMessage(error) {
  console.error("Invitation creation RPC failed", {
    code: error?.code,
    message: error?.message,
    details: error?.details,
    hint: error?.hint
  });

  if (error?.code === "PGRST202" || error?.code === "42883") {
    return "Invitation database functions are missing or not yet available. Apply the latest Supabase migrations and retry.";
  }
  if (error?.code === "42501" || /permission denied|permission required/i.test(error?.message || "")) {
    return "Database permission denied. Check the Master Admin employee-management permission and invitation function grants.";
  }
  if (error?.code === "23503") {
    return "The invited role or company is unavailable. Refresh Settings and retry.";
  }
  if (error?.code === "23505") {
    return "An invitation could not be saved because it conflicts with an existing record. Try creating a new link.";
  }

  return "Unable to create the invitation. Check the email and try again.";
}

export async function createEmployeeInvitation(_previousState, formData) {
  const parsed = invitationSchema.safeParse({
    email: String(formData.get("email") || "").trim().toLowerCase(),
    role: formData.get("role")
  });

  if (!parsed.success) {
    return { status: "error", message: parsed.error.issues[0]?.message || "Review the invitation details." };
  }

  try {
    const { supabase } = await requirePermission("employees.manage");
    const { data: token, error } = await supabase.rpc("create_company_invitation", {
      p_email: parsed.data.email,
      p_role_key: parsed.data.role
    });

    if (error) {
      if (error.message.includes("already belongs")) {
        return { status: "error", message: "This email already belongs to an active company." };
      }
      return { status: "error", message: invitationErrorMessage(error) };
    }

    revalidatePath("/settings");
    return { status: "success", token, message: "Invitation created. It expires in 1 hour." };
  } catch (error) {
    console.error("Invitation creation action failed", {
      code: error?.code,
      message: error?.message
    });
    return {
      status: "error",
      message: error.code === "FORBIDDEN"
        ? "You do not have permission to invite employees."
        : error.message || "Invitation creation failed. Check the server logs for details."
    };
  }
}

export async function forceSignOutCompanyMember(_previousState, formData) {
  const parsed = memberIdSchema.safeParse(String(formData.get("member_id") || ""));
  if (!parsed.success) return { status: "error", message: "Invalid company member." };

  try {
    const { supabase } = await requirePermission("employees.manage");
    const { error } = await supabase.rpc("force_sign_out_company_member", {
      p_member_id: parsed.data
    });

    if (error) {
      console.error("Force sign-out RPC failed", {
        code: error.code,
        message: error.message,
        details: error.details,
        hint: error.hint
      });
      return { status: "error", message: "Unable to sign out this member. Refresh and try again." };
    }

    revalidatePath("/settings");
    return { status: "success", message: "Sessions ended. The member must sign in again." };
  } catch (error) {
    return {
      status: "error",
      message: error.code === "FORBIDDEN"
        ? "You do not have permission to manage employee sessions."
        : "Unable to sign out this member. Refresh and try again."
    };
  }
}

function profileFields(formData) {
  return Object.fromEntries([
    "name", "legal_name", "email", "phone", "gstin", "address_line_1",
    "address_line_2", "city", "state", "pincode"
  ].map(key => [key, formData.get(key) ?? ""]));
}

async function saveWithPermission(permissionKey, rpcName, values) {
  try {
    const { supabase } = await requirePermission(permissionKey);
    const { error } = await supabase.rpc(rpcName, values);

    if (error) {
      console.error("Company settings RPC failed", {
        rpcName,
        code: error.code,
        message: error.message,
        details: error.details,
        hint: error.hint
      });
      return { status: "error", message: "Unable to save settings. Please review the values and try again." };
    }

    revalidatePath("/settings");
    revalidatePath("/dashboard");
    return { status: "success", message: "Your settings have been saved." };
  } catch (error) {
    return {
      status: "error",
      message: error.code === "FORBIDDEN"
        ? "You do not have permission to manage company settings."
        : "Unable to save settings. Please try again."
    };
  }
}

export async function updateCompanyProfile(_previousState, formData) {
  const parsed = companyProfileSchema.safeParse(profileFields(formData));
  if (!parsed.success) {
    return { status: "error", message: parsed.error.issues[0]?.message || "Please review the company details." };
  }

  const values = Object.fromEntries(
    Object.entries(parsed.data).map(([key, value]) => [key, value || null])
  );

  return saveWithPermission("settings.manage", "update_company_profile", {
    p_name: parsed.data.name,
    p_legal_name: values.legal_name,
    p_email: values.email,
    p_phone: values.phone,
    p_gstin: values.gstin,
    p_address_line_1: values.address_line_1,
    p_address_line_2: values.address_line_2,
    p_city: values.city,
    p_state: values.state,
    p_pincode: values.pincode
  });
}

export async function updateCompanyPreferences(_previousState, formData) {
  const parsed = preferencesSchema.safeParse({
    tax_system: formData.get("tax_system"),
    invoice_prefix: formData.get("invoice_prefix")
  });

  if (!parsed.success) {
    return { status: "error", message: parsed.error.issues[0]?.message || "Please review the settings." };
  }

  return saveWithPermission("settings.manage", "update_company_preferences", {
    p_tax_system: parsed.data.tax_system,
    p_invoice_prefix: parsed.data.invoice_prefix
  });
}

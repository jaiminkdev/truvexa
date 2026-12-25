"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { requirePermission } from "@/lib/permissions/authorize";

const schema = z.object({
  name: z.string().trim().min(2).max(160),
  customer_code: z.string().trim().max(64),
  phone: z.string().trim().max(32),
  email: z.string().trim().max(160),
  gstin: z.string().trim().max(15),
  address: z.string().trim().max(1000)
});

function values(formData) {
  return {
    name: formData.get("name"),
    customer_code: String(formData.get("customer_code") || ""),
    phone: String(formData.get("phone") || ""),
    email: String(formData.get("email") || ""),
    gstin: String(formData.get("gstin") || ""),
    address: String(formData.get("address") || "")
  };
}

export async function saveCustomer(_previousState, formData) {
  const parsed = schema.safeParse(values(formData));
  if (!parsed.success) return { status: "error", message: parsed.error.issues[0]?.message || "Review the customer." };
  const customerId = String(formData.get("customer_id") || "");
  try {
    const permission = customerId ? "customers.edit" : "customers.create";
    const { supabase } = await requirePermission(permission);
    const params = {
      p_name: parsed.data.name,
      p_customer_code: parsed.data.customer_code,
      p_phone: parsed.data.phone,
      p_email: parsed.data.email,
      p_gstin: parsed.data.gstin,
      p_address: parsed.data.address
    };
    const { error } = customerId
      ? await supabase.rpc("update_customer", { p_customer_id: customerId, ...params })
      : await supabase.rpc("create_customer", params);
    if (error) return { status: "error", message: error.message || "Unable to save customer." };
    revalidatePath("/customers");
    return { status: "success", message: customerId ? "Customer updated." : "Customer created." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to manage customers." : "Unable to save customer." };
  }
}

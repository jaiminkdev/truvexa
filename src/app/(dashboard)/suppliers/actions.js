"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { requirePermission } from "@/lib/permissions/authorize";

const schema = z.object({
  name: z.string().trim().min(2).max(160),
  supplier_code: z.string().trim().max(64),
  phone: z.string().trim().max(32),
  email: z.string().trim().max(160),
  gstin: z.string().trim().max(15),
  address: z.string().trim().max(1000)
});

export async function saveSupplier(_previousState, formData) {
  const parsed = schema.safeParse({
    name: formData.get("name"),
    supplier_code: String(formData.get("supplier_code") || ""),
    phone: String(formData.get("phone") || ""),
    email: String(formData.get("email") || ""),
    gstin: String(formData.get("gstin") || ""),
    address: String(formData.get("address") || "")
  });
  if (!parsed.success) return { status: "error", message: parsed.error.issues[0]?.message || "Review the supplier." };
  const supplierId = String(formData.get("supplier_id") || "");
  try {
    const { supabase } = await requirePermission(supplierId ? "suppliers.edit" : "suppliers.create");
    const params = {
      p_name: parsed.data.name,
      p_supplier_code: parsed.data.supplier_code,
      p_phone: parsed.data.phone,
      p_email: parsed.data.email,
      p_gstin: parsed.data.gstin,
      p_address: parsed.data.address
    };
    const { error } = supplierId
      ? await supabase.rpc("update_supplier", { p_supplier_id: supplierId, ...params })
      : await supabase.rpc("create_supplier", params);
    if (error) return { status: "error", message: error.message || "Unable to save supplier." };
    revalidatePath("/suppliers");
    return { status: "success", message: supplierId ? "Supplier updated." : "Supplier created." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to manage suppliers." : "Unable to save supplier." };
  }
}

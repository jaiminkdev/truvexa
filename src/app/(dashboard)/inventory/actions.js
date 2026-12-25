"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { requirePermission } from "@/lib/permissions/authorize";

export async function adjustInventory(_previousState, formData) {
  const productId = String(formData.get("product_id") || "");
  const quantityDelta = z.coerce.number().finite();
  const parsed = z.object({
    product_id: z.uuid(),
    request_id: z.uuid(),
    quantity_delta: quantityDelta.refine(value => value !== 0, "Adjustment quantity cannot be zero."),
    reference: z.string().trim().max(160)
  }).safeParse({
    product_id: productId,
    request_id: String(formData.get("request_id") || ""),
    quantity_delta: formData.get("quantity_delta"),
    reference: String(formData.get("reference") || "")
  });

  if (!parsed.success) return { status: "error", message: parsed.error.issues[0]?.message || "Review the adjustment." };

  try {
    const { supabase } = await requirePermission("inventory.adjust");
    const { error } = await supabase.rpc("adjust_inventory", {
      p_product_id: parsed.data.product_id,
      p_quantity_delta: parsed.data.quantity_delta,
      p_reference: parsed.data.reference,
      p_request_id: parsed.data.request_id
    });
    if (error) return { status: "error", message: error.message || "Unable to adjust inventory." };
    revalidatePath("/inventory");
    revalidatePath("/products");
    revalidatePath("/dashboard");
    return { status: "success", message: "Inventory adjusted." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to adjust inventory." : "Unable to adjust inventory." };
  }
}

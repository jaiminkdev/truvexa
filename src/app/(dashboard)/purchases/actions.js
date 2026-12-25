"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { requirePermission } from "@/lib/permissions/authorize";

export async function createPurchase(_previousState, formData) {
  const items = z.array(z.object({
    product_id: z.uuid(),
    quantity: z.number().finite().positive(),
    unit_cost: z.number().finite().nonnegative()
  })).min(1);
  let parsedItems;
  try { parsedItems = items.safeParse(JSON.parse(String(formData.get("items") || "[]"))); }
  catch { parsedItems = { success: false }; }
  if (!parsedItems.success) return { status: "error", message: "Add at least one valid purchase item." };

  const supplierId = String(formData.get("supplier_id") || "");
  if (!z.uuid().safeParse(supplierId).success) return { status: "error", message: "Select a supplier." };

  try {
    const { supabase } = await requirePermission("purchases.create");
    const { error } = await supabase.rpc("create_purchase", {
      p_supplier_id: supplierId,
      p_items: parsedItems.data,
      p_notes: String(formData.get("notes") || "")
    });
    if (error) return { status: "error", message: error.message || "Unable to create purchase." };
    revalidatePath("/purchases");
    revalidatePath("/inventory");
    return { status: "success", message: "Purchase draft created." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to create purchases." : "Unable to create purchase." };
  }
}

export async function confirmPurchase(_previousState, formData) {
  const purchaseId = String(formData.get("purchase_id") || "");
  if (!z.uuid().safeParse(purchaseId).success) return { status: "error", message: "Invalid purchase." };
  try {
    const { supabase } = await requirePermission("purchases.create");
    const { error } = await supabase.rpc("confirm_purchase", { p_purchase_id: purchaseId });
    if (error) return { status: "error", message: error.message || "Unable to confirm purchase." };
    revalidatePath("/purchases");
    return { status: "success", message: "Purchase confirmed as ordered." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to confirm purchases." : "Unable to confirm purchase." };
  }
}

export async function updateDraftPurchase(_previousState, formData) {
  const purchaseId = String(formData.get("purchase_id") || "");
  if (!z.uuid().safeParse(purchaseId).success) return { status: "error", message: "Invalid purchase." };
  const supplierId = String(formData.get("supplier_id") || "");
  if (!z.uuid().safeParse(supplierId).success) return { status: "error", message: "Select a supplier." };

  let items;
  try { items = JSON.parse(String(formData.get("items") || "[]")); }
  catch { items = []; }
  const parsed = z.array(z.object({
    product_id: z.uuid(),
    quantity: z.number().finite().positive(),
    unit_cost: z.number().finite().nonnegative()
  })).min(1).safeParse(items);
  if (!parsed.success) return { status: "error", message: "Add at least one valid purchase item." };
  const notes = z.string().max(500).safeParse(String(formData.get("notes") || ""));
  if (!notes.success) return { status: "error", message: "Purchase notes must be 500 characters or fewer." };

  try {
    const { supabase } = await requirePermission("purchases.create");
    const { error } = await supabase.rpc("update_draft_purchase", {
      p_purchase_id: purchaseId,
      p_supplier_id: supplierId,
      p_items: parsed.data,
      p_notes: notes.data
    });
    if (error) return { status: "error", message: error.message || "Unable to update purchase." };
    revalidatePath("/purchases");
    return { status: "success", message: "Draft purchase updated." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to edit purchases." : "Unable to update purchase." };
  }
}

export async function deleteDraftPurchase(_previousState, formData) {
  const purchaseId = String(formData.get("purchase_id") || "");
  if (!z.uuid().safeParse(purchaseId).success) return { status: "error", message: "Invalid purchase." };
  try {
    const { supabase } = await requirePermission("purchases.create");
    const { error } = await supabase.rpc("delete_draft_purchase", { p_purchase_id: purchaseId });
    if (error) return { status: "error", message: error.message || "Unable to delete draft purchase." };
    revalidatePath("/purchases");
    return { status: "success", message: "Draft purchase deleted." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to delete purchases." : "Unable to delete draft purchase." };
  }
}

export async function cancelPurchase(_previousState, formData) {
  const purchaseId = String(formData.get("purchase_id") || "");
  if (!z.uuid().safeParse(purchaseId).success) return { status: "error", message: "Invalid purchase." };
  const reason = z.string().trim().max(500).safeParse(String(formData.get("reason") || ""));
  if (!reason.success) return { status: "error", message: "Cancellation reason must be 500 characters or fewer." };
  try {
    const { supabase } = await requirePermission("purchases.approve");
    const { error } = await supabase.rpc("cancel_purchase", {
      p_purchase_id: purchaseId,
      p_reason: reason.data
    });
    if (error) return { status: "error", message: error.message || "Unable to cancel purchase." };
    revalidatePath("/purchases");
    return { status: "success", message: "Purchase cancelled. Previously received stock remains recorded." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to cancel purchases." : "Unable to cancel purchase." };
  }
}

export async function receivePurchase(_previousState, formData) {
  const purchaseId = String(formData.get("purchase_id") || "");
  const requestId = String(formData.get("request_id") || "");
  let items;
  try { items = JSON.parse(String(formData.get("items") || "[]")); }
  catch { items = []; }
  if (!z.uuid().safeParse(purchaseId).success || !z.uuid().safeParse(requestId).success) {
    return { status: "error", message: "Invalid purchase receipt." };
  }
  const parsed = z.array(z.object({
    purchase_item_id: z.uuid(),
    quantity: z.number().finite().positive()
  })).min(1).safeParse(items);
  if (!parsed.success) return { status: "error", message: "Enter at least one positive received quantity." };

  try {
    const { supabase } = await requirePermission("purchases.approve");
    const { error } = await supabase.rpc("receive_purchase", {
      p_purchase_id: purchaseId,
      p_items: parsed.data,
      p_request_id: requestId,
      p_reference: String(formData.get("reference") || "")
    });
    if (error) return { status: "error", message: error.message || "Unable to receive goods." };
    revalidatePath("/purchases");
    revalidatePath("/inventory");
    revalidatePath("/dashboard");
    revalidatePath("/products");
    return { status: "success", message: "Goods received and stock updated." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to receive goods." : "Unable to receive goods." };
  }
}

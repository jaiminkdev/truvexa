"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { requirePermission } from "@/lib/permissions/authorize";

const categorySchema = z.object({
  name: z.string().trim().min(2, "Category name must contain at least 2 characters.").max(100),
  description: z.string().trim().max(500)
});

const productSchema = z.object({
  category_id: z.union([z.uuid(), z.literal("")]),
  name: z.string().trim().min(2, "Product name must contain at least 2 characters.").max(160),
  sku: z.string().trim().max(64),
  barcode: z.string().trim().max(64),
  description: z.string().trim().max(1000),
  sale_price: z.coerce.number().finite("Enter a valid price.").min(0, "Sale price cannot be negative."),
  cost_price: z.coerce.number().finite("Enter a valid cost price.").min(0, "Cost price cannot be negative."),
  opening_stock: z.coerce.number().finite("Enter a valid opening stock.").min(0, "Opening stock cannot be negative.")
});

function formValues(formData) {
  return {
    category_id: String(formData.get("category_id") || ""),
    name: String(formData.get("name") || ""),
    sku: String(formData.get("sku") || ""),
    barcode: String(formData.get("barcode") || ""),
    description: String(formData.get("description") || ""),
    sale_price: formData.get("sale_price") || "0",
    cost_price: formData.get("cost_price") || "0",
    opening_stock: formData.get("opening_stock") || "0"
  };
}

function revalidateProductPages() {
  revalidatePath("/products");
  revalidatePath("/inventory");
  revalidatePath("/dashboard");
}

export async function createProductCategory(_previousState, formData) {
  const parsed = categorySchema.safeParse({
    name: formData.get("name"),
    description: String(formData.get("description") || "")
  });
  if (!parsed.success) return { status: "error", message: parsed.error.issues[0]?.message || "Review the category." };

  try {
    const { supabase } = await requirePermission("products.create");
    const { error } = await supabase.rpc("create_product_category", {
      p_name: parsed.data.name,
      p_description: parsed.data.description
    });
    if (error) return { status: "error", message: error.message.includes("duplicate") ? "A category with this name already exists." : "Unable to create category." };
    revalidateProductPages();
    return { status: "success", message: "Category created." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to create categories." : "Unable to create category." };
  }
}

export async function updateProductCategory(_previousState, formData) {
  const categoryId = String(formData.get("category_id") || "");
  const parsed = categorySchema.safeParse({
    name: formData.get("name"),
    description: String(formData.get("description") || "")
  });
  if (!z.uuid().safeParse(categoryId).success) return { status: "error", message: "Invalid category." };
  if (!parsed.success) return { status: "error", message: parsed.error.issues[0]?.message || "Review the category." };

  try {
    const { supabase } = await requirePermission("products.edit");
    const { error } = await supabase.rpc("update_product_category", {
      p_category_id: categoryId,
      p_name: parsed.data.name,
      p_description: parsed.data.description
    });
    if (error) return { status: "error", message: error.message.includes("duplicate") ? "A category with this name already exists." : "Unable to update category." };
    revalidateProductPages();
    return { status: "success", message: "Category updated." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to edit categories." : "Unable to update category." };
  }
}

export async function createProduct(_previousState, formData) {
  const parsed = productSchema.safeParse(formValues(formData));
  if (!parsed.success) return { status: "error", message: parsed.error.issues[0]?.message || "Review the product details." };

  try {
    const { supabase } = await requirePermission("products.create");
    const { error } = await supabase.rpc("create_product", {
      p_category_id: parsed.data.category_id || null,
      p_name: parsed.data.name,
      p_sku: parsed.data.sku,
      p_barcode: parsed.data.barcode,
      p_description: parsed.data.description,
      p_sale_price: parsed.data.sale_price,
      p_cost_price: parsed.data.cost_price,
      p_opening_stock: parsed.data.opening_stock
    });
    if (error) {
      if (error.code === "23505") return { status: "error", message: "The SKU or barcode is already used by another active product." };
      return { status: "error", message: error.message || "Unable to create product." };
    }
    revalidateProductPages();
    return { status: "success", message: "Product created." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to create products." : "Unable to create product." };
  }
}

export async function updateProduct(_previousState, formData) {
  const productId = String(formData.get("product_id") || "");
  const parsed = productSchema.safeParse({ ...formValues(formData), opening_stock: "0" });
  if (!z.uuid().safeParse(productId).success) return { status: "error", message: "Invalid product." };
  if (!parsed.success) return { status: "error", message: parsed.error.issues[0]?.message || "Review the product details." };

  try {
    const { supabase } = await requirePermission("products.edit");
    const { error } = await supabase.rpc("update_product", {
      p_product_id: productId,
      p_category_id: parsed.data.category_id || null,
      p_name: parsed.data.name,
      p_sku: parsed.data.sku,
      p_barcode: parsed.data.barcode,
      p_description: parsed.data.description,
      p_sale_price: parsed.data.sale_price,
      p_cost_price: parsed.data.cost_price
    });
    if (error) {
      if (error.code === "23505") return { status: "error", message: "The SKU or barcode is already used by another active product." };
      return { status: "error", message: error.message || "Unable to update product." };
    }
    revalidateProductPages();
    return { status: "success", message: "Product updated." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to edit products." : "Unable to update product." };
  }
}

export async function archiveProduct(_previousState, formData) {
  const productId = String(formData.get("product_id") || "");
  if (!z.uuid().safeParse(productId).success) return { status: "error", message: "Invalid product." };

  try {
    const { supabase } = await requirePermission("products.delete");
    const { error } = await supabase.rpc("archive_product", { p_product_id: productId });
    if (error) return { status: "error", message: error.message || "Unable to archive product." };
    revalidateProductPages();
    return { status: "success", message: "Product archived." };
  } catch (error) {
    return { status: "error", message: error.code === "FORBIDDEN" ? "You do not have permission to archive products." : "Unable to archive product." };
  }
}

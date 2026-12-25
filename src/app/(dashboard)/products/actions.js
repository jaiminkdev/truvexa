"use server";

import { revalidatePath } from "next/cache";
import { randomUUID } from "node:crypto";
import { z } from "zod";
import { requirePermission } from "@/lib/permissions/authorize";
import { PRODUCT_IMAGE_BUCKET, PRODUCT_IMAGE_MAX_SIZE } from "@/lib/products/images";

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
  low_stock_threshold: z.string()
    .trim()
    .regex(/^-?\d+(?:\.\d{1,3})?$/, "Low-stock threshold supports at most three decimal places.")
    .transform(Number)
    .pipe(
      z.number()
        .finite("Enter a valid low-stock threshold.")
        .min(0, "Low-stock threshold cannot be negative.")
        .max(99999999999.999, "Low-stock threshold is too large.")
    ),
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
    low_stock_threshold: formData.get("low_stock_threshold") || "0",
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
    const { error } = await supabase.rpc("create_product_with_low_stock_threshold", {
      p_category_id: parsed.data.category_id || null,
      p_name: parsed.data.name,
      p_sku: parsed.data.sku,
      p_barcode: parsed.data.barcode,
      p_description: parsed.data.description,
      p_sale_price: parsed.data.sale_price,
      p_cost_price: parsed.data.cost_price,
      p_opening_stock: parsed.data.opening_stock,
      p_low_stock_threshold: parsed.data.low_stock_threshold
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
    const { error } = await supabase.rpc("update_product_with_low_stock_threshold", {
      p_product_id: productId,
      p_category_id: parsed.data.category_id || null,
      p_name: parsed.data.name,
      p_sku: parsed.data.sku,
      p_barcode: parsed.data.barcode,
      p_description: parsed.data.description,
      p_sale_price: parsed.data.sale_price,
      p_cost_price: parsed.data.cost_price,
      p_low_stock_threshold: parsed.data.low_stock_threshold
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

function isSupportedImage(file, bytes) {
  if (file.type === "image/jpeg") {
    return bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff ? "jpg" : null;
  }
  if (file.type === "image/png") {
    return bytes.length >= 8
      && bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47
      && bytes[4] === 0x0d && bytes[5] === 0x0a && bytes[6] === 0x1a && bytes[7] === 0x0a
      ? "png"
      : null;
  }
  if (file.type === "image/webp") {
    const riff = String.fromCharCode(...bytes.slice(0, 4));
    const webp = String.fromCharCode(...bytes.slice(8, 12));
    return bytes.length >= 12 && riff === "RIFF" && webp === "WEBP" ? "webp" : null;
  }
  return null;
}

async function removeStoredImage(supabase, imagePath) {
  if (!imagePath) return null;
  const { error } = await supabase.storage.from(PRODUCT_IMAGE_BUCKET).remove([imagePath]);
  return error;
}

export async function uploadProductImage(_previousState, formData) {
  const productId = String(formData.get("product_id") || "");
  const parsedProductId = z.uuid().safeParse(productId);
  if (!parsedProductId.success) return { status: "error", message: "Invalid product." };

  const file = formData.get("image");
  if (!(file instanceof File) || file.size === 0) {
    return { status: "error", message: "Choose an image to upload." };
  }
  if (file.size > PRODUCT_IMAGE_MAX_SIZE) {
    return { status: "error", message: "Product images must be 5 MB or smaller." };
  }

  const bytes = new Uint8Array(await file.arrayBuffer());
  const extension = isSupportedImage(file, bytes);
  if (!extension) {
    return { status: "error", message: "Use a valid JPEG, PNG, or WebP image." };
  }

  try {
    const { supabase, membership } = await requirePermission("products.edit");
    const imagePath = `${membership.company_id}/${parsedProductId.data}/${randomUUID()}.${extension}`;
    const { error: uploadError } = await supabase.storage
      .from(PRODUCT_IMAGE_BUCKET)
      .upload(imagePath, Buffer.from(bytes), { contentType: file.type, upsert: false });

    if (uploadError) {
      console.error("Product image upload failed", {
        status: uploadError.status,
        statusCode: uploadError.statusCode,
        code: uploadError.code,
        message: uploadError.message
      });
      const uploadDetails = [
        uploadError.message && `message: ${uploadError.message}`,
        uploadError.status !== undefined && `status: ${uploadError.status}`,
        uploadError.statusCode && `statusCode: ${uploadError.statusCode}`,
        uploadError.code && `code: ${uploadError.code}`
      ].filter(Boolean).join(" | ");
      return {
        status: "error",
        message: `Image upload failed. ${uploadDetails || "Storage returned no error details."}`
      };
    }

    const { data: previousImagePath, error: saveError } = await supabase.rpc("set_product_image", {
      p_product_id: parsedProductId.data,
      p_image_path: imagePath
    });

    if (saveError) {
      const cleanupError = await removeStoredImage(supabase, imagePath);
      if (cleanupError) {
        console.error("Failed to clean up an unlinked product image", {
          code: cleanupError.name,
          message: cleanupError.message
        });
      }
      console.error("Product image reference update failed", { code: saveError.code, message: saveError.message });
      return { status: "error", message: "Image upload could not be linked to this product." };
    }

    const cleanupError = await removeStoredImage(supabase, previousImagePath);
    revalidatePath("/products");
    if (cleanupError) {
      console.error("Previous product image cleanup failed", {
        code: cleanupError.name,
        message: cleanupError.message
      });
      return { status: "success", message: "Image saved. The previous stored image could not be removed." };
    }
    return { status: "success", message: "Product image saved." };
  } catch (error) {
    console.error("Product image action failed", { code: error?.code, message: error?.message });
    return {
      status: "error",
      message: error.code === "FORBIDDEN" ? "You do not have permission to edit products." : "Unable to save the product image."
    };
  }
}

export async function removeProductImage(_previousState, formData) {
  const productId = String(formData.get("product_id") || "");
  const parsedProductId = z.uuid().safeParse(productId);
  if (!parsedProductId.success) return { status: "error", message: "Invalid product." };

  try {
    const { supabase } = await requirePermission("products.edit");
    const { data: previousImagePath, error: saveError } = await supabase.rpc("set_product_image", {
      p_product_id: parsedProductId.data,
      p_image_path: null
    });
    if (saveError) {
      console.error("Product image removal failed", { code: saveError.code, message: saveError.message });
      return { status: "error", message: "Unable to remove the product image." };
    }

    const cleanupError = await removeStoredImage(supabase, previousImagePath);
    revalidatePath("/products");
    if (cleanupError) {
      console.error("Removed product image object cleanup failed", {
        code: cleanupError.name,
        message: cleanupError.message
      });
      return { status: "success", message: "Image removed from product, but its stored file could not be deleted." };
    }
    return { status: "success", message: "Product image removed." };
  } catch (error) {
    console.error("Product image removal action failed", { code: error?.code, message: error?.message });
    return {
      status: "error",
      message: error.code === "FORBIDDEN" ? "You do not have permission to edit products." : "Unable to remove the product image."
    };
  }
}

"use client";

import { useActionState } from "react";
import { Archive, Plus, Save } from "lucide-react";
import {
  archiveProduct,
  createProduct,
  createProductCategory,
  updateProduct,
  updateProductCategory
} from "@/app/(dashboard)/products/actions";

const initialState = { status: "idle", message: "" };

function ActionNotice({ state }) {
  if (!state.message) return null;
  return (
    <p role="status" className={state.status === "error" ? "notice-error mt-3 p-3 text-sm" : "notice-success mt-3 p-3 text-sm"}>
      {state.message}
    </p>
  );
}

export function CategoryForm({ category, canCreate, canEdit }) {
  const editing = Boolean(category);
  const action = editing ? updateProductCategory : createProductCategory;
  const allowed = editing ? canEdit : canCreate;
  const [state, formAction, pending] = useActionState(action, initialState);
  if (!allowed) return null;

  return (
    <form action={formAction} className="grid gap-3">
      {editing && <input type="hidden" name="category_id" value={category.id} />}
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `category-name-${category.id}` : "category-name"}>Name</label>
        <input
          id={editing ? `category-name-${category.id}` : "category-name"}
          className="field"
          name="name"
          defaultValue={category?.name || ""}
          maxLength={100}
          required
        />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `category-description-${category.id}` : "category-description"}>Description</label>
        <textarea
          id={editing ? `category-description-${category.id}` : "category-description"}
          className="field min-h-20"
          name="description"
          defaultValue={category?.description || ""}
          maxLength={500}
        />
      </div>
      <button className="btn w-fit" type="submit" disabled={pending}>
        {editing ? <Save size={16} /> : <Plus size={16} />}
        {pending ? "Saving..." : editing ? "Save category" : "Add category"}
      </button>
      <ActionNotice state={state} />
    </form>
  );
}

export function ProductForm({ categories, product, canCreate, canEdit }) {
  const editing = Boolean(product);
  const action = editing ? updateProduct : createProduct;
  const allowed = editing ? canEdit : canCreate;
  const [state, formAction, pending] = useActionState(action, initialState);
  if (!allowed) return null;

  return (
    <form action={formAction} className="grid gap-4 md:grid-cols-2">
      {editing && <input type="hidden" name="product_id" value={product.id} />}
      <div className="md:col-span-2">
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `product-name-${product.id}` : "product-name"}>Product name</label>
        <input id={editing ? `product-name-${product.id}` : "product-name"} className="field" name="name" defaultValue={product?.name || ""} maxLength={160} required />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `product-category-${product.id}` : "product-category"}>Category</label>
        <select id={editing ? `product-category-${product.id}` : "product-category"} className="field" name="category_id" defaultValue={product?.category_id || ""}>
          <option value="">Uncategorised</option>
          {categories.map(category => <option key={category.id} value={category.id}>{category.name}</option>)}
        </select>
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `product-price-${product.id}` : "product-price"}>Sale price (INR)</label>
        <input id={editing ? `product-price-${product.id}` : "product-price"} className="field" name="sale_price" type="number" min="0" step="0.01" defaultValue={product?.sale_price ?? "0"} required />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `product-cost-${product.id}` : "product-cost"}>Cost price (INR)</label>
        <input id={editing ? `product-cost-${product.id}` : "product-cost"} className="field" name="cost_price" type="number" min="0" step="0.01" defaultValue={product?.cost_price ?? "0"} required />
        <p className="mt-1 text-xs text-[#687B70]">Core product cost for valuation preparation.</p>
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `product-low-stock-threshold-${product.id}` : "product-low-stock-threshold"}>Low-stock threshold (units)</label>
        <input
          id={editing ? `product-low-stock-threshold-${product.id}` : "product-low-stock-threshold"}
          className="field"
          name="low_stock_threshold"
          type="number"
          min="0"
          step="0.001"
          defaultValue={product?.low_stock_threshold ?? "0"}
          required
        />
        <p className="mt-1 text-xs text-[#687B70]">Positive stock at or below this quantity is Low Stock. Zero disables the threshold.</p>
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `product-sku-${product.id}` : "product-sku"}>SKU</label>
        <input id={editing ? `product-sku-${product.id}` : "product-sku"} className="field" name="sku" defaultValue={product?.sku || ""} maxLength={64} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `product-barcode-${product.id}` : "product-barcode"}>Barcode</label>
        <input id={editing ? `product-barcode-${product.id}` : "product-barcode"} className="field" name="barcode" defaultValue={product?.barcode || ""} maxLength={64} />
      </div>
      {!editing && (
        <div>
          <label className="mb-1 block text-sm font-semibold" htmlFor="product-opening-stock">Opening stock</label>
          <input id="product-opening-stock" className="field" name="opening_stock" type="number" min="0" step="0.001" defaultValue="0" required />
          <p className="mt-1 text-xs text-[#687B70]">Requires inventory adjustment permission.</p>
        </div>
      )}
      <div className={editing ? "md:col-span-2" : ""}>
        <label className="mb-1 block text-sm font-semibold" htmlFor={editing ? `product-description-${product.id}` : "product-description"}>Description</label>
        <textarea id={editing ? `product-description-${product.id}` : "product-description"} className="field min-h-20" name="description" defaultValue={product?.description || ""} maxLength={1000} />
      </div>
      <div className="md:col-span-2">
        <button className="btn" type="submit" disabled={pending}>
          {editing ? <Save size={16} /> : <Plus size={16} />}
          {pending ? "Saving..." : editing ? "Save product" : "Add product"}
        </button>
        <ActionNotice state={state} />
      </div>
    </form>
  );
}

export function ArchiveProductForm({ product, canDelete }) {
  const [state, formAction, pending] = useActionState(archiveProduct, initialState);
  if (!canDelete) return null;
  return (
    <form action={formAction} className="inline">
      <input type="hidden" name="product_id" value={product.id} />
      <button className="btn-secondary inline-flex items-center gap-2 text-sm" type="submit" disabled={pending}>
        <Archive size={15} /> {pending ? "Archiving..." : "Archive"}
      </button>
      {state.message && <span className={state.status === "error" ? "ml-3 text-sm text-error" : "ml-3 text-sm text-success"}>{state.message}</span>}
    </form>
  );
}

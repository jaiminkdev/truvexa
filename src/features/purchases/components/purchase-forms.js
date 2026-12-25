"use client";

import { useActionState, useEffect, useState } from "react";
import { Ban, Pencil, Plus, Save, ShoppingCart, Trash2, Truck } from "lucide-react";
import {
  cancelPurchase,
  confirmPurchase,
  createPurchase,
  deleteDraftPurchase,
  receivePurchase,
  updateDraftPurchase
} from "@/app/(dashboard)/purchases/actions";

const initialState = { status: "idle", message: "" };

function PurchaseItemsEditor({ items, setItems, products, idPrefix }) {
  return (
    <div className="space-y-3">
      {items.map((item, index) => (
        <div key={`${idPrefix}-${index}`} className="grid gap-3 rounded-xl border border-[#DDEFE4] p-3 md:grid-cols-[minmax(0,1fr)_140px_140px_auto]">
          <div>
            <label className="mb-1 block text-xs font-semibold" htmlFor={`${idPrefix}-product-${index}`}>Product</label>
            <select id={`${idPrefix}-product-${index}`} className="field" value={item.product_id} onChange={event => setItems(current => current.map((row, rowIndex) => rowIndex === index ? { ...row, product_id: event.target.value } : row))} required>
              <option value="">Select product</option>
              {products.map(product => <option key={product.id} value={product.id}>{product.name}{product.sku ? ` · ${product.sku}` : ""}</option>)}
            </select>
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold" htmlFor={`${idPrefix}-quantity-${index}`}>Quantity</label>
            <input id={`${idPrefix}-quantity-${index}`} className="field" type="number" min="0.001" step="0.001" value={item.quantity} onChange={event => setItems(current => current.map((row, rowIndex) => rowIndex === index ? { ...row, quantity: event.target.value } : row))} required />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold" htmlFor={`${idPrefix}-cost-${index}`}>Unit cost</label>
            <input id={`${idPrefix}-cost-${index}`} className="field" type="number" min="0" step="0.01" value={item.unit_cost} onChange={event => setItems(current => current.map((row, rowIndex) => rowIndex === index ? { ...row, unit_cost: event.target.value } : row))} required />
          </div>
          <button className="btn-secondary self-end" type="button" disabled={items.length === 1} onClick={() => setItems(current => current.filter((_, rowIndex) => rowIndex !== index))}>Remove</button>
        </div>
      ))}
    </div>
  );
}

function serializedItems(items) {
  return JSON.stringify(items.map(item => ({
    product_id: item.product_id,
    quantity: Number(item.quantity),
    unit_cost: Number(item.unit_cost)
  })));
}

export function PurchaseCreateForm({ suppliers, products, canCreate }) {
  const [state, formAction, pending] = useActionState(createPurchase, initialState);
  const [items, setItems] = useState([{ product_id: "", quantity: "", unit_cost: "" }]);
  if (!canCreate) return null;
  const subtotal = items.reduce((sum, item) => sum + (Number(item.quantity) || 0) * (Number(item.unit_cost) || 0), 0);
  return (
    <form action={formAction} className="grid gap-4">
      <input type="hidden" name="items" value={serializedItems(items.filter(item => item.product_id && item.quantity !== "" && item.unit_cost !== ""))} />
      <div className="grid gap-4 md:grid-cols-2">
        <div>
          <label className="mb-1 block text-sm font-semibold" htmlFor="purchase-supplier">Supplier</label>
          <select id="purchase-supplier" className="field" name="supplier_id" required>
            <option value="">Select supplier</option>
            {suppliers.map(supplier => <option key={supplier.id} value={supplier.id}>{supplier.name}</option>)}
          </select>
        </div>
        <div>
          <label className="mb-1 block text-sm font-semibold" htmlFor="purchase-notes">Notes</label>
          <input id="purchase-notes" className="field" name="notes" maxLength={500} />
        </div>
      </div>
      <PurchaseItemsEditor items={items} setItems={setItems} products={products} idPrefix="new-purchase"/>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <button className="btn-secondary" type="button" onClick={() => setItems(current => [...current, { product_id: "", quantity: "", unit_cost: "" }])}><Plus size={16}/> Add item</button>
        <p className="font-semibold">Estimated subtotal: ₹{subtotal.toLocaleString("en-IN", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</p>
      </div>
      <button className="btn w-fit" type="submit" disabled={pending}><ShoppingCart size={16}/>{pending ? "Creating..." : "Create draft"}</button>
      {state.message && <p role="status" className={state.status === "error" ? "notice-error p-3 text-sm" : "notice-success p-3 text-sm"}>{state.message}</p>}
    </form>
  );
}

export function PurchaseEditForm({ purchase, items: purchaseItems, suppliers, products, canEdit }) {
  const [state, formAction, pending] = useActionState(updateDraftPurchase, initialState);
  const [items, setItems] = useState(() => purchaseItems.map(item => ({
    product_id: item.product_id,
    quantity: String(item.ordered_quantity),
    unit_cost: String(item.unit_cost)
  })));
  if (!canEdit) return null;
  const availableSuppliers = [...suppliers];
  if (purchase.suppliers && !availableSuppliers.some(supplier => supplier.id === purchase.suppliers.id)) {
    availableSuppliers.push(purchase.suppliers);
  }
  const availableProducts = [...products];
  for (const item of purchaseItems) {
    if (item.products && !availableProducts.some(product => product.id === item.products.id)) {
      availableProducts.push(item.products);
    }
  }
  const subtotal = items.reduce((sum, item) => sum + (Number(item.quantity) || 0) * (Number(item.unit_cost) || 0), 0);
  return (
    <form action={formAction} className="grid gap-4">
      <input type="hidden" name="purchase_id" value={purchase.id}/>
      <input type="hidden" name="items" value={serializedItems(items.filter(item => item.product_id && item.quantity !== "" && item.unit_cost !== ""))}/>
      <div className="grid gap-4 md:grid-cols-2">
        <div>
          <label className="mb-1 block text-sm font-semibold" htmlFor={`edit-purchase-supplier-${purchase.id}`}>Supplier</label>
          <select id={`edit-purchase-supplier-${purchase.id}`} className="field" name="supplier_id" defaultValue={purchase.supplier_id} required>
            {availableSuppliers.map(supplier => <option key={supplier.id} value={supplier.id}>{supplier.name}</option>)}
          </select>
        </div>
        <div>
          <label className="mb-1 block text-sm font-semibold" htmlFor={`edit-purchase-notes-${purchase.id}`}>Notes</label>
          <input id={`edit-purchase-notes-${purchase.id}`} className="field" name="notes" defaultValue={purchase.notes || ""} maxLength={500}/>
        </div>
      </div>
      <PurchaseItemsEditor items={items} setItems={setItems} products={availableProducts} idPrefix={`edit-purchase-${purchase.id}`}/>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <button className="btn-secondary" type="button" onClick={() => setItems(current => [...current, { product_id: "", quantity: "", unit_cost: "" }])}><Plus size={16}/> Add item</button>
        <p className="font-semibold">Estimated subtotal: ₹{subtotal.toLocaleString("en-IN", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</p>
      </div>
      <button className="btn w-fit" type="submit" disabled={pending}><Save size={16}/>{pending ? "Saving..." : "Save draft changes"}</button>
      {state.message && <p role="status" className={state.status === "error" ? "notice-error p-3 text-sm" : "notice-success p-3 text-sm"}>{state.message}</p>}
    </form>
  );
}

export function ConfirmPurchaseForm({ purchaseId, canConfirm }) {
  const [state, formAction, pending] = useActionState(confirmPurchase, initialState);
  if (!canConfirm) return null;
  return (
    <form action={formAction} className="flex flex-wrap items-center gap-3">
      <input type="hidden" name="purchase_id" value={purchaseId}/>
      <button className="btn" type="submit" disabled={pending}><Save size={16}/>{pending ? "Confirming..." : "Confirm order"}</button>
      {state.message && <span className={state.status === "error" ? "text-sm text-error" : "text-sm text-success"}>{state.message}</span>}
    </form>
  );
}

export function DeleteDraftPurchaseForm({ purchaseId, canDelete }) {
  const [state, formAction, pending] = useActionState(deleteDraftPurchase, initialState);
  if (!canDelete) return null;
  return (
    <form
      action={formAction}
      className="flex flex-wrap items-center gap-3"
      onSubmit={event => {
        if (!window.confirm("Delete this draft purchase? This cannot be undone.")) event.preventDefault();
      }}
    >
      <input type="hidden" name="purchase_id" value={purchaseId}/>
      <button className="btn-secondary inline-flex items-center gap-2 text-error" type="submit" disabled={pending}><Trash2 size={16}/>{pending ? "Deleting..." : "Delete draft"}</button>
      {state.message && <span role="status" className={state.status === "error" ? "text-sm text-error" : "text-sm text-success"}>{state.message}</span>}
    </form>
  );
}

export function CancelPurchaseForm({ purchaseId, canCancel }) {
  const [state, formAction, pending] = useActionState(cancelPurchase, initialState);
  if (!canCancel) return null;
  return (
    <form
      action={formAction}
      className="space-y-3"
      onSubmit={event => {
        if (!window.confirm("Cancel this purchase order? Any goods already received will remain in inventory and in the receipt history.")) event.preventDefault();
      }}
    >
      <input type="hidden" name="purchase_id" value={purchaseId}/>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`cancel-reason-${purchaseId}`}>Cancellation reason (optional)</label>
        <input id={`cancel-reason-${purchaseId}`} className="field" name="reason" maxLength={500}/>
      </div>
      <button className="btn-secondary inline-flex items-center gap-2 text-error" type="submit" disabled={pending}><Ban size={16}/>{pending ? "Cancelling..." : "Cancel remaining order"}</button>
      {state.message && <p role="status" className={state.status === "error" ? "text-sm text-error" : "text-sm text-success"}>{state.message}</p>}
    </form>
  );
}

export function ReceivePurchaseForm({ purchase, items, canReceive }) {
  const [state, formAction, pending] = useActionState(receivePurchase, initialState);
  const [requestId, setRequestId] = useState("");
  const [quantities, setQuantities] = useState({});
  useEffect(() => { if (!requestId) setRequestId(crypto.randomUUID()); }, [requestId]);
  useEffect(() => { if (state.status === "success") setRequestId(crypto.randomUUID()); }, [state]);
  if (!canReceive) return null;
  const remainingItems = items.filter(item => Number(item.ordered_quantity) > Number(item.received_quantity));
  return (
    <form action={formAction} className="space-y-4">
      <input type="hidden" name="purchase_id" value={purchase.id}/>
      <input type="hidden" name="request_id" value={requestId}/>
      <input type="hidden" name="items" value={JSON.stringify(remainingItems.map(item => ({ purchase_item_id: item.id, quantity: Number(quantities[item.id] || 0) })).filter(item => item.quantity > 0))}/>
      <div className="grid gap-3">
        {remainingItems.map(item => {
          const remaining = Number(item.ordered_quantity) - Number(item.received_quantity);
          return (
            <div key={item.id} className="grid gap-3 rounded-xl border border-[#DDEFE4] p-3 md:grid-cols-[minmax(0,1fr)_140px] md:items-end">
              <div><p className="font-semibold">{item.products?.name}</p><p className="mt-1 text-xs text-[#687B70]">Remaining: {remaining.toLocaleString("en-IN", { maximumFractionDigits: 3 })}</p></div>
              <div>
                <label className="mb-1 block text-xs font-semibold" htmlFor={`receipt-${item.id}`}>Receive quantity</label>
                <input id={`receipt-${item.id}`} className="field" type="number" min="0.001" max={remaining} step="0.001" value={quantities[item.id] || ""} onChange={event => setQuantities(current => ({ ...current, [item.id]: event.target.value }))}/>
              </div>
            </div>
          );
        })}
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor="receipt-reference">Reference</label>
        <input id="receipt-reference" className="field" name="reference" maxLength={160}/>
      </div>
      <button className="btn" type="submit" disabled={pending || !requestId}><Truck size={16}/>{pending ? "Receiving..." : "Receive goods"}</button>
      {state.message && <p role="status" className={state.status === "error" ? "notice-error p-3 text-sm" : "notice-success p-3 text-sm"}>{state.message}</p>}
    </form>
  );
}

"use client";

import { useActionState, useEffect, useState } from "react";
import { ArrowRightLeft } from "lucide-react";
import { adjustInventory } from "@/app/(dashboard)/inventory/actions";

const initialState = { status: "idle", message: "" };

export function InventoryAdjustmentForm({ products, canAdjust }) {
  const [state, formAction, pending] = useActionState(adjustInventory, initialState);
  const [requestId, setRequestId] = useState("");

  useEffect(() => {
    if (!requestId) {
      setRequestId(crypto.randomUUID());
    }
  }, [requestId]);

  useEffect(() => {
    if (state.status === "success") {
      setRequestId(crypto.randomUUID());
    }
  }, [state]);

  if (!canAdjust) return null;

  return (
    <form action={formAction} className="grid gap-3 md:grid-cols-[minmax(0,1fr)_180px_minmax(0,1fr)_auto] md:items-end">
      <input type="hidden" name="request_id" value={requestId} />
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor="adjust-product">Product</label>
        <select id="adjust-product" className="field" name="product_id" required>
          <option value="">Select product</option>
          {products.map(product => <option key={product.id} value={product.id}>{product.name}</option>)}
        </select>
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor="adjust-quantity">Quantity change</label>
        <input id="adjust-quantity" className="field" name="quantity_delta" type="number" step="0.001" placeholder="+10 or -3" required />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor="adjust-reference">Reference</label>
        <input id="adjust-reference" className="field" name="reference" maxLength={160} placeholder="Reason or reference" />
      </div>
      <button className="btn" type="submit" disabled={pending || !requestId}>
        <ArrowRightLeft size={16} /> {pending ? "Saving..." : "Adjust stock"}
      </button>
      {state.message && (
        <p role="status" className={state.status === "error" ? "notice-error p-3 text-sm md:col-span-4" : "notice-success p-3 text-sm md:col-span-4"}>
          {state.message}
        </p>
      )}
    </form>
  );
}

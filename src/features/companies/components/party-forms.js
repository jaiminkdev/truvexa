"use client";

import { useActionState } from "react";
import { Plus, Save } from "lucide-react";
import { saveCustomer } from "@/app/(dashboard)/customers/actions";
import { saveSupplier } from "@/app/(dashboard)/suppliers/actions";

const initialState = { status: "idle", message: "" };

export function CustomerForm({ customer, canCreate, canEdit }) {
  const editing = Boolean(customer);
  const allowed = editing ? canEdit : canCreate;
  const [state, formAction, pending] = useActionState(saveCustomer, initialState);
  if (!allowed) return null;
  const id = customer?.id || "new";
  return (
    <form action={formAction} className="grid gap-4 md:grid-cols-2">
      {editing && <input type="hidden" name="customer_id" value={customer.id} />}
      <div className="md:col-span-2">
        <label className="mb-1 block text-sm font-semibold" htmlFor={`customer-name-${id}`}>Customer name</label>
        <input id={`customer-name-${id}`} className="field" name="name" defaultValue={customer?.name || ""} maxLength={160} required />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`customer-code-${id}`}>Customer code</label>
        <input id={`customer-code-${id}`} className="field" name="customer_code" defaultValue={customer?.customer_code || ""} maxLength={64} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`customer-phone-${id}`}>Phone</label>
        <input id={`customer-phone-${id}`} className="field" name="phone" defaultValue={customer?.phone || ""} maxLength={32} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`customer-email-${id}`}>Email</label>
        <input id={`customer-email-${id}`} className="field" name="email" type="email" defaultValue={customer?.email || ""} maxLength={160} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`customer-gstin-${id}`}>GSTIN</label>
        <input id={`customer-gstin-${id}`} className="field" name="gstin" defaultValue={customer?.gstin || ""} maxLength={15} />
      </div>
      <div className="md:col-span-2">
        <label className="mb-1 block text-sm font-semibold" htmlFor={`customer-address-${id}`}>Address</label>
        <textarea id={`customer-address-${id}`} className="field min-h-20" name="address" defaultValue={customer?.address || ""} maxLength={1000} />
      </div>
      <div className="md:col-span-2">
        <button className="btn" type="submit" disabled={pending}>{editing ? <Save size={16} /> : <Plus size={16} />}{pending ? "Saving..." : editing ? "Save customer" : "Add customer"}</button>
        {state.message && <p role="status" className={state.status === "error" ? "notice-error mt-3 p-3 text-sm" : "notice-success mt-3 p-3 text-sm"}>{state.message}</p>}
      </div>
    </form>
  );
}

export function SupplierForm({ supplier, canCreate, canEdit }) {
  const editing = Boolean(supplier);
  const allowed = editing ? canEdit : canCreate;
  const [state, formAction, pending] = useActionState(saveSupplier, initialState);
  if (!allowed) return null;
  const id = supplier?.id || "new";
  return (
    <form action={formAction} className="grid gap-4 md:grid-cols-2">
      {editing && <input type="hidden" name="supplier_id" value={supplier.id} />}
      <div className="md:col-span-2">
        <label className="mb-1 block text-sm font-semibold" htmlFor={`supplier-name-${id}`}>Supplier name</label>
        <input id={`supplier-name-${id}`} className="field" name="name" defaultValue={supplier?.name || ""} maxLength={160} required />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`supplier-code-${id}`}>Supplier code</label>
        <input id={`supplier-code-${id}`} className="field" name="supplier_code" defaultValue={supplier?.supplier_code || ""} maxLength={64} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`supplier-phone-${id}`}>Phone</label>
        <input id={`supplier-phone-${id}`} className="field" name="phone" defaultValue={supplier?.phone || ""} maxLength={32} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`supplier-email-${id}`}>Email</label>
        <input id={`supplier-email-${id}`} className="field" name="email" type="email" defaultValue={supplier?.email || ""} maxLength={160} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-semibold" htmlFor={`supplier-gstin-${id}`}>GSTIN</label>
        <input id={`supplier-gstin-${id}`} className="field" name="gstin" defaultValue={supplier?.gstin || ""} maxLength={15} />
      </div>
      <div className="md:col-span-2">
        <label className="mb-1 block text-sm font-semibold" htmlFor={`supplier-address-${id}`}>Address</label>
        <textarea id={`supplier-address-${id}`} className="field min-h-20" name="address" defaultValue={supplier?.address || ""} maxLength={1000} />
      </div>
      <div className="md:col-span-2">
        <button className="btn" type="submit" disabled={pending}>{editing ? <Save size={16} /> : <Plus size={16} />}{pending ? "Saving..." : editing ? "Save supplier" : "Add supplier"}</button>
        {state.message && <p role="status" className={state.status === "error" ? "notice-error mt-3 p-3 text-sm" : "notice-success mt-3 p-3 text-sm"}>{state.message}</p>}
      </div>
    </form>
  );
}

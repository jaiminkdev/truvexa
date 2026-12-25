import { requirePermission } from "@/lib/permissions/authorize";
import {
  CancelPurchaseForm,
  ConfirmPurchaseForm,
  DeleteDraftPurchaseForm,
  PurchaseCreateForm,
  PurchaseEditForm,
  ReceivePurchaseForm
} from "@/features/purchases/components/purchase-forms";
import { AnimatedDisclosure } from "@/components/animated-disclosure";
import { Pencil, ShoppingCart } from "lucide-react";

export default async function PurchasesPage() {
  let context;
  try { context = await requirePermission("purchases.view"); }
  catch (error) {
    if (error.code === "FORBIDDEN") return <section className="card max-w-2xl p-7"><h1 className="text-xl font-bold">Access restricted</h1></section>;
    throw error;
  }
  const { supabase, membership } = context;
  const [
    { data: canCreate },
    { data: canReceive },
    suppliersResult,
    productsResult,
    purchasesResult
  ] = await Promise.all([
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "purchases.create" }),
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "purchases.approve" }),
    supabase.from("suppliers").select("id,name").eq("company_id", membership.company_id).eq("status","active").order("name"),
    supabase.from("products").select("id,name,sku").eq("company_id", membership.company_id).eq("status","active").order("name"),
    supabase.from("purchases").select("id,purchase_number,supplier_id,status,notes,subtotal,created_at,updated_at,cancelled_at,cancellation_reason,suppliers(id,name)").eq("company_id", membership.company_id).order("created_at",{ascending:false}).limit(100)
  ]);
  if (suppliersResult.error || productsResult.error || purchasesResult.error) throw new Error("Unable to load purchases.");
  const suppliers = suppliersResult.data || [];
  const products = productsResult.data || [];
  const purchases = purchasesResult.data || [];

  const purchaseIds = purchases.map(purchase => purchase.id);
  let purchaseItems = [];
  if (purchaseIds.length > 0) {
    const { data, error } = await supabase
      .from("purchase_items")
      .select("id,purchase_id,ordered_quantity,received_quantity,unit_cost,line_total,products(id,name,sku)")
      .in("purchase_id", purchaseIds)
      .eq("company_id", membership.company_id)
      .order("created_at");
    if (error) throw new Error("Unable to load purchase items.");
    purchaseItems = data || [];
  }

  return (
    <div className="mx-auto max-w-7xl space-y-6">
      <header><h1 className="text-2xl font-bold">Purchases</h1><p className="mt-1 text-sm text-[#687B70]">Create purchases and receive supplier goods.</p></header>
      {canCreate && (
        <AnimatedDisclosure className="card overflow-hidden" headerClassName="px-5 py-4" contentClassName="border-t border-[#DDEFE4] p-5 sm:p-6" title="Create purchase">
          {suppliers.length === 0 || products.length === 0
            ? <p className="text-sm text-[#687B70]">Add at least one supplier and active product before creating a purchase.</p>
            : <PurchaseCreateForm suppliers={suppliers} products={products} canCreate={canCreate}/>}
        </AnimatedDisclosure>
      )}
      <section className="card overflow-hidden">
        <div className="flex items-center gap-3 border-b border-[#DDEFE4] px-5 py-4 sm:px-6"><span className="dashboard-metric-icon"><ShoppingCart size={18}/></span><h2 className="font-semibold">Purchase history</h2></div>
        {purchases.length === 0 ? <p className="p-6 text-sm text-[#687B70]">No purchases yet.</p> : (
          <div className="divide-y divide-[#DDEFE4]">{purchases.map(purchase => {
            const items = purchaseItems.filter(item => item.purchase_id === purchase.id);
            const statusClass = purchase.status === "received"
              ? "bg-[#DDF8EA] text-[#007A49]"
              : purchase.status === "cancelled"
                ? "bg-[#FEE2E2] text-[#B91C1C]"
                : "bg-[#FEF3C7] text-[#92400E]";
            return (
              <AnimatedDisclosure key={purchase.id} className="px-5 sm:px-6" headerClassName="py-4" contentClassName="border-t border-[#DDEFE4] py-5" title={
                <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
                  <div><p className="font-semibold text-black">{purchase.purchase_number}</p><p className="mt-1 text-xs text-[#687B70]">{purchase.suppliers?.name || "-"} · {new Date(purchase.created_at).toLocaleDateString("en-IN")}</p></div>
                  <div className="flex items-center gap-3"><span className={`rounded-full px-2.5 py-1 text-xs font-semibold ${statusClass}`}>{purchase.status.replaceAll("_"," ")}</span><span className="font-semibold">₹{Number(purchase.subtotal).toLocaleString("en-IN",{minimumFractionDigits:2,maximumFractionDigits:2})}</span></div>
                </div>
              }>
                {purchase.notes && <p className="mb-4 text-sm text-[#687B70]">{purchase.notes}</p>}
                {purchase.status === "cancelled" && (
                  <div className="mb-4 rounded-xl border border-[#FECACA] bg-[#FEF2F2] p-3 text-sm text-[#7F1D1D]">
                    <p>Cancelled{purchase.cancelled_at ? ` on ${new Date(purchase.cancelled_at).toLocaleString("en-IN")}` : ""}. Previously received goods and inventory movements remain unchanged.</p>
                    {purchase.cancellation_reason && <p className="mt-1">Reason: {purchase.cancellation_reason}</p>}
                  </div>
                )}
                <div className="overflow-x-auto">
                  <table className="w-full min-w-[38rem] text-left text-sm">
                    <thead className="bg-[#F7FDF9] text-xs uppercase text-[#687B70]"><tr><th className="px-3 py-2">Product</th><th className="px-3 py-2 text-right">Ordered</th><th className="px-3 py-2 text-right">Received</th><th className="px-3 py-2 text-right">Unit cost</th><th className="px-3 py-2 text-right">Line total</th></tr></thead>
                    <tbody className="divide-y divide-[#DDEFE4]">{items.map(item => <tr key={item.id}><td className="px-3 py-3 font-semibold">{item.products?.name}</td><td className="px-3 py-3 text-right">{Number(item.ordered_quantity).toLocaleString("en-IN",{maximumFractionDigits:3})}</td><td className="px-3 py-3 text-right">{Number(item.received_quantity).toLocaleString("en-IN",{maximumFractionDigits:3})}</td><td className="px-3 py-3 text-right">₹{Number(item.unit_cost).toLocaleString("en-IN",{minimumFractionDigits:2,maximumFractionDigits:2})}</td><td className="px-3 py-3 text-right">₹{Number(item.line_total).toLocaleString("en-IN",{minimumFractionDigits:2,maximumFractionDigits:2})}</td></tr>)}</tbody>
                  </table>
                </div>
                {purchase.status === "draft" && (
                  <div className="mt-5 space-y-5 border-t border-[#DDEFE4] pt-5">
                    <AnimatedDisclosure
                      className="rounded-xl border border-[#DDEFE4]"
                      headerClassName="px-4 py-3"
                      contentClassName="border-t border-[#DDEFE4] p-4"
                      title={<span className="inline-flex items-center gap-2"><Pencil size={15}/> Edit draft</span>}
                    >
                      <PurchaseEditForm
                        key={`${purchase.id}-${purchase.updated_at || purchase.created_at}`}
                        purchase={purchase}
                        items={items}
                        suppliers={suppliers}
                        products={products}
                        canEdit={canCreate}
                      />
                    </AnimatedDisclosure>
                    <div className="flex flex-wrap items-center gap-3">
                      <ConfirmPurchaseForm purchaseId={purchase.id} canConfirm={canCreate}/>
                      <DeleteDraftPurchaseForm purchaseId={purchase.id} canDelete={canCreate}/>
                    </div>
                  </div>
                )}
                {(purchase.status === "ordered" || purchase.status === "partially_received") && <section className="mt-5 border-t border-[#DDEFE4] pt-5"><h3 className="mb-3 font-semibold">Receive goods</h3><ReceivePurchaseForm purchase={purchase} items={items} canReceive={canReceive}/></section>}
                {(purchase.status === "ordered" || purchase.status === "partially_received") && <section className="mt-5 border-t border-[#DDEFE4] pt-5"><h3 className="mb-3 font-semibold">Cancel order</h3><p className="mb-3 text-sm text-[#687B70]">Cancellation preserves the purchase and all receipt history. Any quantities already received remain in stock; no supplier balance is changed.</p><CancelPurchaseForm purchaseId={purchase.id} canCancel={canReceive}/></section>}
              </AnimatedDisclosure>
            );
          })}</div>
        )}
      </section>
    </div>
  );
}

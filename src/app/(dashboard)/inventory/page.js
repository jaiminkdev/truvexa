import { requirePermission } from "@/lib/permissions/authorize";
import { InventoryAdjustmentForm } from "@/features/products/components/inventory-adjustment-form";
import { formatInventoryMovementType, getInventoryStockStatus, getInventoryStockSummary } from "@/lib/inventory/status";
import { Boxes, History } from "lucide-react";

export default async function InventoryPage() {
  let context;
  try {
    context = await requirePermission("inventory.view");
  } catch (error) {
    if (error.code === "FORBIDDEN") {
      return (
        <section className="card max-w-2xl p-7">
          <h1 className="text-xl font-bold">Access restricted</h1>
          <p className="mt-2 text-sm text-[#687B70]">You do not have permission to view inventory.</p>
        </section>
      );
    }
    throw error;
  }

  const { supabase, membership } = context;
  const [
    { data: canAdjust, error: adjustError },
    { data: canViewMovements, error: movementsPermissionError },
    balancesResult,
    activeProductsResult,
    movementsResult
  ] = await Promise.all([
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "inventory.adjust" }),
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "inventory.view_movements" }),
    supabase.from("inventory_balances").select("product_id,quantity,updated_at,products(id,name,sku,status,low_stock_threshold)").eq("company_id", membership.company_id),
    supabase.from("products").select("id,name,sku,status").eq("company_id", membership.company_id).eq("status", "active").order("name"),
    supabase.from("inventory_movements").select("id,product_id,movement_type,quantity_delta,balance_after,reference,created_at,products(name,sku)").eq("company_id", membership.company_id).order("created_at", { ascending: false }).limit(100)
  ]);

  if (adjustError || movementsPermissionError || balancesResult.error || activeProductsResult.error) {
    throw new Error("Unable to load inventory.");
  }

  const balances = (balancesResult.data || []).filter(row => row.products?.status === "active");
  const activeProducts = activeProductsResult.data || [];
  const movements = canViewMovements ? (movementsResult.data || []) : [];
  const stockSummary = getInventoryStockSummary(balances);

  return (
    <div className="mx-auto max-w-7xl space-y-6">
      <header>
        <h1 className="text-2xl font-bold tracking-tight text-black">Inventory</h1>
        <p className="mt-1 text-sm text-[#687B70]">Stock balances and traceable movement history.</p>
      </header>

      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
        <section className="card p-5 sm:p-6">
          <p className="text-sm font-semibold text-[#687B70]">Total Stock Units</p>
          <p className="mt-2 text-3xl font-bold text-[#142B20]">{stockSummary.totalStockUnits.toLocaleString("en-IN", { maximumFractionDigits: 3 })}</p>
          <p className="mt-2 text-xs leading-5 text-[#687B70]">Total available quantity.</p>
        </section>
        <section className="card p-5 sm:p-6">
          <p className="text-sm font-semibold text-[#687B70]">In-Stock Products</p>
          <p className="mt-2 text-3xl font-bold text-[#142B20]">{stockSummary.inStockProducts}</p>
          <p className="mt-2 text-xs leading-5 text-[#687B70]">Products with stock above zero.</p>
        </section>
        <section className="card p-5 sm:p-6">
          <p className="text-sm font-semibold text-[#687B70]">Out-of-Stock Products</p>
          <p className="mt-2 text-3xl font-bold text-[#142B20]">{stockSummary.outOfStockProducts}</p>
          <p className="mt-2 text-xs leading-5 text-[#687B70]">Products with zero stock.</p>
        </section>
      </div>

      {canAdjust && (
        <section className="card p-5 sm:p-6">
          <h2 className="mb-4 text-sm font-semibold text-black">Manual stock adjustment</h2>
          <InventoryAdjustmentForm products={activeProducts} canAdjust={canAdjust} />
        </section>
      )}

      <section className="card overflow-hidden">
        <div className="flex items-center gap-3 border-b border-[#DDEFE4] px-5 py-4 sm:px-6">
          <span className="dashboard-metric-icon"><Boxes size={18} /></span>
          <h2 className="font-semibold text-black">Current stock</h2>
        </div>
        {balances.length === 0 ? (
          <p className="p-6 text-sm text-[#687B70]">No active product stock records.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[34rem] text-left text-sm">
              <thead className="bg-[#F7FDF9] text-xs uppercase tracking-wide text-[#687B70]">
                <tr><th className="px-5 py-3 font-semibold">Product</th><th className="px-5 py-3 font-semibold">SKU</th><th className="px-5 py-3 font-semibold text-right">Quantity</th><th className="px-5 py-3 font-semibold">Status</th></tr>
              </thead>
              <tbody className="divide-y divide-[#DDEFE4]">
                {balances.map(row => {
                  const status = getInventoryStockStatus(row.quantity, row.products?.low_stock_threshold);
                  const statusClass = status === "Out of Stock"
                    ? "rounded-full bg-[#FEE2E2] px-2.5 py-1 text-xs font-semibold text-[#B91C1C]"
                    : status === "Low Stock"
                      ? "rounded-full bg-[#FEF3C7] px-2.5 py-1 text-xs font-semibold text-[#92400E]"
                      : "rounded-full bg-[#DDF8EA] px-2.5 py-1 text-xs font-semibold text-[#007A49]";

                  return (
                    <tr key={row.product_id}>
                      <td className="px-5 py-4 font-semibold text-black">{row.products?.name}</td>
                      <td className="px-5 py-4 text-[#687B70]">{row.products?.sku || "-"}</td>
                      <td className={`px-5 py-4 text-right font-bold ${status === "Out of Stock" ? "text-error" : "text-[#142B20]"}`}>{Number(row.quantity).toLocaleString("en-IN", { maximumFractionDigits: 3 })}</td>
                      <td className="px-5 py-4">
                        <span className={statusClass}>{status}</span>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {canViewMovements && (
        <section className="card overflow-hidden">
          <div className="flex items-center gap-3 border-b border-[#DDEFE4] px-5 py-4 sm:px-6">
            <span className="dashboard-metric-icon"><History size={18} /></span>
            <h2 className="font-semibold text-black">Movement history</h2>
          </div>
          {movementsResult.error ? (
            <p className="p-6 text-sm text-error">Unable to load movement history.</p>
          ) : movements.length === 0 ? (
            <p className="p-6 text-sm text-[#687B70]">No stock movements yet.</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full min-w-[44rem] text-left text-sm">
                <thead className="bg-[#F7FDF9] text-xs uppercase tracking-wide text-[#687B70]">
                  <tr><th className="px-5 py-3 font-semibold">Date</th><th className="px-5 py-3 font-semibold">Product</th><th className="px-5 py-3 font-semibold">Type</th><th className="px-5 py-3 font-semibold text-right">Change</th><th className="px-5 py-3 font-semibold text-right">Balance</th></tr>
                </thead>
                <tbody className="divide-y divide-[#DDEFE4]">
                  {movements.map(movement => (
                    (() => {
                      const formattedType = formatInventoryMovementType(movement);
                      const label = typeof formattedType === "string" ? formattedType : formattedType.label;
                      const title = typeof formattedType === "string" ? formattedType : formattedType.fullLabel;

                      return (
                        <tr key={movement.id}>
                          <td className="px-5 py-4 text-[#687B70]">{new Date(movement.created_at).toLocaleString("en-IN")}</td>
                          <td className="px-5 py-4 font-semibold text-black">{movement.products?.name || "-"}</td>
                          <td className="w-[16rem] px-5 py-4 text-[#687B70]">
                            <span className="block max-w-[16rem] truncate" title={title}>{label}</span>
                          </td>
                          <td className={`px-5 py-4 text-right font-semibold ${Number(movement.quantity_delta) < 0 ? "text-error" : "text-success"}`}>{Number(movement.quantity_delta) > 0 ? "+" : ""}{Number(movement.quantity_delta).toLocaleString("en-IN", { maximumFractionDigits: 3 })}</td>
                          <td className="px-5 py-4 text-right font-semibold">{Number(movement.balance_after).toLocaleString("en-IN", { maximumFractionDigits: 3 })}</td>
                        </tr>
                      );
                    })()
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      )}
    </div>
  );
}

import Link from "next/link";
import { requirePermission } from "@/lib/permissions/authorize";
import { getInventoryLowStockProducts, getInventoryStockSummary } from "@/lib/inventory/status";
import { Boxes, FolderTree, Package, TriangleAlert } from "lucide-react";

export default async function DashboardPage() {
  const { supabase, membership } = await requirePermission("dashboard.view");

  const [
    companyResult,
    productsPermissionResult,
    inventoryPermissionResult
  ] = await Promise.all([
    supabase
      .from("companies")
      .select("name")
      .eq("id", membership.company_id)
      .single(),
    supabase.rpc("has_company_permission", {
      p_company_id: membership.company_id,
      p_permission_key: "products.view"
    }),
    supabase.rpc("has_company_permission", {
      p_company_id: membership.company_id,
      p_permission_key: "inventory.view"
    })
  ]);

  if (companyResult.error || productsPermissionResult.error || inventoryPermissionResult.error) {
    throw new Error("Unable to load dashboard access.");
  }

  const canViewProducts = Boolean(productsPermissionResult.data);
  const canViewInventory = Boolean(inventoryPermissionResult.data);
  const [
    { count: activeProducts, error: productsError },
    { count: categories, error: categoriesError },
    { data: balances, error: balancesError }
  ] = await Promise.all([
    canViewProducts
      ? supabase.from("products").select("id", { count: "exact", head: true }).eq("company_id", membership.company_id).eq("status", "active")
      : Promise.resolve({ count: null, error: null }),
    canViewProducts
      ? supabase.from("product_categories").select("id", { count: "exact", head: true }).eq("company_id", membership.company_id).eq("status", "active")
      : Promise.resolve({ count: null, error: null }),
    canViewProducts && canViewInventory
      ? supabase.from("inventory_balances").select("product_id,quantity,products(id,name,sku,status,low_stock_threshold)").eq("company_id", membership.company_id)
      : Promise.resolve({ data: null, error: null })
  ]);

  if (productsError || categoriesError || balancesError) {
    throw new Error("Unable to load inventory dashboard data.");
  }

  const overviewCards = [];
  let lowStockProducts = [];
  if (canViewProducts) {
    overviewCards.push(
      { title: "Active products", value: String(activeProducts || 0), Icon: Package },
      { title: "Categories", value: String(categories || 0), Icon: FolderTree }
    );
  }
  if (canViewProducts && canViewInventory) {
    const stockSummary = getInventoryStockSummary(balances || []);
    lowStockProducts = getInventoryLowStockProducts(balances || []);
    overviewCards.push(
      { title: "Total Stock Units", value: stockSummary.totalStockUnits.toLocaleString("en-IN", { maximumFractionDigits: 3 }), description: "Total available quantity.", Icon: Boxes },
      { title: "In-Stock Products", value: String(stockSummary.inStockProducts), description: "Products with stock above zero.", Icon: Boxes },
      { title: "Out-of-Stock Products", value: String(stockSummary.outOfStockProducts), description: "Products with zero stock.", Icon: TriangleAlert },
      { title: "Low Stock Products", value: String(stockSummary.lowStockProducts), description: "Positive stock at or below its threshold.", Icon: TriangleAlert }
    );
  }

  return (
    <div className="mx-auto max-w-7xl">
      <div className="mb-8">
        <h1 className="break-words text-3xl font-bold tracking-tight sm:text-4xl">{companyResult.data.name}</h1>
      </div>
      {overviewCards.length > 0 ? (
        <div className="grid gap-5 sm:grid-cols-2 xl:grid-cols-3 2xl:grid-cols-6">
          {overviewCards.map(({ title, value, description, Icon }) => (
            <section key={title} className="card dashboard-metric p-5 sm:p-6">
              <div className="dashboard-metric-icon"><Icon size={20} strokeWidth={1.8} aria-hidden="true" /></div>
              <p className="mt-6 text-sm font-semibold text-[#687B70]">{title}</p>
              <p className="mt-2 text-xl font-bold tracking-tight">{value}</p>
              {description && <p className="mt-2 text-xs leading-5 text-[#687B70]">{description}</p>}
            </section>
          ))}
        </div>
      ) : (
        <p className="card p-5 text-sm text-[#687B70]">No overview metrics are available for your permissions.</p>
      )}
      {canViewProducts && canViewInventory && (
        <section className="card mt-6 overflow-hidden">
          <div className="flex items-center justify-between gap-4 border-b border-[#DDEFE4] px-5 py-4 sm:px-6">
            <h2 className="font-semibold text-black">Low-stock products</h2>
            <Link className="text-sm font-semibold text-[#007A49] hover:underline" href="/inventory">View inventory</Link>
          </div>
          {lowStockProducts.length === 0 ? (
            <p className="p-5 text-sm text-[#687B70]">No products are at or below their configured thresholds.</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full min-w-[34rem] text-left text-sm">
                <thead className="bg-[#F7FDF9] text-xs uppercase tracking-wide text-[#687B70]">
                  <tr>
                    <th className="px-5 py-3 font-semibold">Product</th>
                    <th className="px-5 py-3 font-semibold">SKU</th>
                    <th className="px-5 py-3 text-right font-semibold">Available</th>
                    <th className="px-5 py-3 text-right font-semibold">Threshold</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#DDEFE4]">
                  {lowStockProducts.map(product => (
                    <tr key={product.productId}>
                      <td className="px-5 py-3 font-semibold text-black">{product.name}</td>
                      <td className="px-5 py-3 text-[#687B70]">{product.sku || "-"}</td>
                      <td className="px-5 py-3 text-right font-semibold">{product.quantity.toLocaleString("en-IN", { maximumFractionDigits: 3 })}</td>
                      <td className="px-5 py-3 text-right text-[#687B70]">{product.threshold.toLocaleString("en-IN", { maximumFractionDigits: 3 })}</td>
                    </tr>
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

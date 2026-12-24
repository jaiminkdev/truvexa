import { requirePermission } from "@/lib/permissions/authorize";
import { Boxes, FolderTree, Package, TriangleAlert } from "lucide-react";

export default async function DashboardPage() {
  const { supabase, membership } = await requirePermission("dashboard.view");

  const { data: company } = await supabase
    .from("companies")
    .select("name")
    .eq("id", membership.company_id)
    .single();

  const [
    { count: activeProducts, error: productsError },
    { count: categories, error: categoriesError },
    { data: balances, error: balancesError }
  ] = await Promise.all([
    supabase.from("products").select("id", { count: "exact", head: true }).eq("company_id", membership.company_id).eq("status", "active"),
    supabase.from("product_categories").select("id", { count: "exact", head: true }).eq("company_id", membership.company_id).eq("status", "active"),
    supabase.from("inventory_balances").select("quantity").eq("company_id", membership.company_id)
  ]);

  if (productsError || categoriesError || balancesError) {
    throw new Error("Unable to load inventory dashboard data.");
  }

  const stockUnits = (balances || []).reduce((total, row) => total + Number(row.quantity || 0), 0);
  const outOfStock = (balances || []).filter(row => Number(row.quantity || 0) === 0).length;

  const overviewCards = [
    { title: "Active products", value: String(activeProducts || 0), Icon: Package },
    { title: "Categories", value: String(categories || 0), Icon: FolderTree },
    { title: "Stock on hand", value: stockUnits.toLocaleString("en-IN", { maximumFractionDigits: 3 }), Icon: Boxes },
    { title: "Out of stock", value: String(outOfStock), Icon: TriangleAlert }
  ];

  return (
    <div className="mx-auto max-w-7xl">
      <div className="mb-8">
        <h1 className="break-words text-3xl font-bold tracking-tight sm:text-4xl">{company?.name || "Dashboard"}</h1>
      </div>
      <div className="grid gap-5 sm:grid-cols-2 xl:grid-cols-4">
        {overviewCards.map(({ title, value, Icon }) => (
          <section key={title} className="card dashboard-metric p-5 sm:p-6">
            <div className="dashboard-metric-icon"><Icon size={20} strokeWidth={1.8} aria-hidden="true" /></div>
            <p className="mt-6 text-sm font-semibold text-[#687B70]">{title}</p>
            <p className="mt-2 text-xl font-bold tracking-tight">{value}</p>
          </section>
        ))}
      </div>
    </div>
  );
}

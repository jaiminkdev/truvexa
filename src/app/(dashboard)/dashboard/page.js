import { requirePermission } from "@/lib/permissions/authorize";
import { Boxes, Package, ShoppingCart, Wallet } from "lucide-react";

const overviewCards = [
  { title: "Products", value: "Not configured", Icon: Package },
  { title: "Inventory", value: "Not configured", Icon: Boxes },
  { title: "Sales", value: "Not configured", Icon: ShoppingCart },
  { title: "Receivables", value: "Not configured", Icon: Wallet }
];

export default async function DashboardPage() {
  const { supabase, membership } = await requirePermission("dashboard.view");

  const { data: company } = await supabase
    .from("companies")
    .select("name")
    .eq("id", membership.company_id)
    .single();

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

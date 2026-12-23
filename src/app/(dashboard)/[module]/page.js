import { requirePermission } from "@/lib/permissions/authorize";

const modules = {
  products: ["Products", "Planned for Stage 2.", "products.view"],
  inventory: ["Inventory", "Planned for Stage 2.", "inventory.view"],
  customers: ["Customers", "Planned for Stage 3.", "customers.view"],
  suppliers: ["Suppliers", "Planned for Stage 3.", "suppliers.view"],
  purchases: ["Purchases", "Planned for Stage 3.", "purchases.view"],
  sales: ["Sales & Orders", "Planned for Stage 4.", "sales.view"],
  payments: ["Payments", "Planned for Stage 5.", "payments.view"],
  invoices: ["Invoices", "Planned for Stage 4.", "invoices.view"],
  returns: ["Returns", "Planned for Stage 5.", "sales.view"],
  dispatch: ["Dispatch", "Planned for Stage 5.", "dispatch.view"],
  reports: ["Reports", "Planned for Stage 6.", "reports.view"],
};

export default async function ModulePlaceholderPage({ params }) {
  const { module } = await params;
  const content = modules[module];

  if (!content) {
    return (
      <section className="card p-6">
        <h1 className="text-xl font-bold">Page not found</h1>
      </section>
    );
  }

  if (content[2]) {
    try {
      await requirePermission(content[2]);
    } catch (error) {
      if (error.code !== "FORBIDDEN") throw error;

      return (
        <section className="card max-w-2xl p-7">
          <h1 className="text-xl font-bold">Access restricted</h1>
        </section>
      );
    }
  }

  return (
    <section className="card max-w-2xl p-7">
      <h1 className="mt-2 text-2xl font-bold">{content[0]}</h1>
      <p className="mt-3 text-sm leading-6 text-[#687B70]">{content[1]}</p>
    </section>
  );
}

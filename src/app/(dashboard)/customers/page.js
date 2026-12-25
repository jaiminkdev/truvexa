import { requirePermission } from "@/lib/permissions/authorize";
import { CustomerForm } from "@/features/companies/components/party-forms";
import { AnimatedDisclosure } from "@/components/animated-disclosure";
import { Users } from "lucide-react";

export default async function CustomersPage({ searchParams }) {
  let context;
  try { context = await requirePermission("customers.view"); }
  catch (error) {
    if (error.code === "FORBIDDEN") return <section className="card max-w-2xl p-7"><h1 className="text-xl font-bold">Access restricted</h1></section>;
    throw error;
  }
  const { supabase, membership } = context;
  const params = await searchParams;
  const search = String(params?.q || "").trim();
  const [{ data: canCreate }, { data: canEdit }, { data, error }] = await Promise.all([
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "customers.create" }),
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "customers.edit" }),
    supabase.from("customers").select("*").eq("company_id", membership.company_id).eq("status","active").order("name")
  ]);
  if (error) throw new Error("Unable to load customers.");
  const customers = (data || []).filter(row => !search || [row.name,row.customer_code,row.phone,row.email].some(value => value?.toLowerCase().includes(search.toLowerCase())));
  return (
    <div className="mx-auto max-w-7xl space-y-6">
      <header><h1 className="text-2xl font-bold">Customers</h1><p className="mt-1 text-sm text-[#687B70]">Manage company customer records.</p></header>
      {canCreate && <section className="card p-5 sm:p-6"><h2 className="mb-4 font-semibold">Add customer</h2><CustomerForm canCreate={canCreate} canEdit={canEdit} /></section>}
      <section className="card overflow-hidden">
        <div className="flex items-center gap-3 border-b border-[#DDEFE4] px-5 py-4"><span className="dashboard-metric-icon"><Users size={18}/></span><h2 className="font-semibold">Customer list</h2></div>
        {customers.length === 0 ? <p className="p-6 text-sm text-[#687B70]">No active customers yet.</p> : <div className="divide-y divide-[#DDEFE4]">{customers.map(customer =>
          <AnimatedDisclosure key={customer.id} className="px-5" headerClassName="py-4" contentClassName="border-t border-[#DDEFE4] py-5" title={
            <div><p className="font-semibold text-black">{customer.name}</p><p className="mt-1 text-xs text-[#687B70]">{customer.customer_code || "No code"}{customer.phone ? ` · ${customer.phone}` : ""}</p></div>
          }>
            {canEdit ? <CustomerForm customer={customer} canCreate={canCreate} canEdit={canEdit} /> : <div className="text-sm text-[#687B70]">{customer.email || "-"}{customer.address ? ` · ${customer.address}` : ""}</div>}
          </AnimatedDisclosure>
        )}</div>}
      </section>
    </div>
  );
}

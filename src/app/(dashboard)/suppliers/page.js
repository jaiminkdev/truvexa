import { requirePermission } from "@/lib/permissions/authorize";
import { SupplierForm } from "@/features/companies/components/party-forms";
import { AnimatedDisclosure } from "@/components/animated-disclosure";
import { Truck } from "lucide-react";

export default async function SuppliersPage({ searchParams }) {
  let context;
  try { context = await requirePermission("suppliers.view"); }
  catch (error) {
    if (error.code === "FORBIDDEN") return <section className="card max-w-2xl p-7"><h1 className="text-xl font-bold">Access restricted</h1></section>;
    throw error;
  }
  const { supabase, membership } = context;
  const params = await searchParams;
  const search = String(params?.q || "").trim();
  const [{ data: canCreate }, { data: canEdit }, { data, error }] = await Promise.all([
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "suppliers.create" }),
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "suppliers.edit" }),
    supabase.from("suppliers").select("*").eq("company_id", membership.company_id).eq("status","active").order("name")
  ]);
  if (error) throw new Error("Unable to load suppliers.");
  const suppliers = (data || []).filter(row => !search || [row.name,row.supplier_code,row.phone,row.email].some(value => value?.toLowerCase().includes(search.toLowerCase())));
  return (
    <div className="mx-auto max-w-7xl space-y-6">
      <header><h1 className="text-2xl font-bold">Suppliers</h1><p className="mt-1 text-sm text-[#687B70]">Manage company supplier records.</p></header>
      {canCreate && <section className="card p-5 sm:p-6"><h2 className="mb-4 font-semibold">Add supplier</h2><SupplierForm canCreate={canCreate} canEdit={canEdit} /></section>}
      <section className="card overflow-hidden">
        <div className="flex items-center gap-3 border-b border-[#DDEFE4] px-5 py-4"><span className="dashboard-metric-icon"><Truck size={18}/></span><h2 className="font-semibold">Supplier list</h2></div>
        {suppliers.length === 0 ? <p className="p-6 text-sm text-[#687B70]">No active suppliers yet.</p> : <div className="divide-y divide-[#DDEFE4]">{suppliers.map(supplier =>
          <AnimatedDisclosure key={supplier.id} className="px-5" headerClassName="py-4" contentClassName="border-t border-[#DDEFE4] py-5" title={
            <div><p className="font-semibold text-black">{supplier.name}</p><p className="mt-1 text-xs text-[#687B70]">{supplier.supplier_code || "No code"}{supplier.phone ? ` · ${supplier.phone}` : ""}</p></div>
          }>
            {canEdit ? <SupplierForm supplier={supplier} canCreate={canCreate} canEdit={canEdit} /> : <div className="text-sm text-[#687B70]">{supplier.email || "-"}{supplier.address ? ` · ${supplier.address}` : ""}</div>}
          </AnimatedDisclosure>
        )}</div>}
      </section>
    </div>
  );
}

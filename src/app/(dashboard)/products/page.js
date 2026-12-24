import { requirePermission } from "@/lib/permissions/authorize";
import { ArchiveProductForm, CategoryForm, ProductForm } from "@/features/products/components/product-forms";
import { AnimatedDisclosure } from "@/components/animated-disclosure";
import { FolderTree, Package } from "lucide-react";

export default async function ProductsPage({ searchParams }) {
  let context;
  try {
    context = await requirePermission("products.view");
  } catch (error) {
    if (error.code === "FORBIDDEN") {
      return (
        <section className="card max-w-2xl p-7">
          <h1 className="text-xl font-bold">Access restricted</h1>
          <p className="mt-2 text-sm text-[#687B70]">You do not have permission to view products.</p>
        </section>
      );
    }
    throw error;
  }

  const { supabase, membership } = context;
  const resolvedSearchParams = await searchParams;
  const search = String(resolvedSearchParams?.q || "").trim();

  const [
    { data: canCreate, error: createError },
    { data: canEdit, error: editError },
    { data: canDelete, error: deleteError },
    categoriesResult,
    productsResult
  ] = await Promise.all([
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "products.create" }),
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "products.edit" }),
    supabase.rpc("has_company_permission", { p_company_id: membership.company_id, p_permission_key: "products.delete" }),
    supabase.from("product_categories").select("id,name,description").eq("company_id", membership.company_id).eq("status", "active").order("name"),
    supabase.from("products").select("id,category_id,name,sku,barcode,description,sale_price,cost_price,status").eq("company_id", membership.company_id).eq("status", "active").order("name")
  ]);

  if (createError || editError || deleteError || categoriesResult.error || productsResult.error) {
    throw new Error("Unable to load products.");
  }

  const categories = categoriesResult.data || [];
  const allProducts = productsResult.data || [];
  const normalizedSearch = search.toLowerCase();
  const products = normalizedSearch
    ? allProducts.filter(product =>
      product.name.toLowerCase().includes(normalizedSearch)
      || product.sku?.toLowerCase().includes(normalizedSearch)
      || product.barcode?.toLowerCase().includes(normalizedSearch)
    )
    : allProducts;

  return (
    <div className="mx-auto max-w-7xl space-y-6">
      <header>
        <h1 className="text-2xl font-bold tracking-tight text-black">Products</h1>
        <p className="mt-1 text-sm text-[#687B70]">Manage your company product catalogue.</p>
      </header>

      <div className="grid gap-6 xl:grid-cols-[320px_minmax(0,1fr)]">
        <section className="card self-start p-5 sm:p-6">
          <div className="mb-5 flex items-center gap-3">
            <span className="dashboard-metric-icon"><FolderTree size={18} /></span>
            <div>
              <h2 className="font-semibold text-black">Categories</h2>
              <p className="text-xs text-[#687B70]">{categories.length} active</p>
            </div>
          </div>
          {canCreate && (
            <div className="mb-5 border-b border-[#DDEFE4] pb-5">
              <CategoryForm canCreate={canCreate} canEdit={canEdit} />
            </div>
          )}
          {categories.length === 0 ? (
            <p className="text-sm text-[#687B70]">No categories yet.</p>
          ) : (
            <div className="space-y-2">
              {categories.map(category => (
                <AnimatedDisclosure
                  key={category.id}
                  className="rounded-xl border border-[#DDEFE4] bg-white"
                  headerClassName="px-3 py-3 transition-colors duration-200 hover:bg-[#F7FDF9]"
                  contentClassName="border-t border-[#DDEFE4] px-3 pb-3 pt-4"
                  title={category.name}
                  titleClassName="text-sm font-semibold text-black"
                >
                  <CategoryForm category={category} canCreate={canCreate} canEdit={canEdit} />
                </AnimatedDisclosure>
              ))}
            </div>
          )}
        </section>

        <section className="min-w-0 space-y-5">
          {canCreate && (
            <AnimatedDisclosure
              className="card overflow-hidden"
              headerClassName="px-5 py-4 text-sm transition-colors duration-200 hover:bg-[#F7FDF9] sm:px-6"
              contentClassName="border-t border-[#DDEFE4] p-5 sm:p-6"
              title="Add product"
            >
              <ProductForm categories={categories} canCreate={canCreate} canEdit={canEdit} />
            </AnimatedDisclosure>
          )}

          <section className="card overflow-hidden">
            <div className="flex flex-col gap-3 border-b border-[#DDEFE4] px-5 py-4 sm:flex-row sm:items-center sm:justify-between sm:px-6">
              <div className="flex items-center gap-3">
                <span className="dashboard-metric-icon"><Package size={18} /></span>
                <h2 className="font-semibold text-black">Product list</h2>
              </div>
              <form className="w-full sm:w-72" method="get">
                <label className="sr-only" htmlFor="product-search">Search products</label>
                <input id="product-search" className="field" name="q" defaultValue={search} placeholder="Search name, SKU or barcode" />
              </form>
            </div>

            {products.length === 0 ? (
              <p className="p-6 text-sm text-[#687B70]">{search ? "No products match your search." : "No active products yet."}</p>
            ) : (
              <div className="divide-y divide-[#DDEFE4]">
                {products.map(product => {
                  const category = categories.find(item => item.id === product.category_id);
                  return (
                    <AnimatedDisclosure
                      key={product.id}
                      className="px-5 sm:px-6"
                      headerClassName="py-4"
                      contentClassName="border-t border-[#DDEFE4] py-5"
                      titleClassName="block min-w-0 flex-1"
                      title={
                        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
                          <div className="min-w-0">
                            <p className="truncate font-semibold text-black">{product.name}</p>
                            <p className="mt-1 text-xs text-[#687B70]">{category?.name || "Uncategorised"}{product.sku ? ` · SKU ${product.sku}` : ""}</p>
                          </div>
                          <div className="shrink-0 text-right">
                            <p className="font-semibold text-[#142B20]">₹{Number(product.sale_price).toLocaleString("en-IN", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</p>
                            <p className="mt-1 text-xs text-[#687B70]">Cost ₹{Number(product.cost_price || 0).toLocaleString("en-IN", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</p>
                          </div>
                        </div>
                      }
                    >
                        {product.description && <p className="mb-4 text-sm leading-6 text-[#687B70]">{product.description}</p>}
                        {canEdit && <ProductForm categories={categories} product={product} canCreate={canCreate} canEdit={canEdit} />}
                        {canDelete && <div className="mt-4"><ArchiveProductForm product={product} canDelete={canDelete} /></div>}
                    </AnimatedDisclosure>
                  );
                })}
              </div>
            )}
          </section>
        </section>
      </div>
    </div>
  );
}

import Image from "next/image";
import { requirePermission } from "@/lib/permissions/authorize";
import { ArchiveProductForm, CategoryForm, ProductForm } from "@/features/products/components/product-forms";
import { ProductImageForm } from "@/features/products/components/product-image-forms";
import { AnimatedDisclosure } from "@/components/animated-disclosure";
import { PRODUCT_IMAGE_BUCKET } from "@/lib/products/images";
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
  const categoryFilter = typeof resolvedSearchParams?.category_id === "string"
    ? resolvedSearchParams.category_id
    : "";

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
    supabase.from("products").select("id,category_id,name,sku,barcode,description,sale_price,cost_price,low_stock_threshold,image_path,status").eq("company_id", membership.company_id).eq("status", "active").order("name")
  ]);

  if (createError || editError || deleteError || categoriesResult.error || productsResult.error) {
    throw new Error("Unable to load products.");
  }

  const categories = categoriesResult.data || [];
  const allProducts = productsResult.data || [];
  const normalizedSearch = search.toLowerCase();
  const products = allProducts.filter(product =>
    (!categoryFilter || product.category_id === categoryFilter)
    && (!normalizedSearch || (
      product.name.toLowerCase().includes(normalizedSearch)
      || product.sku?.toLowerCase().includes(normalizedSearch)
      || product.barcode?.toLowerCase().includes(normalizedSearch)
    ))
  );

  const productsWithImages = products.filter(product => product.image_path);
  let signedImageUrlsByPath = new Map();
  if (productsWithImages.length > 0) {
    const { data: signedImages, error: signedImagesError } = await supabase.storage
      .from(PRODUCT_IMAGE_BUCKET)
      .createSignedUrls(productsWithImages.map(product => product.image_path), 3600);

    if (signedImagesError) throw new Error(`Unable to load product images: ${signedImagesError.message}`);
    signedImageUrlsByPath = new Map((signedImages || []).map(image => [image.path, image.signedUrl]));
    if (productsWithImages.some(product => !signedImageUrlsByPath.get(product.image_path))) {
      throw new Error("Unable to create signed URLs for all product images.");
    }
  }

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
              <form className="grid w-full gap-2 sm:w-auto sm:grid-cols-[minmax(12rem,1fr)_12rem_auto]" method="get">
                <label className="sr-only" htmlFor="product-search">Search products</label>
                <input id="product-search" className="field" name="q" defaultValue={search} placeholder="Search name, SKU or barcode" />
                <label className="sr-only" htmlFor="product-category-filter">Filter by category</label>
                <select id="product-category-filter" className="field" name="category_id" defaultValue={categoryFilter}>
                  <option value="">All categories</option>
                  {categories.map(item => <option key={item.id} value={item.id}>{item.name}</option>)}
                </select>
                <button className="btn-secondary" type="submit">Search</button>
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
                          <div className="flex min-w-0 items-center gap-3">
                            {product.image_path ? (
                              <Image
                                src={signedImageUrlsByPath.get(product.image_path)}
                                alt=""
                                width={48}
                                height={48}
                                unoptimized
                                className="h-12 w-12 shrink-0 rounded-lg border border-[#DDEFE4] bg-[#F7FDF9] object-cover"
                              />
                            ) : (
                              <span className="dashboard-metric-icon h-12 w-12 shrink-0"><Package size={18} /></span>
                            )}
                            <div className="min-w-0">
                            <p className="truncate font-semibold text-black">{product.name}</p>
                            <p className="mt-1 text-xs text-[#687B70]">{category?.name || "Uncategorised"}{product.sku ? ` · SKU ${product.sku}` : ""}</p>
                            </div>
                          </div>
                          <div className="shrink-0 text-right">
                            <p className="font-semibold text-[#142B20]">₹{Number(product.sale_price).toLocaleString("en-IN", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</p>
                            <p className="mt-1 text-xs text-[#687B70]">Cost ₹{Number(product.cost_price || 0).toLocaleString("en-IN", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</p>
                          </div>
                        </div>
                      }
                    >
                        {canEdit && (
                          <ProductImageForm
                            key={`${product.id}-${product.image_path || "no-image"}`}
                            productId={product.id}
                            imageUrl={product.image_path ? signedImageUrlsByPath.get(product.image_path) : ""}
                          />
                        )}
                        {product.description && <p className="mt-4 text-sm leading-6 text-[#687B70]">{product.description}</p>}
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

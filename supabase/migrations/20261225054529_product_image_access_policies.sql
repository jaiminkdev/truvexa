create or replace function public.can_access_product_image(
  p_object_name text,
  p_permission_key text,
  p_require_active boolean default true
)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_company_id uuid;
  v_product_id uuid;
begin
  if p_permission_key is null
    or p_permission_key not in ('products.view', 'products.edit') then
    return false;
  end if;

  if p_object_name is null or p_object_name !~
    '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
  then
    return false;
  end if;

  v_company_id := split_part(p_object_name, '/', 1)::uuid;
  v_product_id := split_part(p_object_name, '/', 2)::uuid;

  if not public.is_active_company_member(v_company_id)
    or not public.has_company_permission(v_company_id, p_permission_key) then
    return false;
  end if;

  return exists (
    select 1
    from public.products p
    where p.company_id = v_company_id
      and p.id = v_product_id
      and (not coalesce(p_require_active, true) or p.status = 'active')
  );
end;
$$;

revoke all on function public.can_access_product_image(text,text,boolean) from public, anon;
grant execute on function public.can_access_product_image(text,text,boolean) to authenticated;

drop policy if exists "Company product viewers can read product images" on storage.objects;
create policy "Company product viewers and editors can read product images"
on storage.objects for select to authenticated
using (
  bucket_id = 'product-images'
  and (
    public.can_access_product_image(name, 'products.view')
    or public.can_access_product_image(name, 'products.edit')
  )
);

drop policy if exists "Product editors can upload product images" on storage.objects;
create policy "Product editors can upload product images"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'product-images'
  and public.can_access_product_image(name, 'products.edit')
);

drop policy if exists "Product editors can update product images" on storage.objects;
create policy "Product editors can update product images"
on storage.objects for update to authenticated
using (
  bucket_id = 'product-images'
  and public.can_access_product_image(name, 'products.edit')
)
with check (
  bucket_id = 'product-images'
  and public.can_access_product_image(name, 'products.edit')
);

drop policy if exists "Product editors can remove product images" on storage.objects;
create policy "Product editors can remove product images"
on storage.objects for delete to authenticated
using (
  bucket_id = 'product-images'
  and public.can_access_product_image(name, 'products.edit', false)
);
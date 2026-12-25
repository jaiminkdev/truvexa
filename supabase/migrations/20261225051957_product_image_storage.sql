-- Company-private product images in Supabase Storage

alter table public.products
  add column image_path text;

comment on column public.products.image_path is
  'Private object key in the product-images bucket; never store a public URL here.';

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'product-images',
  'product-images',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy "Company product viewers can read product images"
on storage.objects for select to authenticated
using (
  bucket_id = 'product-images'
  and exists (
    select 1
    from public.products p
    where p.company_id::text = (storage.foldername(name))[1]
      and p.id::text = (storage.foldername(name))[2]
      and p.status = 'active'
      and public.is_active_company_member(p.company_id)
      and public.has_company_permission(p.company_id, 'products.view')
  )
);

create policy "Product editors can upload product images"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'product-images'
  and exists (
    select 1
    from public.products p
    where p.company_id::text = (storage.foldername(name))[1]
      and p.id::text = (storage.foldername(name))[2]
      and p.status = 'active'
      and public.is_active_company_member(p.company_id)
      and public.has_company_permission(p.company_id, 'products.edit')
  )
);

create policy "Product editors can remove product images"
on storage.objects for delete to authenticated
using (
  bucket_id = 'product-images'
  and exists (
    select 1
    from public.products p
    where p.company_id::text = (storage.foldername(name))[1]
      and p.id::text = (storage.foldername(name))[2]
      and public.is_active_company_member(p.company_id)
      and public.has_company_permission(p.company_id, 'products.edit')
  )
);

create or replace function public.set_product_image(
  p_product_id uuid,
  p_image_path text
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_previous_path text;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'products.edit') then
    raise exception 'products.edit permission required';
  end if;

  if p_image_path is not null and p_image_path !~
    ('^' || v_company_id::text || '/' || p_product_id::text || '/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$')
  then
    raise exception 'Invalid product image path';
  end if;

  select image_path
  into v_previous_path
  from public.products
  where id = p_product_id
    and company_id = v_company_id
    and status = 'active'
  for update;

  if not found then raise exception 'Product not found'; end if;

  if p_image_path is not null and not exists (
    select 1
    from storage.objects
    where bucket_id = 'product-images'
      and name = p_image_path
  ) then
    raise exception 'Product image object not found';
  end if;

  update public.products
  set image_path = p_image_path,
      updated_at = now()
  where id = p_product_id
    and company_id = v_company_id;

  return v_previous_path;
end;
$$;

revoke all on function public.set_product_image(uuid,text) from public, anon;
grant execute on function public.set_product_image(uuid,text) to authenticated;
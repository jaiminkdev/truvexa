alter table public.products
  add column low_stock_threshold numeric(14,3) not null default 0
  constraint products_low_stock_threshold_nonnegative check (low_stock_threshold >= 0);

comment on column public.products.low_stock_threshold is
  'Available quantity at or below which an active product is considered low stock. Zero disables low-stock status.';

create or replace function public.inventory_stock_status(
  p_quantity numeric,
  p_low_stock_threshold numeric
)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when coalesce(p_quantity, 0) <= 0 then 'Out of Stock'
    when coalesce(p_low_stock_threshold, 0) > 0
      and p_quantity <= p_low_stock_threshold then 'Low Stock'
    else 'In Stock'
  end;
$$;

revoke all on function public.inventory_stock_status(numeric,numeric) from public, anon;
grant execute on function public.inventory_stock_status(numeric,numeric) to authenticated;

create or replace function public.create_product_with_low_stock_threshold(
  p_category_id uuid,
  p_name text,
  p_sku text,
  p_barcode text,
  p_description text,
  p_sale_price numeric,
  p_cost_price numeric,
  p_opening_stock numeric,
  p_low_stock_threshold numeric
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_product_id uuid;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'products.create') then
    raise exception 'products.create permission required';
  end if;
  if p_low_stock_threshold is null or p_low_stock_threshold < 0 then
    raise exception 'Low-stock threshold cannot be negative';
  end if;
  if p_low_stock_threshold <> round(p_low_stock_threshold, 3) then
    raise exception 'Low-stock threshold supports at most three decimal places';
  end if;

  v_product_id := public.create_product(
    p_category_id,
    p_name,
    p_sku,
    p_barcode,
    p_description,
    p_sale_price,
    p_cost_price,
    p_opening_stock
  );

  update public.products
  set low_stock_threshold = p_low_stock_threshold,
      updated_at = now()
  where id = v_product_id
    and company_id = v_company_id
    and status = 'active';

  if not found then raise exception 'Product not found'; end if;
  return v_product_id;
end;
$$;

create or replace function public.update_product_with_low_stock_threshold(
  p_product_id uuid,
  p_category_id uuid,
  p_name text,
  p_sku text,
  p_barcode text,
  p_description text,
  p_sale_price numeric,
  p_cost_price numeric,
  p_low_stock_threshold numeric
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'products.edit') then
    raise exception 'products.edit permission required';
  end if;
  if p_low_stock_threshold is null or p_low_stock_threshold < 0 then
    raise exception 'Low-stock threshold cannot be negative';
  end if;
  if p_low_stock_threshold <> round(p_low_stock_threshold, 3) then
    raise exception 'Low-stock threshold supports at most three decimal places';
  end if;

  perform public.update_product(
    p_product_id,
    p_category_id,
    p_name,
    p_sku,
    p_barcode,
    p_description,
    p_sale_price,
    p_cost_price
  );

  update public.products
  set low_stock_threshold = p_low_stock_threshold,
      updated_at = now()
  where id = p_product_id
    and company_id = v_company_id
    and status = 'active';

  if not found then raise exception 'Product not found'; end if;
end;
$$;

revoke all on function public.create_product_with_low_stock_threshold(uuid,text,text,text,text,numeric,numeric,numeric,numeric) from public, anon;
revoke all on function public.update_product_with_low_stock_threshold(uuid,uuid,text,text,text,text,numeric,numeric,numeric) from public, anon;
grant execute on function public.create_product_with_low_stock_threshold(uuid,text,text,text,text,numeric,numeric,numeric,numeric) to authenticated;
grant execute on function public.update_product_with_low_stock_threshold(uuid,uuid,text,text,text,text,numeric,numeric,numeric) to authenticated;
-- Truvexa product cost price and stock status foundation

alter table public.products
  add column if not exists cost_price numeric(14,2) not null default 0
  constraint products_cost_price_nonnegative check (cost_price >= 0);

alter table public.inventory_movements
  add column if not exists unit_cost numeric(14,2)
  constraint inventory_movements_unit_cost_nonnegative check (unit_cost is null or unit_cost >= 0);

comment on column public.products.cost_price is
  'Company-maintained core product cost. Transaction purchase prices must be stored separately on purchase items.';

comment on column public.inventory_movements.unit_cost is
  'Cost snapshot applicable to this movement. Purchase receipts should use the actual purchase item unit cost, not a later product cost.';

create or replace function public.inventory_stock_status(p_quantity numeric)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when coalesce(p_quantity, 0) = 0 then 'Out of Stock'
    else 'In Stock'
  end;
$$;

revoke all on function public.inventory_stock_status(numeric) from public, anon;
grant execute on function public.inventory_stock_status(numeric) to authenticated;

drop function if exists public.create_product(uuid,text,text,text,text,numeric,numeric);

create or replace function public.create_product(
  p_category_id uuid,
  p_name text,
  p_sku text,
  p_barcode text,
  p_description text,
  p_sale_price numeric,
  p_cost_price numeric,
  p_opening_stock numeric default 0
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_product_id uuid;
  v_opening numeric := coalesce(p_opening_stock, 0);
  v_category_valid boolean;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'products.create') then
    raise exception 'products.create permission required';
  end if;
  if char_length(trim(coalesce(p_name, ''))) not between 2 and 160 then
    raise exception 'Product name must contain between 2 and 160 characters';
  end if;
  if coalesce(p_sale_price, -1) < 0 then raise exception 'Sale price cannot be negative'; end if;
  if coalesce(p_cost_price, -1) < 0 then raise exception 'Cost price cannot be negative'; end if;
  if v_opening < 0 then raise exception 'Opening stock cannot be negative'; end if;
  if v_opening > 0 and not public.has_company_permission(v_company_id, 'inventory.adjust') then
    raise exception 'inventory.adjust permission required';
  end if;

  if p_category_id is not null then
    select exists (
      select 1 from public.product_categories
      where id = p_category_id
        and company_id = v_company_id
        and status = 'active'
    ) into v_category_valid;
    if not v_category_valid then raise exception 'Category not found'; end if;
  end if;

  insert into public.products (
    company_id, category_id, name, sku, barcode, description, sale_price, cost_price
  ) values (
    v_company_id,
    p_category_id,
    trim(p_name),
    nullif(trim(coalesce(p_sku, '')), ''),
    nullif(trim(coalesce(p_barcode, '')), ''),
    nullif(trim(coalesce(p_description, '')), ''),
    round(coalesce(p_sale_price, 0), 2),
    round(coalesce(p_cost_price, 0), 2)
  )
  returning id into v_product_id;

  insert into public.inventory_balances (company_id, product_id, quantity)
  values (v_company_id, v_product_id, 0);

  if v_opening > 0 then
    update public.inventory_balances
    set quantity = v_opening, updated_at = now()
    where company_id = v_company_id and product_id = v_product_id;

    insert into public.inventory_movements (
      company_id, product_id, movement_type, quantity_delta,
      balance_after, reference, source_type, unit_cost, created_by
    ) values (
      v_company_id, v_product_id, 'opening', v_opening,
      v_opening, 'Opening stock', 'product',
      round(coalesce(p_cost_price, 0), 2), auth.uid()
    );
  end if;

  return v_product_id;
end;
$$;

drop function if exists public.update_product(uuid,uuid,text,text,text,text,numeric);

create or replace function public.update_product(
  p_product_id uuid,
  p_category_id uuid,
  p_name text,
  p_sku text,
  p_barcode text,
  p_description text,
  p_sale_price numeric,
  p_cost_price numeric
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_category_valid boolean;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'products.edit') then
    raise exception 'products.edit permission required';
  end if;
  if char_length(trim(coalesce(p_name, ''))) not between 2 and 160 then
    raise exception 'Product name must contain between 2 and 160 characters';
  end if;
  if coalesce(p_sale_price, -1) < 0 then raise exception 'Sale price cannot be negative'; end if;
  if coalesce(p_cost_price, -1) < 0 then raise exception 'Cost price cannot be negative'; end if;

  if p_category_id is not null then
    select exists (
      select 1 from public.product_categories
      where id = p_category_id
        and company_id = v_company_id
        and status = 'active'
    ) into v_category_valid;
    if not v_category_valid then raise exception 'Category not found'; end if;
  end if;

  update public.products
  set category_id = p_category_id,
      name = trim(p_name),
      sku = nullif(trim(coalesce(p_sku, '')), ''),
      barcode = nullif(trim(coalesce(p_barcode, '')), ''),
      description = nullif(trim(coalesce(p_description, '')), ''),
      sale_price = round(coalesce(p_sale_price, 0), 2),
      cost_price = round(coalesce(p_cost_price, 0), 2),
      updated_at = now()
  where id = p_product_id
    and company_id = v_company_id
    and status = 'active';

  if not found then raise exception 'Product not found'; end if;
end;
$$;

create or replace function public.adjust_inventory(
  p_product_id uuid,
  p_quantity_delta numeric,
  p_reference text default null
)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_product_exists boolean;
  v_cost_price numeric;
  v_previous numeric;
  v_after numeric;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'inventory.adjust') then
    raise exception 'inventory.adjust permission required';
  end if;
  if coalesce(p_quantity_delta, 0) = 0 then
    raise exception 'Adjustment quantity cannot be zero';
  end if;

  select exists (
    select 1 from public.products
    where id = p_product_id
      and company_id = v_company_id
      and status = 'active'
  ) into v_product_exists;
  if not v_product_exists then raise exception 'Product not found'; end if;

  select cost_price
  into v_cost_price
  from public.products
  where id = p_product_id
    and company_id = v_company_id;

  select quantity
  into v_previous
  from public.inventory_balances
  where company_id = v_company_id and product_id = p_product_id
  for update;

  if v_previous is null then
    insert into public.inventory_balances (company_id, product_id, quantity)
    values (v_company_id, p_product_id, 0)
    returning quantity into v_previous;
  end if;

  v_after := v_previous + p_quantity_delta;
  if v_after < 0 then raise exception 'Adjustment would make stock negative'; end if;

  update public.inventory_balances
  set quantity = v_after, updated_at = now()
  where company_id = v_company_id and product_id = p_product_id;

  insert into public.inventory_movements (
    company_id, product_id, movement_type, quantity_delta,
    balance_after, reference, source_type, unit_cost, created_by
  ) values (
    v_company_id, p_product_id, 'manual_adjustment', p_quantity_delta,
    v_after, nullif(trim(coalesce(p_reference, '')), ''),
    'manual_adjustment', v_cost_price, auth.uid()
  );

  return v_after;
end;
$$;

revoke all on function public.create_product(uuid,text,text,text,text,numeric,numeric,numeric) from public, anon;
revoke all on function public.update_product(uuid,uuid,text,text,text,text,numeric,numeric) from public, anon;
revoke all on function public.adjust_inventory(uuid,numeric,text) from public, anon;

grant execute on function public.create_product(uuid,text,text,text,text,numeric,numeric,numeric) to authenticated;
grant execute on function public.update_product(uuid,uuid,text,text,text,text,numeric,numeric) to authenticated;
grant execute on function public.adjust_inventory(uuid,numeric,text) to authenticated;
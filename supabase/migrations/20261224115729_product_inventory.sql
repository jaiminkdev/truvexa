-- Truvexa product catalogue and inventory foundation

create table public.product_categories (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 2 and 100),
  description text,
  status text not null default 'active' check (status in ('active','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id)
);

create unique index product_categories_company_name_idx
  on public.product_categories(company_id, lower(trim(name)))
  where status = 'active';

create table public.products (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  category_id uuid,
  name text not null check (char_length(trim(name)) between 2 and 160),
  sku text check (sku is null or char_length(trim(sku)) between 1 and 64),
  barcode text check (barcode is null or char_length(trim(barcode)) between 1 and 64),
  description text,
  sale_price numeric(14,2) not null default 0 check (sale_price >= 0),
  status text not null default 'active' check (status in ('active','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id),
  foreign key (company_id, category_id)
    references public.product_categories(company_id, id)
);

create unique index products_company_sku_idx
  on public.products(company_id, lower(trim(sku)))
  where status = 'active' and sku is not null;
create unique index products_company_barcode_idx
  on public.products(company_id, lower(trim(barcode)))
  where status = 'active' and barcode is not null;
create index products_company_category_idx
  on public.products(company_id, category_id);
create index products_company_name_idx
  on public.products(company_id, lower(trim(name)));

create table public.inventory_balances (
  company_id uuid not null references public.companies(id) on delete cascade,
  product_id uuid not null,
  quantity numeric(14,3) not null default 0 check (quantity >= 0),
  updated_at timestamptz not null default now(),
  primary key (company_id, product_id),
  foreign key (company_id, product_id)
    references public.products(company_id, id) on delete cascade
);

create table public.inventory_movements (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  product_id uuid not null,
  movement_type text not null check (movement_type in (
    'opening',
    'manual_adjustment',
    'purchase_receipt',
    'sale_dispatch',
    'sale_return'
  )),
  quantity_delta numeric(14,3) not null check (quantity_delta <> 0),
  balance_after numeric(14,3) not null check (balance_after >= 0),
  reference text,
  source_type text,
  source_id uuid,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  foreign key (company_id, product_id)
    references public.products(company_id, id)
);

create index inventory_movements_company_product_idx
  on public.inventory_movements(company_id, product_id, created_at desc);
create index inventory_movements_company_created_idx
  on public.inventory_movements(company_id, created_at desc);

alter table public.product_categories enable row level security;
alter table public.products enable row level security;
alter table public.inventory_balances enable row level security;
alter table public.inventory_movements enable row level security;

create policy "Members with product access can view categories"
on public.product_categories for select to authenticated
using (
  public.is_active_company_member(company_id)
  and public.has_company_permission(company_id, 'products.view')
);

create policy "Members with product access can view products"
on public.products for select to authenticated
using (
  public.is_active_company_member(company_id)
  and public.has_company_permission(company_id, 'products.view')
);

create policy "Members with inventory access can view balances"
on public.inventory_balances for select to authenticated
using (
  public.is_active_company_member(company_id)
  and public.has_company_permission(company_id, 'inventory.view')
);

create policy "Members with movement access can view movements"
on public.inventory_movements for select to authenticated
using (
  public.is_active_company_member(company_id)
  and public.has_company_permission(company_id, 'inventory.view_movements')
);

grant select on public.product_categories, public.products,
  public.inventory_balances, public.inventory_movements to authenticated;

create or replace function public.get_active_company_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select cm.company_id
  from public.company_members cm
  join public.companies c on c.id = cm.company_id
  where cm.user_id = auth.uid()
    and cm.status = 'active'
    and c.status = 'active'
  limit 1;
$$;

revoke all on function public.get_active_company_id() from public, anon;
grant execute on function public.get_active_company_id() to authenticated;

create or replace function public.create_product_category(
  p_name text,
  p_description text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_category_id uuid;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'products.create') then
    raise exception 'products.create permission required';
  end if;
  if char_length(trim(coalesce(p_name, ''))) not between 2 and 100 then
    raise exception 'Category name must contain between 2 and 100 characters';
  end if;

  insert into public.product_categories (company_id, name, description)
  values (
    v_company_id,
    trim(p_name),
    nullif(trim(coalesce(p_description, '')), '')
  )
  returning id into v_category_id;

  return v_category_id;
end;
$$;

create or replace function public.update_product_category(
  p_category_id uuid,
  p_name text,
  p_description text default null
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
  if char_length(trim(coalesce(p_name, ''))) not between 2 and 100 then
    raise exception 'Category name must contain between 2 and 100 characters';
  end if;

  update public.product_categories
  set name = trim(p_name),
      description = nullif(trim(coalesce(p_description, '')), ''),
      updated_at = now()
  where id = p_category_id
    and company_id = v_company_id
    and status = 'active';

  if not found then raise exception 'Category not found'; end if;
end;
$$;

create or replace function public.create_product(
  p_category_id uuid,
  p_name text,
  p_sku text,
  p_barcode text,
  p_description text,
  p_sale_price numeric,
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
    company_id, category_id, name, sku, barcode, description, sale_price
  ) values (
    v_company_id,
    p_category_id,
    trim(p_name),
    nullif(trim(coalesce(p_sku, '')), ''),
    nullif(trim(coalesce(p_barcode, '')), ''),
    nullif(trim(coalesce(p_description, '')), ''),
    round(coalesce(p_sale_price, 0), 2)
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
      balance_after, reference, source_type, created_by
    ) values (
      v_company_id, v_product_id, 'opening', v_opening,
      v_opening, 'Opening stock', 'product', auth.uid()
    );
  end if;

  return v_product_id;
end;
$$;

create or replace function public.update_product(
  p_product_id uuid,
  p_category_id uuid,
  p_name text,
  p_sku text,
  p_barcode text,
  p_description text,
  p_sale_price numeric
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
      updated_at = now()
  where id = p_product_id
    and company_id = v_company_id
    and status = 'active';

  if not found then raise exception 'Product not found'; end if;
end;
$$;

create or replace function public.archive_product(p_product_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_quantity numeric;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'products.delete') then
    raise exception 'products.delete permission required';
  end if;

  select coalesce(quantity, 0)
  into v_quantity
  from public.inventory_balances
  where company_id = v_company_id and product_id = p_product_id;

  if coalesce(v_quantity, 0) <> 0 then
    raise exception 'Cannot archive a product with stock on hand';
  end if;

  update public.products
  set status = 'archived', updated_at = now()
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
    balance_after, reference, source_type, created_by
  ) values (
    v_company_id, p_product_id, 'manual_adjustment', p_quantity_delta,
    v_after, nullif(trim(coalesce(p_reference, '')), ''),
    'manual_adjustment', auth.uid()
  );

  return v_after;
end;
$$;

revoke all on function public.create_product_category(text,text) from public, anon;
revoke all on function public.update_product_category(uuid,text,text) from public, anon;
revoke all on function public.create_product(uuid,text,text,text,text,numeric,numeric) from public, anon;
revoke all on function public.update_product(uuid,uuid,text,text,text,text,numeric) from public, anon;
revoke all on function public.archive_product(uuid) from public, anon;
revoke all on function public.adjust_inventory(uuid,numeric,text) from public, anon;

grant execute on function public.create_product_category(text,text) to authenticated;
grant execute on function public.update_product_category(uuid,text,text) to authenticated;
grant execute on function public.create_product(uuid,text,text,text,text,numeric,numeric) to authenticated;
grant execute on function public.update_product(uuid,uuid,text,text,text,text,numeric) to authenticated;
grant execute on function public.archive_product(uuid) to authenticated;
grant execute on function public.adjust_inventory(uuid,numeric,text) to authenticated;
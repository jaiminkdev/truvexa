-- Truvexa: customers, suppliers and purchase receiving

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 2 and 160),
  customer_code text check (customer_code is null or char_length(trim(customer_code)) between 1 and 64),
  phone text check (phone is null or char_length(trim(phone)) <= 32),
  email text check (email is null or char_length(trim(email)) <= 160),
  gstin text check (gstin is null or gstin ~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
  address text,
  status text not null default 'active' check (status in ('active','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id)
);

create unique index customers_company_code_idx
  on public.customers(company_id, lower(trim(customer_code)))
  where status = 'active' and customer_code is not null;
create index customers_company_name_idx
  on public.customers(company_id, lower(trim(name)));

create table public.suppliers (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 2 and 160),
  supplier_code text check (supplier_code is null or char_length(trim(supplier_code)) between 1 and 64),
  phone text check (phone is null or char_length(trim(phone)) <= 32),
  email text check (email is null or char_length(trim(email)) <= 160),
  gstin text check (gstin is null or gstin ~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
  address text,
  status text not null default 'active' check (status in ('active','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id)
);

create unique index suppliers_company_code_idx
  on public.suppliers(company_id, lower(trim(supplier_code)))
  where status = 'active' and supplier_code is not null;
create index suppliers_company_name_idx
  on public.suppliers(company_id, lower(trim(name)));

create table public.purchases (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  supplier_id uuid not null,
  purchase_number text not null,
  status text not null default 'draft'
    check (status in ('draft','ordered','partially_received','received','cancelled')),
  notes text,
  subtotal numeric(14,2) not null default 0 check (subtotal >= 0),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id),
  unique (company_id, purchase_number),
  foreign key (company_id, supplier_id)
    references public.suppliers(company_id, id)
);

create index purchases_company_status_idx
  on public.purchases(company_id, status, created_at desc);
create index purchases_company_supplier_idx
  on public.purchases(company_id, supplier_id);

create table public.purchase_items (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  purchase_id uuid not null,
  product_id uuid not null,
  ordered_quantity numeric(14,3) not null check (ordered_quantity > 0),
  received_quantity numeric(14,3) not null default 0
    check (received_quantity >= 0 and received_quantity <= ordered_quantity),
  unit_cost numeric(14,2) not null check (unit_cost >= 0),
  line_total numeric(14,2) not null check (line_total >= 0),
  created_at timestamptz not null default now(),
  unique (company_id, id),
  foreign key (company_id, purchase_id)
    references public.purchases(company_id, id) on delete cascade,
  foreign key (company_id, product_id)
    references public.products(company_id, id)
);

create index purchase_items_purchase_idx
  on public.purchase_items(purchase_id);

create table public.purchase_receipts (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  purchase_id uuid not null,
  request_id uuid not null,
  reference text,
  received_by uuid not null references auth.users(id),
  received_at timestamptz not null default now(),
  unique (company_id, id),
  unique (company_id, purchase_id, request_id),
  foreign key (company_id, purchase_id)
    references public.purchases(company_id, id)
);

create table public.purchase_receipt_items (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  receipt_id uuid not null,
  purchase_item_id uuid not null,
  product_id uuid not null,
  quantity_received numeric(14,3) not null check (quantity_received > 0),
  unit_cost numeric(14,2) not null check (unit_cost >= 0),
  foreign key (company_id, receipt_id)
    references public.purchase_receipts(company_id, id) on delete cascade,
  foreign key (company_id, purchase_item_id)
    references public.purchase_items(company_id, id),
  foreign key (company_id, product_id)
    references public.products(company_id, id)
);

alter table public.customers enable row level security;
alter table public.suppliers enable row level security;
alter table public.purchases enable row level security;
alter table public.purchase_items enable row level security;
alter table public.purchase_receipts enable row level security;
alter table public.purchase_receipt_items enable row level security;

create policy "Members can view customers" on public.customers for select to authenticated
using (public.is_active_company_member(company_id) and public.has_company_permission(company_id, 'customers.view'));
create policy "Members can view suppliers" on public.suppliers for select to authenticated
using (public.is_active_company_member(company_id) and public.has_company_permission(company_id, 'suppliers.view'));
create policy "Members can view purchases" on public.purchases for select to authenticated
using (public.is_active_company_member(company_id) and public.has_company_permission(company_id, 'purchases.view'));
create policy "Members can view purchase items" on public.purchase_items for select to authenticated
using (public.is_active_company_member(company_id) and public.has_company_permission(company_id, 'purchases.view'));
create policy "Members can view purchase receipts" on public.purchase_receipts for select to authenticated
using (public.is_active_company_member(company_id) and public.has_company_permission(company_id, 'purchases.view'));
create policy "Members can view purchase receipt items" on public.purchase_receipt_items for select to authenticated
using (public.is_active_company_member(company_id) and public.has_company_permission(company_id, 'purchases.view'));

grant select on public.customers, public.suppliers, public.purchases, public.purchase_items,
  public.purchase_receipts, public.purchase_receipt_items to authenticated;

create or replace function public.create_customer(
  p_name text,
  p_customer_code text default null,
  p_phone text default null,
  p_email text default null,
  p_gstin text default null,
  p_address text default null
) returns uuid language plpgsql security definer set search_path = '' as $$
declare v_company_id uuid := public.get_active_company_id(); v_id uuid;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'customers.create') then raise exception 'customers.create permission required'; end if;
  if char_length(trim(coalesce(p_name,''))) not between 2 and 160 then raise exception 'Customer name must contain between 2 and 160 characters'; end if;
  insert into public.customers (company_id,name,customer_code,phone,email,gstin,address)
  values (v_company_id,trim(p_name),nullif(trim(coalesce(p_customer_code,'')),''),nullif(trim(coalesce(p_phone,'')),''),nullif(trim(coalesce(p_email,'')),''),nullif(upper(trim(coalesce(p_gstin,''))),''),nullif(trim(coalesce(p_address,'')),''))
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.update_customer(
  p_customer_id uuid, p_name text, p_customer_code text default null, p_phone text default null,
  p_email text default null, p_gstin text default null, p_address text default null
) returns void language plpgsql security definer set search_path = '' as $$
declare v_company_id uuid := public.get_active_company_id();
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'customers.edit') then raise exception 'customers.edit permission required'; end if;
  update public.customers set name=trim(p_name), customer_code=nullif(trim(coalesce(p_customer_code,'')),''),
    phone=nullif(trim(coalesce(p_phone,'')),''), email=nullif(trim(coalesce(p_email,'')),''),
    gstin=nullif(upper(trim(coalesce(p_gstin,''))),''), address=nullif(trim(coalesce(p_address,'')),''), updated_at=now()
  where id=p_customer_id and company_id=v_company_id and status='active';
  if not found then raise exception 'Customer not found'; end if;
end;
$$;

create or replace function public.create_supplier(
  p_name text, p_supplier_code text default null, p_phone text default null, p_email text default null,
  p_gstin text default null, p_address text default null
) returns uuid language plpgsql security definer set search_path = '' as $$
declare v_company_id uuid := public.get_active_company_id(); v_id uuid;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'suppliers.create') then raise exception 'suppliers.create permission required'; end if;
  if char_length(trim(coalesce(p_name,''))) not between 2 and 160 then raise exception 'Supplier name must contain between 2 and 160 characters'; end if;
  insert into public.suppliers (company_id,name,supplier_code,phone,email,gstin,address)
  values (v_company_id,trim(p_name),nullif(trim(coalesce(p_supplier_code,'')),''),nullif(trim(coalesce(p_phone,'')),''),nullif(trim(coalesce(p_email,'')),''),nullif(upper(trim(coalesce(p_gstin,''))),''),nullif(trim(coalesce(p_address,'')),''))
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.update_supplier(
  p_supplier_id uuid, p_name text, p_supplier_code text default null, p_phone text default null,
  p_email text default null, p_gstin text default null, p_address text default null
) returns void language plpgsql security definer set search_path = '' as $$
declare v_company_id uuid := public.get_active_company_id();
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'suppliers.edit') then raise exception 'suppliers.edit permission required'; end if;
  update public.suppliers set name=trim(p_name), supplier_code=nullif(trim(coalesce(p_supplier_code,'')),''),
    phone=nullif(trim(coalesce(p_phone,'')),''), email=nullif(trim(coalesce(p_email,'')),''),
    gstin=nullif(upper(trim(coalesce(p_gstin,''))),''), address=nullif(trim(coalesce(p_address,'')),''), updated_at=now()
  where id=p_supplier_id and company_id=v_company_id and status='active';
  if not found then raise exception 'Supplier not found'; end if;
end;
$$;

create or replace function public.create_purchase(
  p_supplier_id uuid, p_items jsonb, p_notes text default null
) returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_purchase_id uuid;
  v_purchase_number text;
  v_item record;
  v_subtotal numeric(14,2) := 0;
  v_count integer;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'purchases.create') then raise exception 'purchases.create permission required'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then raise exception 'Add at least one purchase item'; end if;
  if not exists (select 1 from public.suppliers where id=p_supplier_id and company_id=v_company_id and status='active') then raise exception 'Supplier not found'; end if;

  perform pg_advisory_xact_lock(hashtext(v_company_id::text));
  select count(*) into v_count from public.purchases where company_id=v_company_id;
  v_purchase_number := 'PO-' || to_char(now(),'YYYY') || '-' || lpad((v_count + 1)::text, 5, '0');

  insert into public.purchases (company_id,supplier_id,purchase_number,status,notes,created_by)
  values (v_company_id,p_supplier_id,v_purchase_number,'draft',nullif(trim(coalesce(p_notes,'')),''),auth.uid())
  returning id into v_purchase_id;

  for v_item in
    select * from jsonb_to_recordset(p_items) as x(product_id uuid, quantity numeric, unit_cost numeric)
  loop
    if v_item.quantity is null or v_item.quantity <= 0 or v_item.quantity <> round(v_item.quantity,3) then raise exception 'Purchase quantity must be positive with at most three decimal places'; end if;
    if v_item.unit_cost is null or v_item.unit_cost < 0 or v_item.unit_cost <> round(v_item.unit_cost,2) then raise exception 'Purchase unit cost must be valid'; end if;
    if not exists (select 1 from public.products where id=v_item.product_id and company_id=v_company_id and status='active') then raise exception 'Product not found'; end if;
    insert into public.purchase_items (company_id,purchase_id,product_id,ordered_quantity,unit_cost,line_total)
    values (v_company_id,v_purchase_id,v_item.product_id,v_item.quantity,round(v_item.unit_cost,2),round(v_item.quantity * v_item.unit_cost,2));
    v_subtotal := v_subtotal + round(v_item.quantity * v_item.unit_cost,2);
  end loop;

  update public.purchases set subtotal=v_subtotal,updated_at=now() where id=v_purchase_id;
  return v_purchase_id;
end;
$$;

create or replace function public.confirm_purchase(p_purchase_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare v_company_id uuid := public.get_active_company_id();
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'purchases.create') then raise exception 'purchases.create permission required'; end if;
  update public.purchases set status='ordered',updated_at=now()
  where id=p_purchase_id and company_id=v_company_id and status='draft';
  if not found then raise exception 'Purchase cannot be confirmed'; end if;
end;
$$;

create or replace function public.receive_purchase(
  p_purchase_id uuid, p_items jsonb, p_request_id uuid, p_reference text default null
) returns void language plpgsql security definer set search_path = '' as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_receipt_id uuid;
  v_item record;
  v_purchase_item public.purchase_items%rowtype;
  v_remaining numeric;
  v_previous numeric;
  v_after numeric;
  v_any_received boolean := false;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'purchases.approve') then raise exception 'purchases.approve permission required'; end if;
  if p_request_id is null then raise exception 'Purchase receipt request ID is required'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then raise exception 'Add at least one received quantity'; end if;

  select r.id into v_receipt_id from public.purchase_receipts r
  where r.company_id=v_company_id and r.purchase_id=p_purchase_id and r.request_id=p_request_id;
  if found then return; end if;

  if not exists (
    select 1 from public.purchases
    where id=p_purchase_id and company_id=v_company_id and status in ('ordered','partially_received')
  ) then raise exception 'Purchase cannot receive goods'; end if;

  insert into public.purchase_receipts (company_id,purchase_id,request_id,reference,received_by)
  values (v_company_id,p_purchase_id,p_request_id,nullif(trim(coalesce(p_reference,'')),''),auth.uid())
  returning id into v_receipt_id;

  for v_item in
    select * from jsonb_to_recordset(p_items) as x(purchase_item_id uuid, quantity numeric)
  loop
    if v_item.quantity is null or v_item.quantity <= 0 or v_item.quantity <> round(v_item.quantity,3) then raise exception 'Received quantity must be positive with at most three decimal places'; end if;
    select * into v_purchase_item from public.purchase_items
      where id=v_item.purchase_item_id and purchase_id=p_purchase_id and company_id=v_company_id
      for update;
    if not found then raise exception 'Purchase item not found'; end if;
    v_remaining := v_purchase_item.ordered_quantity - v_purchase_item.received_quantity;
    if v_item.quantity > v_remaining then raise exception 'Received quantity exceeds remaining quantity'; end if;

    update public.purchase_items set received_quantity=received_quantity+v_item.quantity
      where id=v_purchase_item.id;

    select quantity into v_previous from public.inventory_balances
      where company_id=v_company_id and product_id=v_purchase_item.product_id for update;
    if v_previous is null then
      insert into public.inventory_balances (company_id,product_id,quantity)
      values (v_company_id,v_purchase_item.product_id,0) returning quantity into v_previous;
    end if;
    v_after := v_previous + v_item.quantity;
    update public.inventory_balances set quantity=v_after,updated_at=now()
      where company_id=v_company_id and product_id=v_purchase_item.product_id;
    insert into public.inventory_movements (
      company_id,product_id,movement_type,quantity_delta,balance_after,reference,source_type,source_id,unit_cost,created_by
    ) values (
      v_company_id,v_purchase_item.product_id,'purchase_receipt',v_item.quantity,v_after,
      'Purchase ' || (select purchase_number from public.purchases where id=p_purchase_id),
      'purchase_receipt',p_purchase_id,v_purchase_item.unit_cost,auth.uid()
    );
    insert into public.purchase_receipt_items (
      company_id,receipt_id,purchase_item_id,product_id,quantity_received,unit_cost
    ) values (
      v_company_id,v_receipt_id,v_purchase_item.id,v_purchase_item.product_id,v_item.quantity,v_purchase_item.unit_cost
    );
    v_any_received := true;
  end loop;

  if not v_any_received then raise exception 'No goods received'; end if;
  update public.purchases set
    status = case
      when (select bool_and(received_quantity >= ordered_quantity) from public.purchase_items where purchase_id=p_purchase_id)
        then 'received' else 'partially_received' end,
    updated_at=now()
  where id=p_purchase_id;
end;
$$;

revoke all on function public.create_customer(text,text,text,text,text,text) from public, anon;
revoke all on function public.update_customer(uuid,text,text,text,text,text,text) from public, anon;
revoke all on function public.create_supplier(text,text,text,text,text,text) from public, anon;
revoke all on function public.update_supplier(uuid,text,text,text,text,text,text) from public, anon;
revoke all on function public.create_purchase(uuid,jsonb,text) from public, anon;
revoke all on function public.confirm_purchase(uuid) from public, anon;
revoke all on function public.receive_purchase(uuid,jsonb,uuid,text) from public, anon;

grant execute on function public.create_customer(text,text,text,text,text,text) to authenticated;
grant execute on function public.update_customer(uuid,text,text,text,text,text,text) to authenticated;
grant execute on function public.create_supplier(text,text,text,text,text,text) to authenticated;
grant execute on function public.update_supplier(uuid,text,text,text,text,text,text) to authenticated;
grant execute on function public.create_purchase(uuid,jsonb,text) to authenticated;
grant execute on function public.confirm_purchase(uuid) to authenticated;
grant execute on function public.receive_purchase(uuid,jsonb,uuid,text) to authenticated;
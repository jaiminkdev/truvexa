-- Allow safe draft maintenance and auditable cancellation of open purchase orders.

alter table public.purchases
  add column cancelled_at timestamptz,
  add column cancelled_by uuid references auth.users(id),
  add column cancellation_reason text check (
    cancellation_reason is null or char_length(trim(cancellation_reason)) <= 500
  );

create or replace function public.update_draft_purchase(
  p_purchase_id uuid,
  p_supplier_id uuid,
  p_items jsonb,
  p_notes text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_status text;
  v_existing_supplier_id uuid;
  v_item record;
  v_subtotal numeric(14,2) := 0;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'purchases.create') then
    raise exception 'purchases.create permission required';
  end if;
  if p_items is null or jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'Purchase items must be an array';
  end if;
  if jsonb_array_length(p_items) = 0 then raise exception 'Add at least one purchase item'; end if;
  select status,supplier_id into v_status,v_existing_supplier_id
  from public.purchases
  where id=p_purchase_id and company_id=v_company_id
  for update;
  if not found or v_status <> 'draft' then raise exception 'Only draft purchases can be edited'; end if;
  if not exists (
    select 1 from public.suppliers
    where id=p_supplier_id and company_id=v_company_id
      and (status='active' or id=v_existing_supplier_id)
  ) then raise exception 'Supplier not found'; end if;
  if exists (
    select 1 from public.purchase_receipts
    where company_id=v_company_id and purchase_id=p_purchase_id
  ) then raise exception 'A purchase with receipts cannot be edited'; end if;

  for v_item in
    select * from jsonb_to_recordset(p_items) as x(product_id uuid, quantity numeric, unit_cost numeric)
  loop
    if v_item.product_id is null or v_item.quantity is null or v_item.quantity <= 0
      or v_item.quantity <> round(v_item.quantity,3) then
      raise exception 'Purchase quantity must be positive with at most three decimal places';
    end if;
    if v_item.unit_cost is null or v_item.unit_cost < 0 or v_item.unit_cost <> round(v_item.unit_cost,2) then
      raise exception 'Purchase unit cost must be valid';
    end if;
    if not exists (
      select 1 from public.products
      where id=v_item.product_id and company_id=v_company_id
    ) then raise exception 'Product not found'; end if;
    v_subtotal := v_subtotal + round(v_item.quantity * v_item.unit_cost,2);
  end loop;

  delete from public.purchase_items
  where company_id=v_company_id and purchase_id=p_purchase_id;

  for v_item in
    select * from jsonb_to_recordset(p_items) as x(product_id uuid, quantity numeric, unit_cost numeric)
  loop
    insert into public.purchase_items (
      company_id,purchase_id,product_id,ordered_quantity,unit_cost,line_total
    ) values (
      v_company_id,p_purchase_id,v_item.product_id,v_item.quantity,
      v_item.unit_cost,round(v_item.quantity * v_item.unit_cost,2)
    );
  end loop;

  update public.purchases
  set supplier_id=p_supplier_id,
      notes=nullif(trim(coalesce(p_notes,'')),''),
      subtotal=v_subtotal,
      updated_at=now()
  where id=p_purchase_id and company_id=v_company_id and status='draft';
end;
$$;

create or replace function public.delete_draft_purchase(p_purchase_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_status text;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'purchases.create') then
    raise exception 'purchases.create permission required';
  end if;

  select status into v_status
  from public.purchases
  where id=p_purchase_id and company_id=v_company_id
  for update;
  if not found or v_status <> 'draft' then raise exception 'Only draft purchases can be deleted'; end if;
  if exists (
    select 1 from public.purchase_receipts
    where company_id=v_company_id and purchase_id=p_purchase_id
  ) then raise exception 'A purchase with receipts cannot be deleted'; end if;

  delete from public.purchases
  where id=p_purchase_id and company_id=v_company_id and status='draft';
  if not found then raise exception 'Only draft purchases can be deleted'; end if;
end;
$$;

create or replace function public.cancel_purchase(
  p_purchase_id uuid,
  p_reason text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_status text;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'purchases.approve') then
    raise exception 'purchases.approve permission required';
  end if;
  if char_length(trim(coalesce(p_reason,''))) > 500 then
    raise exception 'Cancellation reason cannot exceed 500 characters';
  end if;

  select status into v_status
  from public.purchases
  where id=p_purchase_id and company_id=v_company_id
  for update;
  if not found or v_status not in ('ordered','partially_received') then
    raise exception 'Only ordered or partially received purchases can be cancelled';
  end if;

  update public.purchases
  set status='cancelled',
      cancelled_at=now(),
      cancelled_by=auth.uid(),
      cancellation_reason=nullif(trim(coalesce(p_reason,'')),''),
      updated_at=now()
  where id=p_purchase_id and company_id=v_company_id
    and status in ('ordered','partially_received');
  if not found then raise exception 'Purchase cannot be cancelled'; end if;
end;
$$;

create or replace function public.receive_purchase(
  p_purchase_id uuid,
  p_items jsonb,
  p_request_id uuid,
  p_reference text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_purchase_status text;
  v_receipt_id uuid;
  v_item record;
  v_purchase_item public.purchase_items%rowtype;
  v_remaining numeric;
  v_previous numeric;
  v_after numeric;
  v_any_received boolean := false;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'purchases.approve') then
    raise exception 'purchases.approve permission required';
  end if;
  if p_request_id is null then raise exception 'Purchase receipt request ID is required'; end if;
  if p_items is null or jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'Received items must be an array';
  end if;
  if jsonb_array_length(p_items) = 0 then raise exception 'Add at least one received quantity'; end if;

  select status into v_purchase_status
  from public.purchases
  where id=p_purchase_id and company_id=v_company_id
  for update;
  if not found then raise exception 'Purchase not found'; end if;

  select id into v_receipt_id
  from public.purchase_receipts
  where company_id=v_company_id and purchase_id=p_purchase_id and request_id=p_request_id;
  if found then return; end if;
  if v_purchase_status not in ('ordered','partially_received') then
    raise exception 'Purchase cannot receive goods';
  end if;

  insert into public.purchase_receipts (company_id,purchase_id,request_id,reference,received_by)
  values (v_company_id,p_purchase_id,p_request_id,nullif(trim(coalesce(p_reference,'')),''),auth.uid())
  returning id into v_receipt_id;

  for v_item in
    select * from jsonb_to_recordset(p_items) as x(purchase_item_id uuid, quantity numeric)
  loop
    if v_item.purchase_item_id is null or v_item.quantity is null
      or v_item.quantity <= 0 or v_item.quantity <> round(v_item.quantity,3) then
      raise exception 'Received quantity must be positive with at most three decimal places';
    end if;
    select * into v_purchase_item from public.purchase_items
    where id=v_item.purchase_item_id and purchase_id=p_purchase_id and company_id=v_company_id
    for update;
    if not found then raise exception 'Purchase item not found'; end if;

    v_remaining := v_purchase_item.ordered_quantity - v_purchase_item.received_quantity;
    if v_item.quantity > v_remaining then raise exception 'Received quantity exceeds remaining quantity'; end if;

    update public.purchase_items
    set received_quantity=received_quantity+v_item.quantity
    where id=v_purchase_item.id;

    select quantity into v_previous
    from public.inventory_balances
    where company_id=v_company_id and product_id=v_purchase_item.product_id
    for update;
    if v_previous is null then
      insert into public.inventory_balances (company_id,product_id,quantity)
      values (v_company_id,v_purchase_item.product_id,0)
      returning quantity into v_previous;
    end if;
    v_after := v_previous + v_item.quantity;

    update public.inventory_balances
    set quantity=v_after,updated_at=now()
    where company_id=v_company_id and product_id=v_purchase_item.product_id;

    insert into public.inventory_movements (
      company_id,product_id,movement_type,quantity_delta,balance_after,
      reference,source_type,source_id,unit_cost,created_by
    ) values (
      v_company_id,v_purchase_item.product_id,'purchase_receipt',v_item.quantity,v_after,
      'Purchase ' || (select purchase_number from public.purchases where id=p_purchase_id),
      'purchase_receipt',p_purchase_id,v_purchase_item.unit_cost,auth.uid()
    );

    insert into public.purchase_receipt_items (
      company_id,receipt_id,purchase_item_id,product_id,quantity_received,unit_cost
    ) values (
      v_company_id,v_receipt_id,v_purchase_item.id,v_purchase_item.product_id,
      v_item.quantity,v_purchase_item.unit_cost
    );
    v_any_received := true;
  end loop;

  if not v_any_received then raise exception 'No goods received'; end if;

  update public.purchases
  set status=case
        when (select bool_and(received_quantity >= ordered_quantity)
          from public.purchase_items where purchase_id=p_purchase_id)
        then 'received' else 'partially_received' end,
      updated_at=now()
  where id=p_purchase_id and company_id=v_company_id;
end;
$$;

revoke all on function public.update_draft_purchase(uuid,uuid,jsonb,text) from public, anon;
revoke all on function public.delete_draft_purchase(uuid) from public, anon;
revoke all on function public.cancel_purchase(uuid,text) from public, anon;
revoke all on function public.receive_purchase(uuid,jsonb,uuid,text) from public, anon;

grant execute on function public.update_draft_purchase(uuid,uuid,jsonb,text) to authenticated;
grant execute on function public.delete_draft_purchase(uuid) to authenticated;
grant execute on function public.cancel_purchase(uuid,text) to authenticated;
grant execute on function public.receive_purchase(uuid,jsonb,uuid,text) to authenticated;

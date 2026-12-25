-- Prevent repeated submissions from applying the same manual stock adjustment twice.

alter table public.inventory_movements
  add column request_id uuid;

create unique index inventory_movements_manual_request_id_idx
  on public.inventory_movements(company_id, request_id)
  where movement_type = 'manual_adjustment' and request_id is not null;

drop function if exists public.adjust_inventory(uuid,numeric,text);

create or replace function public.adjust_inventory(
  p_product_id uuid,
  p_quantity_delta numeric,
  p_reference text,
  p_request_id uuid
)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid := public.get_active_company_id();
  v_cost_price numeric;
  v_previous numeric;
  v_after numeric;
  v_existing_product_id uuid;
  v_existing_balance numeric;
begin
  if v_company_id is null then raise exception 'Active company membership required'; end if;
  if not public.has_company_permission(v_company_id, 'inventory.adjust') then
    raise exception 'inventory.adjust permission required';
  end if;
  if p_request_id is null then raise exception 'Adjustment request ID is required'; end if;
  if coalesce(p_quantity_delta, 0) = 0 then
    raise exception 'Adjustment quantity cannot be zero';
  end if;
  if p_quantity_delta <> round(p_quantity_delta, 3) then
    raise exception 'Adjustment quantity supports at most three decimal places';
  end if;

  select cost_price
  into v_cost_price
  from public.products
  where id = p_product_id
    and company_id = v_company_id
    and status = 'active'
  for update;

  if not found then raise exception 'Product not found'; end if;

  select product_id, balance_after
  into v_existing_product_id, v_existing_balance
  from public.inventory_movements
  where company_id = v_company_id
    and request_id = p_request_id
    and movement_type = 'manual_adjustment';

  if found then
    if v_existing_product_id <> p_product_id then
      raise exception 'Adjustment request ID was already used for another product';
    end if;
    return v_existing_balance;
  end if;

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
    balance_after, reference, source_type, unit_cost, request_id, created_by
  ) values (
    v_company_id, p_product_id, 'manual_adjustment', p_quantity_delta,
    v_after, nullif(trim(coalesce(p_reference, '')), ''),
    'manual_adjustment', v_cost_price, p_request_id, auth.uid()
  );

  return v_after;
end;
$$;

revoke all on function public.adjust_inventory(uuid,numeric,text,uuid) from public, anon;
grant execute on function public.adjust_inventory(uuid,numeric,text,uuid) to authenticated;
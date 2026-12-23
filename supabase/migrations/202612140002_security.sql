-- Truvexa Stage 1: permissions, RLS and security helpers

insert into public.permissions (key, description) values
('dashboard.view', 'View the business dashboard'),
('products.view', 'View products'),
('products.create', 'Create products'),
('products.edit', 'Edit products'),
('products.delete', 'Archive products'),
('inventory.view', 'View inventory'),
('inventory.adjust', 'Adjust stock'),
('inventory.view_movements', 'View stock movement history'),
('customers.view', 'View customers'),
('customers.create', 'Create customers'),
('customers.edit', 'Edit customers'),
('suppliers.view', 'View suppliers'),
('suppliers.create', 'Create suppliers'),
('suppliers.edit', 'Edit suppliers'),
('purchases.view', 'View purchases'),
('purchases.create', 'Create purchases'),
('purchases.approve', 'Approve purchases'),
('sales.view', 'View sales'),
('sales.create', 'Create sales orders'),
('sales.edit', 'Edit sales orders'),
('sales.cancel', 'Cancel sales orders'),
('payments.view', 'View payments'),
('payments.create', 'Record payments'),
('payments.refund', 'Process refunds'),
('invoices.view', 'View invoices'),
('invoices.create', 'Create invoices'),
('dispatch.view', 'View dispatches'),
('dispatch.manage', 'Manage dispatches'),
('reports.view', 'View operational reports'),
('reports.financial', 'View financial reports'),
('employees.view', 'View employees'),
('employees.manage', 'Manage employees'),
('settings.view', 'View company settings'),
('settings.manage', 'Manage company settings'),
('permissions.manage', 'Manage role permissions')
on conflict (key) do nothing;

-- SECURITY DEFINER avoids recursive RLS evaluation when checking membership.
create or replace function public.is_active_company_member(p_company_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.company_members cm
    join public.companies c on c.id = cm.company_id
    where cm.company_id = p_company_id
      and cm.user_id = auth.uid()
      and cm.status = 'active'
      and c.status = 'active'
  );
$$;

create or replace function public.has_company_permission(
  p_company_id uuid,
  p_permission_key text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.company_members cm
    join public.role_permissions rp
      on rp.company_id = cm.company_id and rp.role_id = cm.role_id
    join public.permissions p on p.id = rp.permission_id
    join public.companies c on c.id = cm.company_id
    where cm.company_id = p_company_id
      and cm.user_id = auth.uid()
      and cm.status = 'active'
      and c.status = 'active'
      and p.key = p_permission_key
  );
$$;

revoke all on function public.is_active_company_member(uuid) from public;
revoke all on function public.has_company_permission(uuid,text) from public;
grant execute on function public.is_active_company_member(uuid) to authenticated;
grant execute on function public.has_company_permission(uuid,text) to authenticated;

-- Seed the default permissions for each newly created company.
create or replace function public.seed_company_role_permissions(p_company_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner uuid;
  v_manager uuid;
  v_salesman uuid;
begin
  select id into v_owner from public.roles where company_id = p_company_id and key = 'owner';
  select id into v_manager from public.roles where company_id = p_company_id and key = 'manager';
  select id into v_salesman from public.roles where company_id = p_company_id and key = 'salesman';

  insert into public.role_permissions (company_id, role_id, permission_id)
  select p_company_id, v_owner, id from public.permissions
  on conflict do nothing;

  insert into public.role_permissions (company_id, role_id, permission_id)
  select p_company_id, v_manager, id
  from public.permissions
  where key not in ('permissions.manage', 'employees.manage')
  on conflict do nothing;

  insert into public.role_permissions (company_id, role_id, permission_id)
  select p_company_id, v_salesman, id
  from public.permissions
  where key in (
    'dashboard.view',
    'products.view',
    'inventory.view',
    'customers.view',
    'customers.create',
    'customers.edit',
    'sales.view',
    'sales.create',
    'invoices.view',
    'dispatch.view'
  )
  on conflict do nothing;
end;
$$;

revoke all on function public.seed_company_role_permissions(uuid) from public, anon, authenticated;

-- Replace workspace creation function so role permissions are seeded atomically.
create or replace function public.create_company_workspace(
  p_name text,
  p_legal_name text default null,
  p_email text default null,
  p_phone text default null,
  p_gstin text default null,
  p_address_line_1 text default null,
  p_address_line_2 text default null,
  p_city text default null,
  p_state text default null,
  p_pincode text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_company_id uuid;
  v_owner_role_id uuid;
  v_slug text;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  if length(trim(coalesce(p_name, ''))) < 2 then
    raise exception 'Company name must contain at least 2 characters';
  end if;

  if exists (
    select 1 from public.company_members
    where user_id = v_user_id and status = 'active'
  ) then
    raise exception 'This user already belongs to an active company';
  end if;

  v_slug := public.make_company_slug(p_name) || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);

  insert into public.companies (
    name, legal_name, slug, email, phone, gstin,
    address_line_1, address_line_2, city, state, pincode, created_by
  ) values (
    trim(p_name), nullif(trim(coalesce(p_legal_name, '')), ''),
    v_slug, nullif(trim(coalesce(p_email, '')), ''),
    nullif(trim(coalesce(p_phone, '')), ''),
    nullif(upper(trim(coalesce(p_gstin, ''))), ''),
    nullif(trim(coalesce(p_address_line_1, '')), ''),
    nullif(trim(coalesce(p_address_line_2, '')), ''),
    nullif(trim(coalesce(p_city, '')), ''),
    nullif(trim(coalesce(p_state, '')), ''),
    nullif(trim(coalesce(p_pincode, '')), ''),
    v_user_id
  )
  returning id into v_company_id;

  insert into public.roles (company_id, key, name) values
    (v_company_id, 'owner', 'Owner'),
    (v_company_id, 'manager', 'Manager'),
    (v_company_id, 'salesman', 'Salesman');

  select id into v_owner_role_id
  from public.roles where company_id = v_company_id and key = 'owner';

  insert into public.company_members (company_id, user_id, role_id, status, joined_at)
  values (v_company_id, v_user_id, v_owner_role_id, 'active', now());

  insert into public.company_settings (company_id)
  values (v_company_id);

  perform public.seed_company_role_permissions(v_company_id);

  return v_company_id;
end;
$$;

revoke all on function public.create_company_workspace(text,text,text,text,text,text,text,text,text,text) from public;
grant execute on function public.create_company_workspace(text,text,text,text,text,text,text,text,text,text) to authenticated;

-- Prevent a non-owner from removing or changing the Owner membership through direct table writes.
create or replace function public.protect_owner_membership()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_key text;
begin
  if tg_op = 'DELETE' then
    select key into v_owner_key from public.roles where id = old.role_id;
    if v_owner_key = 'owner' then
      raise exception 'Owner membership cannot be deleted directly';
    end if;
    return old;
  end if;

  select key into v_owner_key from public.roles where id = old.role_id;
  if v_owner_key = 'owner' and (
    new.status <> 'active' or new.role_id <> old.role_id or new.user_id <> old.user_id
  ) then
    raise exception 'Owner membership cannot be changed directly';
  end if;

  return new;
end;
$$;

create trigger protect_owner_membership_trigger
before update or delete on public.company_members
for each row execute function public.protect_owner_membership();

-- RLS policies
alter table public.profiles enable row level security;
alter table public.companies enable row level security;
alter table public.roles enable row level security;
alter table public.permissions enable row level security;
alter table public.role_permissions enable row level security;
alter table public.company_members enable row level security;
alter table public.company_settings enable row level security;
alter table public.invitations enable row level security;

create policy "Profiles are visible to self"
on public.profiles for select to authenticated
using (id = auth.uid());

create policy "Users update their own profile"
on public.profiles for update to authenticated
using (id = auth.uid())
with check (id = auth.uid());

create policy "Members can view their company"
on public.companies for select to authenticated
using (public.is_active_company_member(id));

create policy "Members can view company roles"
on public.roles for select to authenticated
using (public.is_active_company_member(company_id));

create policy "Authenticated users can view permission catalogue"
on public.permissions for select to authenticated
using (true);

create policy "Members can view company role permissions"
on public.role_permissions for select to authenticated
using (public.is_active_company_member(company_id));

create policy "Members can view company membership"
on public.company_members for select to authenticated
using (public.is_active_company_member(company_id));

create policy "Members can view company settings"
on public.company_settings for select to authenticated
using (public.is_active_company_member(company_id));

create policy "Owners and managers can view invitations"
on public.invitations for select to authenticated
using (
  public.has_company_permission(company_id, 'employees.manage')
);

-- No direct insert/update/delete policies are provided for company setup tables.
-- Mutations will be added as audited server/database operations in the employee-management milestone.

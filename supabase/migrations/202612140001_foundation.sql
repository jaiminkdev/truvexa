-- Truvexa Stage 1: foundation schema
create extension if not exists pgcrypto;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text,
  avatar_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) >= 2),
  legal_name text,
  slug text not null unique,
  email text,
  phone text,
  gstin text check (
    gstin is null or gstin ~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'
  ),
  address_line_1 text,
  address_line_2 text,
  city text,
  state text,
  pincode text,
  country_code char(2) not null default 'IN',
  status text not null default 'active' check (status in ('active','suspended','closed')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, created_by)
);

create table public.roles (
  id uuid primary key default gen_random_uuid(),
  company_id uuid references public.companies(id) on delete cascade,
  key text not null check (key in ('owner','manager','salesman','custom')),
  name text not null,
  is_system boolean not null default true,
  created_at timestamptz not null default now(),
  unique (company_id, key),
  unique (company_id, id)
);

create table public.permissions (
  id uuid primary key default gen_random_uuid(),
  key text not null unique,
  description text not null,
  created_at timestamptz not null default now()
);

create table public.role_permissions (
  company_id uuid not null references public.companies(id) on delete cascade,
  role_id uuid not null,
  permission_id uuid not null references public.permissions(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (role_id, permission_id),
  foreign key (company_id, role_id)
    references public.roles(company_id, id) on delete cascade
);

create table public.company_members (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role_id uuid not null,
  status text not null default 'active' check (status in ('invited','active','suspended','removed')),
  joined_at timestamptz,
  created_at timestamptz not null default now(),
  unique (company_id, user_id),
  unique (company_id, id),
  foreign key (company_id, role_id)
    references public.roles(company_id, id)
);

-- Initial product rule: one active company membership per user.
-- The schema is intentionally membership-based so this can be relaxed later.
create unique index company_members_one_active_company_per_user
  on public.company_members(user_id)
  where status = 'active';

create table public.company_settings (
  company_id uuid primary key references public.companies(id) on delete cascade,
  currency_code char(3) not null default 'INR',
  timezone text not null default 'Asia/Kolkata',
  financial_year_start_month smallint not null default 4 check (financial_year_start_month between 1 and 12),
  tax_system text not null default 'IN_GST' check (tax_system in ('IN_GST','GENERIC','NONE')),
  invoice_prefix text not null default 'TRU',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.invitations (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  email text not null,
  role_id uuid not null,
  token_hash text not null unique,
  invited_by uuid not null references auth.users(id),
  status text not null default 'pending' check (status in ('pending','accepted','expired','revoked')),
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  foreign key (company_id, role_id)
    references public.roles(company_id, id)
);

create index company_members_user_status_idx on public.company_members(user_id, status);
create index company_members_company_status_idx on public.company_members(company_id, status);
create index invitations_company_email_idx on public.invitations(company_id, lower(email));

-- Keep the profile table in sync with Supabase Auth.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, nullif(new.raw_user_meta_data ->> 'full_name', ''))
  on conflict (id) do update
    set full_name = coalesce(public.profiles.full_name, excluded.full_name),
        updated_at = now();
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_truvexa on auth.users;
create trigger on_auth_user_created_truvexa
after insert on auth.users
for each row execute function public.handle_new_auth_user();

-- Company slug generation. Uniqueness is guaranteed by the companies.slug constraint.
create or replace function public.make_company_slug(p_name text)
returns text
language sql
immutable
set search_path = ''
as $$
  select trim(both '-' from regexp_replace(lower(coalesce(p_name, 'company')), '[^a-z0-9]+', '-', 'g'));
$$;

-- Create company, initial roles, settings and Owner membership atomically.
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
  from public.roles
  where company_id = v_company_id and key = 'owner';

  insert into public.company_members (company_id, user_id, role_id, status, joined_at)
  values (v_company_id, v_user_id, v_owner_role_id, 'active', now());

  insert into public.company_settings (company_id)
  values (v_company_id);

  -- Permission definitions are seeded in migration 2.
  return v_company_id;
end;
$$;

revoke all on function public.create_company_workspace(text,text,text,text,text,text,text,text,text,text) from public;
grant execute on function public.create_company_workspace(text,text,text,text,text,text,text,text,text,text) to authenticated;

revoke all on function public.make_company_slug(text) from public, anon, authenticated;

-- No direct writes to tenant setup tables from browser clients.
grant select on public.profiles, public.companies, public.roles,
  public.permissions, public.role_permissions, public.company_members,
  public.company_settings, public.invitations to authenticated;

grant update (full_name, phone, avatar_path) on public.profiles to authenticated;

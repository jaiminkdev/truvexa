-- Invitation links are single-use and expire one hour after creation.
-- Expire old pending rows without touching accepted or revoked invitations.
update public.invitations
set status = 'expired'
where status = 'pending'
  and (expires_at <= now() or created_at + interval '1 hour' <= now());

update public.invitations
set expires_at = least(expires_at, created_at + interval '1 hour')
where status = 'pending';

-- Record the time before which a user's Auth sessions are revoked. A timestamp
-- cutoff also closes the race where a session is created while an admin is
-- forcing sign-out. A fresh sign-in after the cutoff remains valid.
create table public.auth_user_session_revocations (
  user_id uuid not null,
  company_id uuid not null,
  revoked_by uuid not null,
  revoked_at timestamptz not null default clock_timestamp(),
  primary key (user_id)
);

alter table public.auth_user_session_revocations enable row level security;
revoke all on public.auth_user_session_revocations from public, anon, authenticated;

create or replace function public.is_current_auth_session_valid()
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_session_id_text text := auth.jwt() ->> 'session_id';
  v_session_id uuid;
begin
  if v_user_id is null
    or v_session_id_text is null
    or v_session_id_text !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;

  v_session_id := v_session_id_text::uuid;

  return exists (
    select 1
    from auth.sessions s
    where s.id = v_session_id
      and s.user_id = v_user_id
      and s.created_at > coalesce((
        select r.revoked_at
        from public.auth_user_session_revocations r
        where r.user_id = v_user_id
      ), '-infinity'::timestamptz)
  );
exception
  when invalid_text_representation then
    return false;
end;
$$;

revoke all on function public.is_current_auth_session_valid() from public, anon;
grant execute on function public.is_current_auth_session_valid() to authenticated;

-- Existing RLS policies call these helpers. Replacing their bodies preserves
-- the tenant and permission rules while rejecting terminated Auth sessions.
create or replace function public.is_active_company_member(p_company_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_current_auth_session_valid() and exists (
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
  select public.is_current_auth_session_valid() and exists (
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

revoke all on function public.is_active_company_member(uuid) from public, anon;
revoke all on function public.has_company_permission(uuid,text) from public, anon;
grant execute on function public.is_active_company_member(uuid) to authenticated;
grant execute on function public.has_company_permission(uuid,text) to authenticated;

drop policy if exists "Profiles are visible to self" on public.profiles;
create policy "Profiles are visible to self"
on public.profiles for select to authenticated
using (id = auth.uid() and public.is_current_auth_session_valid());

drop policy if exists "Users update their own profile" on public.profiles;
create policy "Users update their own profile"
on public.profiles for update to authenticated
using (id = auth.uid() and public.is_current_auth_session_valid())
with check (id = auth.uid() and public.is_current_auth_session_valid());

drop policy if exists "Authenticated users can view permission catalogue" on public.permissions;
create policy "Authenticated users can view permission catalogue"
on public.permissions for select to authenticated
using (public.is_current_auth_session_valid());

-- One bounded RPC supplies only the employee details needed by the Master
-- Admin's session controls. It never exposes Auth data across companies.
create or replace function public.list_company_members_for_admin()
returns table (
  member_id uuid,
  user_id uuid,
  full_name text,
  email text,
  role_key text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_company_id uuid;
  v_actor_role_key text;
begin
  if v_user_id is null or not public.is_current_auth_session_valid() then
    raise exception 'Authentication required';
  end if;

  select cm.company_id, r.key into v_company_id, v_actor_role_key
  from public.company_members cm
  join public.roles r on r.company_id = cm.company_id and r.id = cm.role_id
  where cm.user_id = v_user_id and cm.status = 'active';

  if v_company_id is null or v_actor_role_key <> 'owner'
    or not public.has_company_permission(v_company_id, 'employees.manage') then
    raise exception 'Master Admin employee-management permission required';
  end if;

  return query
  select cm.id, cm.user_id, pr.full_name, u.email::text, r.key
  from public.company_members cm
  join public.roles r on r.company_id = cm.company_id and r.id = cm.role_id
  join auth.users u on u.id = cm.user_id
  left join public.profiles pr on pr.id = cm.user_id
  where cm.company_id = v_company_id
    and cm.status = 'active'
  order by r.key, coalesce(pr.full_name, u.email::text);
end;
$$;

create or replace function public.force_sign_out_company_member(p_member_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_id uuid := auth.uid();
  v_company_id uuid;
  v_actor_role_key text;
  v_target_user_id uuid;
  v_revoked_count integer;
begin
  if v_actor_id is null or not public.is_current_auth_session_valid() then
    raise exception 'Authentication required';
  end if;

  select cm.company_id, r.key into v_company_id, v_actor_role_key
  from public.company_members cm
  join public.roles r on r.company_id = cm.company_id and r.id = cm.role_id
  where cm.user_id = v_actor_id and cm.status = 'active';

  if v_company_id is null or v_actor_role_key <> 'owner'
    or not public.has_company_permission(v_company_id, 'employees.manage') then
    raise exception 'Master Admin employee-management permission required';
  end if;

  select cm.user_id into v_target_user_id
  from public.company_members cm
  where cm.id = p_member_id
    and cm.company_id = v_company_id
    and cm.status = 'active';

  if v_target_user_id is null then
    raise exception 'Active company member not found';
  end if;

  select count(*)::integer into v_revoked_count
  from auth.sessions s
  where s.user_id = v_target_user_id
    and s.created_at > coalesce((
      select r.revoked_at
      from public.auth_user_session_revocations r
      where r.user_id = v_target_user_id
    ), '-infinity'::timestamptz);

  insert into public.auth_user_session_revocations (
    user_id, company_id, revoked_by, revoked_at
  ) values (
    v_target_user_id, v_company_id, v_actor_id, clock_timestamp()
  )
  on conflict (user_id) do update set
    company_id = excluded.company_id,
    revoked_by = excluded.revoked_by,
    revoked_at = excluded.revoked_at;

  return v_revoked_count;
end;
$$;

revoke all on function public.list_company_members_for_admin() from public, anon;
revoke all on function public.force_sign_out_company_member(uuid) from public, anon;
grant execute on function public.list_company_members_for_admin() to authenticated;
grant execute on function public.force_sign_out_company_member(uuid) to authenticated;

-- Install the one-hour creation policy on the final existing-account-aware
-- invitation RPC, retaining its permission checks and duplicate-invite rules.
create or replace function public.create_company_invitation(
  p_email text,
  p_role_key text
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_company_id uuid;
  v_role_id uuid;
  v_email text := lower(trim(coalesce(p_email, '')));
  v_token text := replace(pg_catalog.gen_random_uuid()::text, '-', '')
    || replace(pg_catalog.gen_random_uuid()::text, '-', '');
begin
  if v_user_id is null or not public.is_current_auth_session_valid() then
    raise exception 'Authentication required';
  end if;

  if v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
    or length(v_email) > 254 then
    raise exception 'Enter a valid email address';
  end if;
  if p_role_key not in ('manager', 'salesman') then
    raise exception 'Invitations can only be issued for Manager or Salesman roles';
  end if;

  select cm.company_id into v_company_id
  from public.company_members cm
  where cm.user_id = v_user_id and cm.status = 'active';

  if v_company_id is null
    or not public.has_company_permission(v_company_id, 'employees.manage') then
    raise exception 'Employee management permission required';
  end if;

  select r.id into v_role_id
  from public.roles r
  where r.company_id = v_company_id and r.key = p_role_key;

  if v_role_id is null then
    raise exception 'The requested company role is unavailable';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_company_id::text || ':' || v_email, 0)
  );

  update public.invitations
  set status = 'revoked'
  where company_id = v_company_id
    and lower(email) = v_email
    and status = 'pending';

  insert into public.invitations (
    company_id, email, role_id, token_hash, invited_by, expires_at
  ) values (
    v_company_id,
    v_email,
    v_role_id,
    public.invitation_token_hash(v_token),
    v_user_id,
    now() + interval '1 hour'
  );

  return v_token;
end;
$$;

revoke all on function public.create_company_invitation(text, text) from public, anon;
grant execute on function public.create_company_invitation(text, text) to authenticated;

-- Guard acceptance directly, even if a caller bypasses the Next.js proxy.
create or replace function public.accept_company_invitation(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text;
  v_role_id uuid;
  v_role_key text;
  v_invitation public.invitations%rowtype;
begin
  if v_user_id is null or not public.is_current_auth_session_valid() then
    raise exception 'Authentication required';
  end if;
  if p_token is null or p_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'This invitation link is invalid';
  end if;

  select lower(u.email) into v_email
  from auth.users u
  where u.id = v_user_id and u.email_confirmed_at is not null;

  if v_email is null then
    raise exception 'Confirm your email address before accepting an invitation';
  end if;
  if exists (
    select 1 from public.company_members cm
    where cm.user_id = v_user_id and cm.status = 'active'
  ) then
    raise exception 'This account already belongs to an active company';
  end if;

  select i.* into v_invitation
  from public.invitations i
  where i.token_hash = public.invitation_token_hash(lower(p_token))
    and i.status = 'pending'
  for update;

  if not found then
    raise exception 'This invitation link is invalid or has already been used';
  end if;
  if v_invitation.expires_at <= now() then
    raise exception 'This invitation link has expired';
  end if;
  if lower(v_invitation.email) <> v_email then
    raise exception 'Sign in with the email address this invitation was sent to';
  end if;

  select r.id, r.key into v_role_id, v_role_key
  from public.roles r
  where r.company_id = v_invitation.company_id
    and r.id = v_invitation.role_id;

  if v_role_key not in ('manager', 'salesman') then
    raise exception 'This invitation does not contain a supported employee role';
  end if;

  insert into public.company_members as existing_members (
    company_id, user_id, role_id, status, joined_at
  ) values (
    v_invitation.company_id, v_user_id, v_role_id, 'active', now()
  )
  on conflict (company_id, user_id) do update
    set role_id = excluded.role_id,
        status = 'active',
        joined_at = now()
    where existing_members.status <> 'active';

  if not found then
    raise exception 'This account already belongs to an active company';
  end if;

  update public.invitations
  set status = 'accepted'
  where id = v_invitation.id;

  return v_invitation.company_id;
end;
$$;

revoke all on function public.accept_company_invitation(text) from public, anon;
grant execute on function public.accept_company_invitation(text) to authenticated;

-- Company creation is also an authenticated SECURITY DEFINER entry point.
-- Require a live Auth session here so a revoked JWT cannot create a workspace.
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
  if v_user_id is null or not public.is_current_auth_session_valid() then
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

  perform public.seed_company_role_permissions(v_company_id);

  return v_company_id;
end;
$$;

revoke all on function public.create_company_workspace(text,text,text,text,text,text,text,text,text,text) from public, anon;
grant execute on function public.create_company_workspace(text,text,text,text,text,text,text,text,text,text) to authenticated;

notify pgrst, 'reload schema';

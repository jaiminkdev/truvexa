-- Repair invitation RPCs for Supabase projects where pgcrypto is installed
-- under either the standard `extensions` schema or `public` schema.
-- No table, policy, or authentication-user changes are made.

create or replace function public.invitation_token_hash(p_token text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_hash text;
begin
  if pg_catalog.to_regprocedure('extensions.digest(text,text)') is not null then
    execute 'select pg_catalog.encode(extensions.digest($1, $2), $3)'
      into v_hash using p_token, 'sha256', 'hex';
  elsif pg_catalog.to_regprocedure('public.digest(text,text)') is not null then
    execute 'select pg_catalog.encode(public.digest($1, $2), $3)'
      into v_hash using p_token, 'sha256', 'hex';
  else
    raise exception 'Invitation token hashing is unavailable: enable pgcrypto in extensions or public';
  end if;

  return v_hash;
end;
$$;

revoke all on function public.invitation_token_hash(text) from public, anon, authenticated;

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
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  if v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then
    raise exception 'Enter a valid email address';
  end if;
  if length(v_email) > 254 then
    raise exception 'Email address is too long';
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

  -- Serialize same-company invitations to the same email without adding a table constraint.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_company_id::text || ':' || v_email, 0)
  );

  if exists (
    select 1
    from public.company_members cm
    join auth.users u on u.id = cm.user_id
    where cm.status = 'active'
      and lower(u.email) = v_email
  ) then
    raise exception 'This email already belongs to an active company';
  end if;

  -- Reissuing an invite revokes the prior pending link before creating a new one.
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
    now() + interval '7 days'
  );

  return v_token;
end;
$$;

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
  if v_user_id is null then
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

revoke all on function public.create_company_invitation(text, text) from public, anon;
revoke all on function public.accept_company_invitation(text) from public, anon;
grant execute on function public.create_company_invitation(text, text) to authenticated;
grant execute on function public.accept_company_invitation(text) to authenticated;

notify pgrst, 'reload schema';

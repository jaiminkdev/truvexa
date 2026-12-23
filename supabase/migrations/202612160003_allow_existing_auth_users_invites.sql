-- Existing Auth users can be invited without creating another Auth account.
-- Membership eligibility remains enforced atomically when the invite is accepted.
-- This migration changes no tables, constraints, or RLS policies.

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

  -- Prevent concurrent reissues from leaving multiple pending links for an email.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_company_id::text || ':' || v_email, 0)
  );

  -- Auth account existence is intentionally not a blocker. The invitee signs in
  -- with that account; no duplicate Auth user is created by this operation.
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

revoke all on function public.create_company_invitation(text, text) from public, anon;
grant execute on function public.create_company_invitation(text, text) to authenticated;

notify pgrst, 'reload schema';

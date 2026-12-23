-- Keep one active Master Admin per company and reserve bounded seats for
-- Managers and Salesmen across active members and unexpired invitations.
-- Fail closed if existing company data does not already satisfy the invariant.
do $$
declare
  v_company_id uuid;
  v_role_key text;
  v_seat_limit integer;
begin
  select c.id into v_company_id
  from public.companies c
  left join public.roles r
    on r.company_id = c.id and r.key = 'owner'
  left join public.company_members cm
    on cm.company_id = c.id
    and cm.role_id = r.id
    and cm.status = 'active'
  group by c.id
  having count(cm.id) <> 1
  limit 1;

  if v_company_id is not null then
    raise exception 'Company % must have exactly one active Master Admin before role limits can be enabled', v_company_id;
  end if;

  with role_capacity as (
    select
      r.company_id,
      r.key as role_key,
      case r.key when 'manager' then 5 else 15 end as seat_limit,
      (select count(*)::integer
       from public.company_members cm
       where cm.company_id = r.company_id
         and cm.role_id = r.id
         and cm.status in ('active', 'suspended', 'invited'))
      +
      (select count(*)::integer
       from public.invitations i
       where i.company_id = r.company_id
         and i.role_id = r.id
         and i.status = 'pending'
         and i.expires_at > pg_catalog.clock_timestamp()) as seats_used
    from public.roles r
    where r.key in ('manager', 'salesman')
  )
  select rc.company_id, rc.role_key, rc.seat_limit
  into v_company_id, v_role_key, v_seat_limit
  from role_capacity rc
  where rc.seats_used > rc.seat_limit
  limit 1;

  if v_company_id is not null then
    raise exception 'Company % exceeds the % seat limit of %; review existing members and invitations before enabling limits',
      v_company_id, v_role_key, v_seat_limit;
  end if;
end;
$$;

create or replace function public.enforce_company_member_seat_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role_key text;
  v_limit integer;
  v_used integer;
begin
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(new.company_id::text || ':employee-seat-limit', 0)
  );

  select r.key into v_role_key
  from public.roles r
  where r.company_id = new.company_id and r.id = new.role_id;

  if new.status = 'active' and v_role_key = 'owner' then
    select count(*)::integer into v_used
    from public.company_members cm
    join public.roles r on r.company_id = cm.company_id and r.id = cm.role_id
    where cm.company_id = new.company_id
      and cm.status = 'active'
      and r.key = 'owner'
      and cm.id <> new.id;

    if v_used >= 1 then
      raise exception 'A company can have only one active Master Admin';
    end if;
    return new;
  end if;

  if new.status not in ('active', 'suspended', 'invited') then
    return new;
  end if;

  if v_role_key = 'manager' then
    v_limit := 5;
  elsif v_role_key = 'salesman' then
    v_limit := 15;
  else
    return new;
  end if;

  select
    (select count(*)::integer
     from public.company_members cm
     where cm.company_id = new.company_id
       and cm.role_id = new.role_id
       and cm.status in ('active', 'suspended', 'invited')
       and cm.id <> new.id)
    +
    (select count(*)::integer
     from public.invitations i
     where i.company_id = new.company_id
       and i.role_id = new.role_id
       and i.status = 'pending'
       and i.expires_at > pg_catalog.clock_timestamp())
  into v_used;

  if v_used >= v_limit then
    raise exception 'Company has reached the limit of % % seats', v_limit, v_role_key;
  end if;
  return new;
end;
$$;

create index company_members_company_role_status_idx
  on public.company_members(company_id, role_id, status);

create index invitations_company_role_status_expiry_idx
  on public.invitations(company_id, role_id, status, expires_at);

create trigger enforce_company_member_seat_limit_trigger
before insert or update of company_id, role_id, status on public.company_members
for each row execute function public.enforce_company_member_seat_limit();

create or replace function public.enforce_company_invitation_seat_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role_key text;
  v_limit integer;
  v_used integer;
begin
  if new.status <> 'pending' or new.expires_at <= pg_catalog.clock_timestamp() then
    return new;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(new.company_id::text || ':employee-seat-limit', 0)
  );

  select r.key into v_role_key
  from public.roles r
  where r.company_id = new.company_id and r.id = new.role_id;

  if v_role_key = 'manager' then
    v_limit := 5;
  elsif v_role_key = 'salesman' then
    v_limit := 15;
  elsif v_role_key = 'owner' then
    raise exception 'Master Admin invitations are not allowed';
  else
    return new;
  end if;

  select
    (select count(*)::integer
     from public.company_members cm
     where cm.company_id = new.company_id
       and cm.role_id = new.role_id
       and cm.status in ('active', 'suspended', 'invited'))
    +
    (select count(*)::integer
     from public.invitations i
     where i.company_id = new.company_id
       and i.role_id = new.role_id
       and i.status = 'pending'
       and i.expires_at > pg_catalog.clock_timestamp()
       and i.id <> new.id)
  into v_used;

  if v_used >= v_limit then
    raise exception 'Company has reached the limit of % % seats', v_limit, v_role_key;
  end if;
  return new;
end;
$$;

create trigger enforce_company_invitation_seat_limit_trigger
before insert or update of company_id, role_id, status, expires_at on public.invitations
for each row execute function public.enforce_company_invitation_seat_limit();

-- Lock the company seat pool before locking an invitation row. Mark the invite
-- accepted before membership insertion so the seat is counted only once;
-- failures roll the whole transaction back, including the status update.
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
  v_company_id uuid;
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

  select i.company_id into v_company_id
  from public.invitations i
  where i.token_hash = public.invitation_token_hash(pg_catalog.lower(p_token))
    and i.status = 'pending';

  if v_company_id is null then
    raise exception 'This invitation link is invalid or has already been used';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_company_id::text || ':employee-seat-limit', 0)
  );

  select i.* into v_invitation
  from public.invitations i
  where i.token_hash = public.invitation_token_hash(pg_catalog.lower(p_token))
    and i.status = 'pending'
  for update;

  if not found then
    raise exception 'This invitation link is invalid or has already been used';
  end if;
  if v_invitation.expires_at <= pg_catalog.now() then
    raise exception 'This invitation link has expired';
  end if;
  if pg_catalog.lower(v_invitation.email) <> v_email then
    raise exception 'Sign in with the email address this invitation was sent to';
  end if;

  select r.id, r.key into v_role_id, v_role_key
  from public.roles r
  where r.company_id = v_invitation.company_id
    and r.id = v_invitation.role_id;

  if v_role_key not in ('manager', 'salesman') then
    raise exception 'This invitation does not contain a supported employee role';
  end if;

  update public.invitations
  set status = 'accepted'
  where id = v_invitation.id;

  insert into public.company_members as existing_members (
    company_id, user_id, role_id, status, joined_at
  ) values (
    v_invitation.company_id, v_user_id, v_role_id, 'active', pg_catalog.now()
  )
  on conflict (company_id, user_id) do update
    set role_id = excluded.role_id,
        status = 'active',
        joined_at = pg_catalog.now()
    where existing_members.status <> 'active';

  if not found then
    raise exception 'This account already belongs to an active company';
  end if;

  return v_invitation.company_id;
end;
$$;

revoke all on function public.enforce_company_member_seat_limit() from public, anon, authenticated;
revoke all on function public.enforce_company_invitation_seat_limit() from public, anon, authenticated;
revoke all on function public.accept_company_invitation(text) from public, anon;
grant execute on function public.accept_company_invitation(text) to authenticated;

notify pgrst, 'reload schema';

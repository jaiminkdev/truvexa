-- Return session state only for non-Owner members. The Owner already has the
-- normal sidebar sign-out control and is not a target for employee force sign-out.
drop function if exists public.list_company_members_for_admin();

create function public.list_company_members_for_admin()
returns table (
  member_id uuid,
  user_id uuid,
  full_name text,
  email text,
  role_key text,
  has_active_sessions boolean,
  was_force_signed_out boolean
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
  select
    cm.id,
    cm.user_id,
    pr.full_name,
    u.email::text,
    r.key,
    exists (
      select 1
      from auth.sessions s
      where s.user_id = cm.user_id
        and s.created_at > coalesce((
          select rev.revoked_at
          from public.auth_user_session_revocations rev
          where rev.user_id = cm.user_id
        ), '-infinity'::timestamptz)
    ),
    exists (
      select 1
      from public.auth_user_session_revocations rev
      where rev.user_id = cm.user_id
    ) and not exists (
      select 1
      from auth.sessions s
      where s.user_id = cm.user_id
        and s.created_at > (
          select rev.revoked_at
          from public.auth_user_session_revocations rev
          where rev.user_id = cm.user_id
        )
    )
  from public.company_members cm
  join public.roles r on r.company_id = cm.company_id and r.id = cm.role_id
  join auth.users u on u.id = cm.user_id
  left join public.profiles pr on pr.id = cm.user_id
  where cm.company_id = v_company_id
    and cm.status = 'active'
    and r.key <> 'owner'
  order by r.key, coalesce(pr.full_name, u.email::text);
end;
$$;

revoke all on function public.list_company_members_for_admin() from public, anon;
grant execute on function public.list_company_members_for_admin() to authenticated;

-- Also enforce the Owner exclusion in the privileged RPC, independent of UI.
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
  v_target_role_key text;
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

  select cm.user_id, r.key into v_target_user_id, v_target_role_key
  from public.company_members cm
  join public.roles r on r.company_id = cm.company_id and r.id = cm.role_id
  where cm.id = p_member_id
    and cm.company_id = v_company_id
    and cm.status = 'active';

  if v_target_user_id is null or v_target_role_key = 'owner' then
    raise exception 'Active employee not found';
  end if;

  select count(*)::integer into v_revoked_count
  from auth.sessions s
  where s.user_id = v_target_user_id
    and s.created_at > coalesce((
      select rev.revoked_at
      from public.auth_user_session_revocations rev
      where rev.user_id = v_target_user_id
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

revoke all on function public.force_sign_out_company_member(uuid) from public, anon;
grant execute on function public.force_sign_out_company_member(uuid) to authenticated;

notify pgrst, 'reload schema';

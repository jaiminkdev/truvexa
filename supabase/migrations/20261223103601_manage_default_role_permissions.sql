-- Allow a Master Admin to configure only the built-in Manager and Salesman roles.
-- Owner permissions and the two administrative permissions remain immutable.
create or replace function public.update_default_role_permissions(
  p_role_key text,
  p_permission_keys text[]
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_company_id uuid;
  v_actor_role_key text;
  v_role_id uuid;
  v_permission_keys text[];
  v_unknown_keys text[];
begin
  if v_user_id is null or not public.is_current_auth_session_valid() then
    raise exception 'Authentication required';
  end if;

  if p_role_key not in ('manager', 'salesman') then
    raise exception 'Only the Manager and Salesman roles can be changed';
  end if;

  if p_permission_keys is null then
    raise exception 'Permission selection is required';
  end if;

  select cm.company_id, r.key
    into v_company_id, v_actor_role_key
  from public.company_members cm
  join public.roles r on r.company_id = cm.company_id and r.id = cm.role_id
  join public.companies c on c.id = cm.company_id
  where cm.user_id = v_user_id
    and cm.status = 'active'
    and c.status = 'active';

  if v_company_id is null or v_actor_role_key <> 'owner'
    or not public.has_company_permission(v_company_id, 'permissions.manage') then
    raise exception 'Master Admin permission-management access required';
  end if;

  select r.id into v_role_id
  from public.roles r
  where r.company_id = v_company_id and r.key = p_role_key and r.is_system;
  if v_role_id is null then
    raise exception 'Default role not found';
  end if;

  -- Lock the target role so concurrent updates serialize cleanly.
  perform 1 from public.roles r where r.id = v_role_id for update;

  select coalesce(array_agg(distinct trimmed_key), '{}'::text[])
    into v_permission_keys
  from unnest(p_permission_keys) as input(permission_key)
  cross join lateral (select btrim(input.permission_key) as trimmed_key) normalized
  where normalized.trimmed_key <> '';

  if v_permission_keys && array['employees.manage', 'permissions.manage']::text[] then
    raise exception 'Employee and permission administration cannot be assigned to staff roles';
  end if;

  select array_agg(requested.permission_key)
    into v_unknown_keys
  from unnest(v_permission_keys) requested(permission_key)
  left join public.permissions p on p.key = requested.permission_key
  where p.id is null;

  if coalesce(cardinality(v_unknown_keys), 0) > 0 then
    raise exception 'Unknown permissions: %', array_to_string(v_unknown_keys, ', ');
  end if;

  delete from public.role_permissions rp
  where rp.company_id = v_company_id and rp.role_id = v_role_id;

  insert into public.role_permissions (company_id, role_id, permission_id)
  select v_company_id, v_role_id, p.id
  from public.permissions p
  where p.key = any(v_permission_keys);
end;
$$;

revoke all on function public.update_default_role_permissions(text, text[]) from public, anon;
grant execute on function public.update_default_role_permissions(text, text[]) to authenticated;

notify pgrst, 'reload schema';

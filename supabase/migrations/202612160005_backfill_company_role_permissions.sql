-- Companies created before the permission-seeding version of
-- create_company_workspace need the same default role grants as new companies.
-- This is idempotent and only adds missing grants for system roles.
do $$
declare
  v_company_id uuid;
begin
  for v_company_id in select id from public.companies loop
    perform public.seed_company_role_permissions(v_company_id);
  end loop;
end;
$$;

-- Fail the migration if any existing owner still lacks employee-management
-- permission, since that permission is required by both the UI and invite RPC.
do $$
begin
  if exists (
    select 1
    from public.roles r
    join public.companies c on c.id = r.company_id
    join public.permissions p on p.key = 'employees.manage'
    left join public.role_permissions rp
      on rp.company_id = r.company_id
      and rp.role_id = r.id
      and rp.permission_id = p.id
    where r.key = 'owner'
      and rp.permission_id is null
  ) then
    raise exception 'Permission backfill incomplete: an existing Owner role lacks employees.manage';
  end if;
end;
$$;

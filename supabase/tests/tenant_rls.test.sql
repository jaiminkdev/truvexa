begin;

create extension if not exists pgtap with schema extensions;

select plan(35);

-- Prove tenant boundaries for profiles, company setup, memberships, settings,
-- and invitations, plus the session-revocation check used by the policies.
-- All fixtures are transaction-scoped and use isolated IDs; no production
-- records or policies are changed by this test.
insert into auth.users (id, email) values
  ('f17a0000-0000-4000-8000-000000000001', 'rls-owner-a@truvexa.test'),
  ('f17a0000-0000-4000-8000-000000000002', 'rls-owner-b@truvexa.test'),
  ('f17a0000-0000-4000-8000-000000000003', 'rls-manager-a@truvexa.test'),
  ('f17a0000-0000-4000-8000-000000000004', 'rls-salesman-a@truvexa.test');

insert into public.companies (id, name, slug, created_by) values
  ('f17a0000-0000-4000-8000-000000000011', 'RLS Company A', 'rls-company-a-test', 'f17a0000-0000-4000-8000-000000000001'),
  ('f17a0000-0000-4000-8000-000000000012', 'RLS Company B', 'rls-company-b-test', 'f17a0000-0000-4000-8000-000000000002');

insert into public.roles (id, company_id, key, name) values
  ('f17a0000-0000-4000-8000-000000000021', 'f17a0000-0000-4000-8000-000000000011', 'owner', 'Owner'),
  ('f17a0000-0000-4000-8000-000000000022', 'f17a0000-0000-4000-8000-000000000011', 'manager', 'Manager'),
  ('f17a0000-0000-4000-8000-000000000023', 'f17a0000-0000-4000-8000-000000000011', 'salesman', 'Salesman'),
  ('f17a0000-0000-4000-8000-000000000024', 'f17a0000-0000-4000-8000-000000000012', 'owner', 'Owner'),
  ('f17a0000-0000-4000-8000-000000000025', 'f17a0000-0000-4000-8000-000000000012', 'manager', 'Manager'),
  ('f17a0000-0000-4000-8000-000000000026', 'f17a0000-0000-4000-8000-000000000012', 'salesman', 'Salesman');

insert into public.company_members (company_id, user_id, role_id, status, joined_at) values
  ('f17a0000-0000-4000-8000-000000000011', 'f17a0000-0000-4000-8000-000000000001', 'f17a0000-0000-4000-8000-000000000021', 'active', now()),
  ('f17a0000-0000-4000-8000-000000000012', 'f17a0000-0000-4000-8000-000000000002', 'f17a0000-0000-4000-8000-000000000024', 'active', now()),
  ('f17a0000-0000-4000-8000-000000000011', 'f17a0000-0000-4000-8000-000000000003', 'f17a0000-0000-4000-8000-000000000022', 'active', now()),
  ('f17a0000-0000-4000-8000-000000000011', 'f17a0000-0000-4000-8000-000000000004', 'f17a0000-0000-4000-8000-000000000023', 'active', now());

select public.seed_company_role_permissions('f17a0000-0000-4000-8000-000000000011');
select public.seed_company_role_permissions('f17a0000-0000-4000-8000-000000000012');

insert into public.company_settings (company_id) values
  ('f17a0000-0000-4000-8000-000000000011'),
  ('f17a0000-0000-4000-8000-000000000012');

insert into public.invitations (id, company_id, email, role_id, token_hash, invited_by, expires_at) values
  ('f17a0000-0000-4000-8000-000000000031', 'f17a0000-0000-4000-8000-000000000011', 'staff-a@truvexa.test', 'f17a0000-0000-4000-8000-000000000022', repeat('a', 64), 'f17a0000-0000-4000-8000-000000000001', now() + interval '1 hour'),
  ('f17a0000-0000-4000-8000-000000000032', 'f17a0000-0000-4000-8000-000000000012', 'staff-b@truvexa.test', 'f17a0000-0000-4000-8000-000000000025', repeat('b', 64), 'f17a0000-0000-4000-8000-000000000002', now() + interval '1 hour');

-- The current-session policy requires a real Auth session row and session_id
-- claim. Company A's old session predates its revocation cutoff; its new one
-- was created afterwards. Company B has an ordinary active session.
insert into auth.sessions (id, user_id, created_at, updated_at) values
  ('f17a0000-0000-4000-8000-000000000041', 'f17a0000-0000-4000-8000-000000000001', now() - interval '5 minutes', now() - interval '5 minutes'),
  ('f17a0000-0000-4000-8000-000000000042', 'f17a0000-0000-4000-8000-000000000001', now(), now()),
  ('f17a0000-0000-4000-8000-000000000043', 'f17a0000-0000-4000-8000-000000000002', now(), now()),
  ('f17a0000-0000-4000-8000-000000000044', 'f17a0000-0000-4000-8000-000000000003', now(), now()),
  ('f17a0000-0000-4000-8000-000000000045', 'f17a0000-0000-4000-8000-000000000004', now(), now());

insert into public.auth_user_session_revocations (user_id, company_id, revoked_by, revoked_at) values
  ('f17a0000-0000-4000-8000-000000000001', 'f17a0000-0000-4000-8000-000000000011', 'f17a0000-0000-4000-8000-000000000002', now() - interval '1 minute');

set local role authenticated;
set local request.jwt.claim.sub = 'f17a0000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"f17a0000-0000-4000-8000-000000000001","role":"authenticated","session_id":"f17a0000-0000-4000-8000-000000000042"}';

select is((select count(*) from public.profiles where id = 'f17a0000-0000-4000-8000-000000000001'), 1::bigint, 'Company A user can read own profile');
select is((select count(*) from public.profiles where id = 'f17a0000-0000-4000-8000-000000000002'), 0::bigint, 'Company A user cannot read Company B profile');
select is((select count(*) from public.companies where id = 'f17a0000-0000-4000-8000-000000000011'), 1::bigint, 'Company A user can read own company');
select is((select count(*) from public.companies where id = 'f17a0000-0000-4000-8000-000000000012'), 0::bigint, 'Company A user cannot read Company B');
select is((select count(*) from public.roles where company_id = 'f17a0000-0000-4000-8000-000000000011'), 3::bigint, 'Company A user can read own roles');
select is((select count(*) from public.roles where company_id = 'f17a0000-0000-4000-8000-000000000012'), 0::bigint, 'Company A user cannot read Company B roles');
select is((select count(*) from public.company_members where company_id = 'f17a0000-0000-4000-8000-000000000011'), 3::bigint, 'Company A members can read their company memberships');
select is((select count(*) from public.company_members where company_id = 'f17a0000-0000-4000-8000-000000000012'), 0::bigint, 'Company A user cannot read Company B memberships');
select ok((select count(*) > 0 from public.role_permissions where company_id = 'f17a0000-0000-4000-8000-000000000011'), 'Company A user can read own role permissions');
select is((select count(*) from public.role_permissions where company_id = 'f17a0000-0000-4000-8000-000000000012'), 0::bigint, 'Company A user cannot read Company B role permissions');
select is((select count(*) from public.company_settings where company_id = 'f17a0000-0000-4000-8000-000000000011'), 1::bigint, 'Company A user can read own settings');
select is((select count(*) from public.company_settings where company_id = 'f17a0000-0000-4000-8000-000000000012'), 0::bigint, 'Company A user cannot read Company B settings');
select is((select count(*) from public.invitations where id = 'f17a0000-0000-4000-8000-000000000031'), 1::bigint, 'Employee manager can read own company invitations');
select is((select count(*) from public.invitations where id = 'f17a0000-0000-4000-8000-000000000032'), 0::bigint, 'Employee manager cannot read Company B invitations');
select ok(public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'employees.manage'), 'Permission helper grants Company A permission');
select ok(not public.has_company_permission('f17a0000-0000-4000-8000-000000000012', 'employees.manage'), 'Permission helper denies Company B permission');
select results_eq(
  $$update public.profiles set full_name = 'RLS test update' where id = 'f17a0000-0000-4000-8000-000000000001' returning id$$,
  $$values ('f17a0000-0000-4000-8000-000000000001'::uuid)$$,
  'User can update own profile'
);
select is_empty(
  $$update public.profiles set full_name = 'unauthorized update' where id = 'f17a0000-0000-4000-8000-000000000002' returning id$$,
  'User cannot update another company user profile'
);

set local request.jwt.claim.sub = 'f17a0000-0000-4000-8000-000000000002';
set local request.jwt.claims = '{"sub":"f17a0000-0000-4000-8000-000000000002","role":"authenticated","session_id":"f17a0000-0000-4000-8000-000000000043"}';

select is((select count(*) from public.companies where id = 'f17a0000-0000-4000-8000-000000000012'), 1::bigint, 'Company B user can read own company');
select is((select count(*) from public.companies where id = 'f17a0000-0000-4000-8000-000000000011'), 0::bigint, 'Company B user cannot read Company A');
select is((select count(*) from public.invitations where id = 'f17a0000-0000-4000-8000-000000000032'), 1::bigint, 'Company B employee manager can read own invitations');
select is((select count(*) from public.invitations where id = 'f17a0000-0000-4000-8000-000000000031'), 0::bigint, 'Company B employee manager cannot read Company A invitations');
select ok(public.has_company_permission('f17a0000-0000-4000-8000-000000000012', 'employees.manage'), 'Company B permission helper grants own permission');
select ok(not public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'employees.manage'), 'Company B permission helper denies Company A permission');

set local request.jwt.claim.sub = 'f17a0000-0000-4000-8000-000000000003';
set local request.jwt.claims = '{"sub":"f17a0000-0000-4000-8000-000000000003","role":"authenticated","session_id":"f17a0000-0000-4000-8000-000000000044"}';

select ok(public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'settings.view'), 'Manager can view company settings');
select ok(not public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'employees.manage'), 'Manager cannot manage employee invitations');
select ok(not public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'permissions.manage'), 'Manager cannot manage role permissions');
select is((select count(*) from public.invitations where id = 'f17a0000-0000-4000-8000-000000000031'), 0::bigint, 'Manager cannot read company invitations');

set local request.jwt.claim.sub = 'f17a0000-0000-4000-8000-000000000004';
set local request.jwt.claims = '{"sub":"f17a0000-0000-4000-8000-000000000004","role":"authenticated","session_id":"f17a0000-0000-4000-8000-000000000045"}';

select ok(public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'dashboard.view'), 'Salesman can view the dashboard');
select ok(public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'products.view'), 'Salesman can view products');
select ok(not public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'products.create'), 'Salesman cannot create products');
select ok(not public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'settings.view'), 'Salesman cannot view company settings');
select ok(not public.has_company_permission('f17a0000-0000-4000-8000-000000000011', 'employees.manage'), 'Salesman cannot manage employees');

set local request.jwt.claim.sub = 'f17a0000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"f17a0000-0000-4000-8000-000000000001","role":"authenticated","session_id":"f17a0000-0000-4000-8000-000000000041"}';

select ok(not public.is_current_auth_session_valid(), 'Session revoked before cutoff is invalid');
select is((select count(*) from public.companies where id = 'f17a0000-0000-4000-8000-000000000011'), 0::bigint, 'Revoked session cannot read its company');

reset role;

select * from finish();
rollback;

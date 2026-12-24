begin;

create extension if not exists pgtap with schema extensions;

select plan(12);

insert into auth.users (id, email) values
  ('e27a0000-0000-4000-8000-000000000001', 'product-owner-a@truvexa.test'),
  ('e27a0000-0000-4000-8000-000000000002', 'product-owner-b@truvexa.test'),
  ('e27a0000-0000-4000-8000-000000000003', 'product-salesman-a@truvexa.test');

insert into public.companies (id, name, slug, created_by) values
  ('e27a0000-0000-4000-8000-000000000011', 'Product Company A', 'product-company-a', 'e27a0000-0000-4000-8000-000000000001'),
  ('e27a0000-0000-4000-8000-000000000012', 'Product Company B', 'product-company-b', 'e27a0000-0000-4000-8000-000000000002');

insert into public.roles (id, company_id, key, name) values
  ('e27a0000-0000-4000-8000-000000000021', 'e27a0000-0000-4000-8000-000000000011', 'owner', 'Owner'),
  ('e27a0000-0000-4000-8000-000000000022', 'e27a0000-0000-4000-8000-000000000011', 'salesman', 'Salesman'),
  ('e27a0000-0000-4000-8000-000000000023', 'e27a0000-0000-4000-8000-000000000012', 'owner', 'Owner');

insert into public.company_members (company_id, user_id, role_id, status, joined_at) values
  ('e27a0000-0000-4000-8000-000000000011', 'e27a0000-0000-4000-8000-000000000001', 'e27a0000-0000-4000-8000-000000000021', 'active', now()),
  ('e27a0000-0000-4000-8000-000000000011', 'e27a0000-0000-4000-8000-000000000003', 'e27a0000-0000-4000-8000-000000000022', 'active', now()),
  ('e27a0000-0000-4000-8000-000000000012', 'e27a0000-0000-4000-8000-000000000002', 'e27a0000-0000-4000-8000-000000000023', 'active', now());

select public.seed_company_role_permissions('e27a0000-0000-4000-8000-000000000011');
select public.seed_company_role_permissions('e27a0000-0000-4000-8000-000000000012');

insert into public.product_categories (id, company_id, name) values
  ('e27a0000-0000-4000-8000-000000000031', 'e27a0000-0000-4000-8000-000000000011', 'Company A Category'),
  ('e27a0000-0000-4000-8000-000000000032', 'e27a0000-0000-4000-8000-000000000012', 'Company B Category');

insert into public.products (id, company_id, category_id, name, sku, sale_price, cost_price) values
  ('e27a0000-0000-4000-8000-000000000041', 'e27a0000-0000-4000-8000-000000000011', 'e27a0000-0000-4000-8000-000000000031', 'Company A Product', 'STAGE-A-1', 100, 60),
  ('e27a0000-0000-4000-8000-000000000042', 'e27a0000-0000-4000-8000-000000000012', 'e27a0000-0000-4000-8000-000000000032', 'Company B Product', 'STAGE-B-1', 200, 120);

insert into public.inventory_balances (company_id, product_id, quantity) values
  ('e27a0000-0000-4000-8000-000000000011', 'e27a0000-0000-4000-8000-000000000041', 5),
  ('e27a0000-0000-4000-8000-000000000012', 'e27a0000-0000-4000-8000-000000000042', 9);

set local role authenticated;
set local request.jwt.claim.sub = 'e27a0000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"e27a0000-0000-4000-8000-000000000001","role":"authenticated"}';

select is((select count(*) from public.product_categories where company_id = 'e27a0000-0000-4000-8000-000000000011'), 1::bigint, 'Owner can view own categories');
select is((select count(*) from public.product_categories where company_id = 'e27a0000-0000-4000-8000-000000000012'), 0::bigint, 'Owner cannot view other-company categories');
select is((select count(*) from public.products where company_id = 'e27a0000-0000-4000-8000-000000000011'), 1::bigint, 'Owner can view own products');
select is((select count(*) from public.inventory_balances where company_id = 'e27a0000-0000-4000-8000-000000000012'), 0::bigint, 'Owner cannot view other-company balances');

select is((select public.adjust_inventory('e27a0000-0000-4000-8000-000000000041', 2::numeric, 'Product inventory test')), 7::numeric, 'Owner adjustment updates stock atomically');
select is((select quantity from public.inventory_balances where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041'), 7::numeric, 'Inventory balance reflects adjustment');
select is((select balance_after from public.inventory_movements where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041'), 7::numeric, 'Inventory movement records resulting balance');
select is((select unit_cost from public.inventory_movements where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041'), 60::numeric, 'Inventory movement preserves its cost snapshot');
select is((select cost_price from public.products where id = 'e27a0000-0000-4000-8000-000000000041'), 60::numeric, 'Product core cost price is stored');
select is(public.inventory_stock_status(0::numeric), 'Out of Stock', 'Zero quantity maps to Out of Stock');
select is(public.inventory_stock_status(0.001::numeric), 'In Stock', 'Positive quantity maps to In Stock');
select throws_ok(
  $$select public.adjust_inventory('e27a0000-0000-4000-8000-000000000041', -8::numeric, 'Negative balance test')$$,
  'P0001',
  'Adjustment would make stock negative',
  'Inventory adjustment prevents negative stock'
);

reset role;

select * from finish();
rollback;

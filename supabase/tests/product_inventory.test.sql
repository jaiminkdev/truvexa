begin;

create extension if not exists pgtap with schema extensions;

select plan(69);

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

insert into auth.sessions (id, user_id, created_at, updated_at) values
  ('e27a0000-0000-4000-8000-000000000061', 'e27a0000-0000-4000-8000-000000000001', now(), now()),
  ('e27a0000-0000-4000-8000-000000000062', 'e27a0000-0000-4000-8000-000000000002', now(), now()),
  ('e27a0000-0000-4000-8000-000000000063', 'e27a0000-0000-4000-8000-000000000003', now(), now());

delete from public.role_permissions rp
using public.permissions p
where rp.company_id = 'e27a0000-0000-4000-8000-000000000011'
  and rp.role_id = 'e27a0000-0000-4000-8000-000000000022'
  and rp.permission_id = p.id
  and p.key = 'products.view';

insert into public.role_permissions (company_id, role_id, permission_id)
select 'e27a0000-0000-4000-8000-000000000011',
       'e27a0000-0000-4000-8000-000000000022',
       p.id
from public.permissions p
where p.key = 'products.edit';

insert into public.product_categories (id, company_id, name) values
  ('e27a0000-0000-4000-8000-000000000031', 'e27a0000-0000-4000-8000-000000000011', 'Company A Category'),
  ('e27a0000-0000-4000-8000-000000000032', 'e27a0000-0000-4000-8000-000000000012', 'Company B Category');

insert into public.suppliers (id, company_id, name, supplier_code) values
  ('e27a0000-0000-4000-8000-000000000033', 'e27a0000-0000-4000-8000-000000000011', 'Company A Supplier', 'SUP-A-1');

insert into public.products (id, company_id, category_id, name, sku, sale_price, cost_price) values
  ('e27a0000-0000-4000-8000-000000000041', 'e27a0000-0000-4000-8000-000000000011', 'e27a0000-0000-4000-8000-000000000031', 'Company A Product', 'STAGE-A-1', 100, 60),
  ('e27a0000-0000-4000-8000-000000000042', 'e27a0000-0000-4000-8000-000000000012', 'e27a0000-0000-4000-8000-000000000032', 'Company B Product', 'STAGE-B-1', 200, 120);

insert into public.inventory_balances (company_id, product_id, quantity) values
  ('e27a0000-0000-4000-8000-000000000011', 'e27a0000-0000-4000-8000-000000000041', 5),
  ('e27a0000-0000-4000-8000-000000000012', 'e27a0000-0000-4000-8000-000000000042', 9);

insert into public.inventory_movements (
  company_id, product_id, movement_type, quantity_delta, balance_after,
  reference, source_type, unit_cost, created_by
) values
  ('e27a0000-0000-4000-8000-000000000011', 'e27a0000-0000-4000-8000-000000000041', 'opening', 5, 5, 'Opening stock', 'test', 60, 'e27a0000-0000-4000-8000-000000000001'),
  ('e27a0000-0000-4000-8000-000000000012', 'e27a0000-0000-4000-8000-000000000042', 'opening', 9, 9, 'Opening stock', 'test', 120, 'e27a0000-0000-4000-8000-000000000002');

set local role authenticated;
set local request.jwt.claim.sub = 'e27a0000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"e27a0000-0000-4000-8000-000000000001","role":"authenticated","session_id":"e27a0000-0000-4000-8000-000000000061"}';

select is((select count(*) from public.product_categories where company_id = 'e27a0000-0000-4000-8000-000000000011'), 1::bigint, 'Owner can view own categories');
select is((select count(*) from public.product_categories where company_id = 'e27a0000-0000-4000-8000-000000000012'), 0::bigint, 'Owner cannot view other-company categories');
select is((select count(*) from public.products where company_id = 'e27a0000-0000-4000-8000-000000000011'), 1::bigint, 'Owner can view own products');
select is((select count(*) from public.inventory_balances where company_id = 'e27a0000-0000-4000-8000-000000000012'), 0::bigint, 'Owner cannot view other-company balances');

select is((select public.adjust_inventory('e27a0000-0000-4000-8000-000000000041', 2::numeric, 'Product inventory test', 'e27a0000-0000-4000-8000-000000000051')), 7::numeric, 'Owner adjustment updates stock atomically');
select is((select public.adjust_inventory('e27a0000-0000-4000-8000-000000000041', 2::numeric, 'Product inventory test', 'e27a0000-0000-4000-8000-000000000051')), 7::numeric, 'Repeated adjustment request does not apply twice');
select is((select quantity from public.inventory_balances where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041'), 7::numeric, 'Inventory balance reflects adjustment');
select is((select balance_after from public.inventory_movements where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041' and request_id = 'e27a0000-0000-4000-8000-000000000051'), 7::numeric, 'Inventory movement records resulting balance');
select is((select count(*) from public.inventory_movements where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041' and request_id = 'e27a0000-0000-4000-8000-000000000051'), 1::bigint, 'Idempotent adjustment creates one movement');
select is((select sum(quantity_delta) from public.inventory_movements where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041'), (select quantity from public.inventory_balances where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041'), 'Inventory balance reconciles to movement history');
select is((select unit_cost from public.inventory_movements where company_id = 'e27a0000-0000-4000-8000-000000000011' and product_id = 'e27a0000-0000-4000-8000-000000000041' and request_id = 'e27a0000-0000-4000-8000-000000000051'), 60::numeric, 'Inventory movement preserves its cost snapshot');
select is((select cost_price from public.products where id = 'e27a0000-0000-4000-8000-000000000041'), 60::numeric, 'Product core cost price is stored');
select is(public.inventory_stock_status(0::numeric), 'Out of Stock', 'Zero quantity maps to Out of Stock');
select is(public.inventory_stock_status(0.001::numeric), 'In Stock', 'Positive quantity maps to In Stock');
select is((select low_stock_threshold from public.products where id = 'e27a0000-0000-4000-8000-000000000041'), 0::numeric, 'Existing products receive a disabled threshold by default');
select is(public.inventory_stock_status(0::numeric, 5::numeric), 'Out of Stock', 'Zero quantity remains Out of Stock with a threshold');
select is(public.inventory_stock_status(5::numeric, 5::numeric), 'Low Stock', 'Quantity at threshold maps to Low Stock');
select is(public.inventory_stock_status(4::numeric, 5::numeric), 'Low Stock', 'Positive quantity below threshold maps to Low Stock');
select is(public.inventory_stock_status(6::numeric, 5::numeric), 'In Stock', 'Quantity above threshold maps to In Stock');
select is(public.inventory_stock_status(1::numeric, 0::numeric), 'In Stock', 'Zero threshold disables Low Stock');
select is(public.inventory_stock_status(0::numeric, 0::numeric), 'Out of Stock', 'Zero threshold does not change Out of Stock');
select lives_ok(
  $$select public.create_product_with_low_stock_threshold(
    'e27a0000-0000-4000-8000-000000000031',
    'Threshold Product',
    'THRESHOLD-1',
    null,
    'Low-stock threshold test',
    50::numeric,
    25::numeric,
    4::numeric,
    5::numeric
  )$$,
  'Product creation accepts and saves a low-stock threshold'
);
select is((select low_stock_threshold from public.products where sku = 'THRESHOLD-1'), 5::numeric, 'Created product retains its threshold');
select is((
  select public.inventory_stock_status(b.quantity, p.low_stock_threshold)
  from public.inventory_balances b
  join public.products p on p.id = b.product_id
  where p.sku = 'THRESHOLD-1'
), 'Low Stock', 'Opening stock below the configured threshold is Low Stock');
select lives_ok(
  $$select public.update_product_with_low_stock_threshold(
    'e27a0000-0000-4000-8000-000000000041',
    'e27a0000-0000-4000-8000-000000000031',
    'Company A Product',
    'STAGE-A-1',
    null,
    'Updated low-stock threshold test',
    100::numeric,
    60::numeric,
    7::numeric
  )$$,
  'Product updates accept and save a low-stock threshold'
);
select is((select low_stock_threshold from public.products where id = 'e27a0000-0000-4000-8000-000000000041'), 7::numeric, 'Updated product retains its threshold');
select is((
  select public.inventory_stock_status(b.quantity, p.low_stock_threshold)
  from public.inventory_balances b
  join public.products p on p.id = b.product_id
  where p.id = 'e27a0000-0000-4000-8000-000000000041'
), 'Low Stock', 'Existing inventory balance reflects the updated threshold');
select throws_ok(
  $$select public.adjust_inventory('e27a0000-0000-4000-8000-000000000041', -8::numeric, 'Negative balance test', 'e27a0000-0000-4000-8000-000000000052')$$,
  'P0001',
  'Adjustment would make stock negative',
  'Inventory adjustment prevents negative stock'
);

select lives_ok(
  $$select public.create_purchase(
    'e27a0000-0000-4000-8000-000000000033',
    '[{"product_id":"e27a0000-0000-4000-8000-000000000041","quantity":10,"unit_cost":12.50}]'::jsonb,
    'purchase workflow draft'
  )$$,
  'Purchase can be created as a draft'
);
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  7::numeric,
  'Creating a purchase does not change stock'
);
select throws_ok(
  $$select public.cancel_purchase((select id from public.purchases where notes='purchase workflow draft'), 'Not ordered')$$,
  'P0001',
  'Only ordered or partially received purchases can be cancelled',
  'Draft purchase cannot be cancelled'
);
select lives_ok(
  $$select public.update_draft_purchase(
    (select id from public.purchases where notes='purchase workflow draft'),
    'e27a0000-0000-4000-8000-000000000033',
    '[{"product_id":"e27a0000-0000-4000-8000-000000000041","quantity":8,"unit_cost":10}]'::jsonb,
    'edited purchase draft'
  )$$,
  'Draft purchase can be edited'
);
select is((select subtotal from public.purchases where notes='edited purchase draft'), 80::numeric, 'Draft edit recalculates its subtotal');
select is((select ordered_quantity from public.purchase_items where purchase_id=(select id from public.purchases where notes='edited purchase draft')), 8::numeric, 'Draft edit replaces its ordered quantities');
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  7::numeric,
  'Editing a draft does not change stock'
);
select lives_ok(
  $$select public.confirm_purchase((select id from public.purchases where notes='edited purchase draft'))$$,
  'Draft purchase can still be confirmed'
);
select is((select status from public.purchases where notes='edited purchase draft'), 'ordered', 'Confirmation changes draft to ordered');
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  7::numeric,
  'Confirming an order does not change stock'
);
select throws_ok(
  $$select public.delete_draft_purchase((select id from public.purchases where notes='edited purchase draft'))$$,
  'P0001',
  'Only draft purchases can be deleted',
  'Ordered purchase cannot be deleted'
);
select lives_ok(
  $$select public.receive_purchase(
    (select id from public.purchases where notes='edited purchase draft'),
    jsonb_build_array(jsonb_build_object(
      'purchase_item_id',(select id from public.purchase_items where purchase_id=(select id from public.purchases where notes='edited purchase draft')),
      'quantity',3
    )),
    'e27a0000-0000-4000-8000-000000000081',
    'Partial receipt'
  )$$,
  'Ordered purchase supports a partial receipt'
);
select is((select status from public.purchases where notes='edited purchase draft'), 'partially_received', 'Partial receipt updates purchase status');
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  10::numeric,
  'Partial receipt increases stock by received quantity'
);
select lives_ok(
  $$select public.cancel_purchase((select id from public.purchases where notes='edited purchase draft'), 'Supplier unable to deliver balance')$$,
  'Partially received purchase can be cancelled'
);
select is((select status from public.purchases where notes='edited purchase draft'), 'cancelled', 'Cancellation preserves the purchase as cancelled');
select is((select cancellation_reason from public.purchases where notes='edited purchase draft'), 'Supplier unable to deliver balance', 'Cancellation reason is preserved');
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  10::numeric,
  'Cancellation does not reverse or add received stock'
);
select is(
  (select count(*) from public.purchase_receipt_items pri join public.purchase_receipts pr on pr.id=pri.receipt_id where pr.purchase_id=(select id from public.purchases where notes='edited purchase draft')),
  1::bigint,
  'Cancellation preserves receipt history'
);
select throws_ok(
  $$select public.receive_purchase(
    (select id from public.purchases where notes='edited purchase draft'),
    '[{"purchase_item_id":"e27a0000-0000-4000-8000-000000000091","quantity":1}]'::jsonb,
    'e27a0000-0000-4000-8000-000000000082',
    null
  )$$,
  'P0001',
  'Purchase cannot receive goods',
  'Cancelled purchase cannot receive more goods'
);
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  10::numeric,
  'Rejected receipt on cancelled purchase does not change stock'
);
select throws_ok(
  $$select public.update_draft_purchase(
    (select id from public.purchases where notes='edited purchase draft'),
    'e27a0000-0000-4000-8000-000000000033',
    '[{"product_id":"e27a0000-0000-4000-8000-000000000041","quantity":1,"unit_cost":1}]'::jsonb,
    null
  )$$,
  'P0001',
  'Only draft purchases can be edited',
  'Cancelled purchase cannot be edited'
);
select throws_ok(
  $$select public.delete_draft_purchase((select id from public.purchases where notes='edited purchase draft'))$$,
  'P0001',
  'Only draft purchases can be deleted',
  'Cancelled purchase cannot be deleted'
);
select lives_ok(
  $$select public.create_purchase(
    'e27a0000-0000-4000-8000-000000000033',
    '[{"product_id":"e27a0000-0000-4000-8000-000000000041","quantity":2,"unit_cost":5}]'::jsonb,
    'deletable purchase draft'
  )$$,
  'A second draft can be created for deletion'
);
select lives_ok(
  $$select public.delete_draft_purchase((select id from public.purchases where notes='deletable purchase draft'))$$,
  'Unwanted draft can be deleted'
);
select is((select count(*) from public.purchases where notes='deletable purchase draft'), 0::bigint, 'Deleted draft is removed');
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  10::numeric,
  'Deleting a draft does not change stock'
);
select lives_ok(
  $$select public.create_purchase(
    'e27a0000-0000-4000-8000-000000000033',
    '[{"product_id":"e27a0000-0000-4000-8000-000000000041","quantity":1,"unit_cost":8}]'::jsonb,
    'fully received purchase'
  )$$,
  'Purchase can be created for complete receipt lifecycle'
);
select lives_ok(
  $$select public.confirm_purchase((select id from public.purchases where notes='fully received purchase'))$$,
  'Second draft can be confirmed'
);
select lives_ok(
  $$select public.receive_purchase(
    (select id from public.purchases where notes='fully received purchase'),
    jsonb_build_array(jsonb_build_object(
      'purchase_item_id',(select id from public.purchase_items where purchase_id=(select id from public.purchases where notes='fully received purchase')),
      'quantity',1
    )),
    'e27a0000-0000-4000-8000-000000000083',
    'Full receipt'
  )$$,
  'Ordered purchase supports full receipt'
);
select lives_ok(
  $$select public.receive_purchase(
    (select id from public.purchases where notes='fully received purchase'),
    jsonb_build_array(jsonb_build_object(
      'purchase_item_id',(select id from public.purchase_items where purchase_id=(select id from public.purchases where notes='fully received purchase')),
      'quantity',1
    )),
    'e27a0000-0000-4000-8000-000000000083',
    'Full receipt retry'
  )$$,
  'Repeated receipt request is idempotent'
);
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  11::numeric,
  'Repeated receipt does not change stock twice'
);
select is((select status from public.purchases where notes='fully received purchase'), 'received', 'Full receipt completes purchase');
select throws_ok(
  $$select public.cancel_purchase((select id from public.purchases where notes='fully received purchase'), 'Too late')$$,
  'P0001',
  'Only ordered or partially received purchases can be cancelled',
  'Fully received purchase cannot be cancelled'
);
select is(
  (select quantity from public.inventory_balances where company_id='e27a0000-0000-4000-8000-000000000011' and product_id='e27a0000-0000-4000-8000-000000000041'),
  11::numeric,
  'Rejected cancellation of received purchase does not change stock'
);

set local request.jwt.claim.sub = 'e27a0000-0000-4000-8000-000000000003';
set local request.jwt.claims = '{"sub":"e27a0000-0000-4000-8000-000000000003","role":"authenticated","session_id":"e27a0000-0000-4000-8000-000000000063"}';

select is((select count(*) from public.products where id = 'e27a0000-0000-4000-8000-000000000041'), 0::bigint, 'Product editor without products.view cannot query product rows');
select ok(public.can_access_product_image('e27a0000-0000-4000-8000-000000000011/e27a0000-0000-4000-8000-000000000041/e27a0000-0000-4000-8000-000000000071.jpg', 'products.edit'), 'Product editor can authorize its company product image path');
select ok(not public.can_access_product_image('e27a0000-0000-4000-8000-000000000011/e27a0000-0000-4000-8000-000000000041/e27a0000-0000-4000-8000-000000000071.jpg', 'products.view'), 'Product editor without products.view cannot authorize image viewing');
select ok(not public.can_access_product_image('e27a0000-0000-4000-8000-000000000012/e27a0000-0000-4000-8000-000000000042/e27a0000-0000-4000-8000-000000000071.jpg', 'products.edit'), 'Product editor cannot authorize another company image path');
select ok(not public.can_access_product_image('invalid/path', 'products.edit'), 'Malformed image paths are denied');
select throws_ok(
  $$select public.cancel_purchase((select id from public.purchases where notes='fully received purchase'), 'Unauthorized cancellation')$$,
  'P0001',
  'purchases.approve permission required',
  'Members without purchase approval permission cannot cancel orders'
);

reset role;

select * from finish();
rollback;

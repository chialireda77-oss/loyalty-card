BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('aa000000-0000-0000-0000-000000000001', 'sub-admin@test.local'),
  ('aa000000-0000-0000-0000-000000000002', 'sub-owner@test.local'),
  ('aa000000-0000-0000-0000-000000000003', 'sub-cashier@test.local'),
  ('aa000000-0000-0000-0000-000000000004', 'sub-student@test.local'),
  ('aa000000-0000-0000-0000-000000000005', 'sub-owner-b@test.local'),
  ('aa000000-0000-0000-0000-000000000006', 'sub-inactive-owner@test.local');

INSERT INTO public.platform_admins (user_id) VALUES
  ('aa000000-0000-0000-0000-000000000001');

INSERT INTO public.shops (id, name, slug, da_per_point, max_order_da, min_earn_interval_minutes, trial_started_at) VALUES
  ('bb000000-0000-0000-0000-000000000001', 'Sub Shop A', 'sub-shop-a', 100, 5000, 0, now()),
  ('bb000000-0000-0000-0000-000000000002', 'Sub Shop B', 'sub-shop-b', 100, 5000, 0, now());

INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('cc000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000002', 'bb000000-0000-0000-0000-000000000001', 'owner', true),
  ('cc000000-0000-0000-0000-000000000002', 'aa000000-0000-0000-0000-000000000003', 'bb000000-0000-0000-0000-000000000001', 'cashier', true),
  ('cc000000-0000-0000-0000-000000000003', 'aa000000-0000-0000-0000-000000000005', 'bb000000-0000-0000-0000-000000000002', 'owner', true),
  ('cc000000-0000-0000-0000-000000000004', 'aa000000-0000-0000-0000-000000000006', 'bb000000-0000-0000-0000-000000000001', 'owner', false);

INSERT INTO public.cards (id, shop_id, user_id, name, card_code) VALUES
  ('dd000000-0000-0000-0000-000000000001', 'bb000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000004', 'Sub Student', 'SUBCODE-A');

INSERT INTO public.rewards (id, shop_id, name, cost, active) VALUES
  ('ee000000-0000-0000-0000-000000000001', 'bb000000-0000-0000-0000-000000000001', 'Sub Reward', 10, true);

SELECT paid_until AS sub_initial_paid
FROM public.shops WHERE id = 'bb000000-0000-0000-0000-000000000001' \gset

SELECT plan(77);

SELECT ok(
  EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shops'
      AND column_name = 'paid_until' AND is_nullable = 'NO'
      AND column_default IS NOT NULL
  ),
  'shops.paid_until exists with not null and default'
);
SELECT ok(
  (SELECT paid_until FROM public.shops WHERE id = 'bb000000-0000-0000-0000-000000000001')
    = now() + interval '1 month',
  'paid_until defaults to now() + 1 month'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.platform_admins'::regclass),
  'platform_admins has RLS enabled'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.subscription_payments'::regclass),
  'subscription_payments has RLS enabled'
);

SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '{}';

SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'permission denied for function admin_list_shops',
  'anon cannot execute admin_list_shops'
);
SELECT throws_ok(
  $$ SELECT public.admin_record_payment('bb000000-0000-0000-0000-000000000001'::uuid, 1, 1000, 'x', 'ef000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'permission denied for function admin_record_payment',
  'anon cannot execute admin_record_payment'
);
SELECT throws_ok(
  $$ SELECT public.admin_void_payment('ef000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'permission denied for function admin_void_payment',
  'anon cannot execute admin_void_payment'
);
SELECT throws_ok(
  $$ SELECT public.get_subscription('sub-shop-a') $$,
  '42501', 'permission denied for function get_subscription',
  'anon cannot execute get_subscription'
);
SELECT throws_ok(
  $$ SELECT * FROM public.platform_admins $$,
  '42501', 'permission denied for table platform_admins',
  'anon cannot read platform_admins'
);
SELECT throws_ok(
  $$ SELECT * FROM public.subscription_payments $$,
  '42501', 'permission denied for table subscription_payments',
  'anon cannot read subscription_payments'
);
SELECT throws_ok(
  $$ INSERT INTO public.subscription_payments (shop_id, months, amount_da, request_id, recorded_by, period_before, period_after) VALUES ('bb000000-0000-0000-0000-000000000001', 1, 1000, 'ef000000-0000-0000-0000-000000000099', 'aa000000-0000-0000-0000-000000000001', now(), now() + interval '1 month') $$,
  '42501', 'permission denied for table subscription_payments',
  'anon cannot insert subscription_payments'
);
SELECT throws_ok(
  $$ INSERT INTO public.platform_admins (user_id) VALUES ('aa000000-0000-0000-0000-000000000001') $$,
  '42501', 'permission denied for table platform_admins',
  'anon cannot insert platform_admins'
);

RESET ROLE;
SET LOCAL ROLE authenticated;

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'student cannot call admin_list_shops'
);
SELECT throws_ok(
  $$ SELECT public.admin_record_payment('bb000000-0000-0000-0000-000000000001'::uuid, 1, 1000, 'x', 'ef000000-0000-0000-0000-000000000002'::uuid) $$,
  '42501', 'not_authorized',
  'student cannot call admin_record_payment'
);
SELECT throws_ok(
  $$ SELECT public.admin_void_payment('ef000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'not_authorized',
  'student cannot call admin_void_payment'
);
SELECT throws_ok(
  $$ SELECT public.get_subscription('sub-shop-a') $$,
  '42501', 'not_authorized',
  'student cannot call get_subscription'
);
SELECT throws_ok(
  $$ SELECT * FROM public.platform_admins $$,
  '42501', 'permission denied for table platform_admins',
  'student cannot read platform_admins'
);
SELECT throws_ok(
  $$ SELECT * FROM public.subscription_payments $$,
  '42501', 'permission denied for table subscription_payments',
  'student cannot read subscription_payments'
);
SELECT throws_ok(
  $$ INSERT INTO public.subscription_payments (shop_id, months, amount_da, request_id, recorded_by, period_before, period_after) VALUES ('bb000000-0000-0000-0000-000000000001', 1, 1000, 'ef000000-0000-0000-0000-000000000098', 'aa000000-0000-0000-0000-000000000001', now(), now() + interval '1 month') $$,
  '42501', 'permission denied for table subscription_payments',
  'student cannot insert subscription_payments'
);
SELECT throws_ok(
  $$ DELETE FROM public.subscription_payments $$,
  '42501', 'permission denied for table subscription_payments',
  'student cannot delete subscription_payments'
);

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'cashier cannot call admin_list_shops'
);
SELECT throws_ok(
  $$ SELECT public.admin_record_payment('bb000000-0000-0000-0000-000000000001'::uuid, 1, 1000, 'x', 'ef000000-0000-0000-0000-000000000003'::uuid) $$,
  '42501', 'not_authorized',
  'cashier cannot call admin_record_payment'
);
SELECT throws_ok(
  $$ SELECT public.admin_void_payment('ef000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'not_authorized',
  'cashier cannot call admin_void_payment'
);
SELECT throws_ok(
  $$ SELECT public.get_subscription('sub-shop-a') $$,
  '42501', 'not_authorized',
  'cashier cannot call get_subscription'
);

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'owner cannot call admin_list_shops'
);
SELECT throws_ok(
  $$ SELECT public.admin_record_payment('bb000000-0000-0000-0000-000000000001'::uuid, 1, 1000, 'x', 'ef000000-0000-0000-0000-000000000004'::uuid) $$,
  '42501', 'not_authorized',
  'owner cannot call admin_record_payment'
);
SELECT throws_ok(
  $$ SELECT public.admin_void_payment('ef000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'not_authorized',
  'owner cannot call admin_void_payment'
);
SELECT public.get_subscription('sub-shop-a') AS sub_owner_sub \gset
SELECT ok(
  (:'sub_owner_sub'::jsonb)->>'status' = 'trial'
  AND ((:'sub_owner_sub'::jsonb)->>'days_left')::int >= 28
  AND (:'sub_owner_sub'::jsonb)->>'paid_until' IS NOT NULL,
  'active owner gets own trial subscription'
);
SELECT throws_ok(
  $$ SELECT public.get_subscription('sub-shop-b') $$,
  '42501', 'not_authorized',
  'owner cannot get another shop subscription'
);
SELECT throws_ok(
  $$ SELECT public.get_subscription('missing-shop') $$,
  'P0002', 'shop_not_found',
  'get_subscription rejects unknown shop'
);
SELECT throws_ok(
  $$ UPDATE public.shops SET paid_until = now() + interval '1 year' WHERE id = 'bb000000-0000-0000-0000-000000000001' $$,
  '42501', 'permission denied for table shops',
  'owner cannot update paid_until'
);
SELECT ok(
  (SELECT paid_until FROM public.shops WHERE id = 'bb000000-0000-0000-0000-000000000001')
    = :'sub_initial_paid'::timestamptz,
  'owner update left paid_until unchanged'
);

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000006","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.get_subscription('sub-shop-a') $$,
  '42501', 'not_authorized',
  'inactive owner cannot call get_subscription'
);

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.get_subscription('sub-shop-a') $$,
  '42501', 'not_authorized',
  'admin who is not owner cannot call get_subscription'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_shop \gset
SELECT ok(
  (:'sub_admin_shop'::jsonb)->>'shop_name' = 'Sub Shop A'
  AND (:'sub_admin_shop'::jsonb)->>'shop_slug' = 'sub-shop-a'
  AND (:'sub_admin_shop'::jsonb)->>'owner_email' = 'sub-owner@test.local'
  AND (:'sub_admin_shop'::jsonb)->>'status' = 'trial'
  AND jsonb_array_length((:'sub_admin_shop'::jsonb)->'payments') = 0
  AND ((:'sub_admin_shop'::jsonb)->>'month_total_da')::int = 0
  AND (:'sub_admin_shop'::jsonb)->>'days_left' IS NOT NULL,
  'admin_list_shops returns trial shop details'
);
SELECT throws_ok(
  $$ SELECT public.admin_record_payment('bb000000-0000-0000-0000-000000000001'::uuid, 1, 5000, NULL, NULL) $$,
  '22023', 'invalid_request_id',
  'admin_record_payment rejects null request_id'
);
SELECT throws_ok(
  $$ SELECT public.admin_record_payment('bb000000-0000-0000-0000-000000000001'::uuid, 0, 5000, NULL, 'ef000000-0000-0000-0000-000000000010'::uuid) $$,
  '22023', 'invalid_input',
  'admin_record_payment rejects zero months'
);
SELECT throws_ok(
  $$ SELECT public.admin_record_payment('bb000000-0000-0000-0000-000000000001'::uuid, 1, 0, NULL, 'ef000000-0000-0000-0000-000000000011'::uuid) $$,
  '22023', 'invalid_amount',
  'admin_record_payment rejects zero amount'
);
SELECT throws_ok(
  $$ SELECT public.admin_record_payment('bb000000-0000-0000-0000-000000000099'::uuid, 1, 5000, NULL, 'ef000000-0000-0000-0000-000000000012'::uuid) $$,
  'P0002', 'shop_not_found',
  'admin_record_payment rejects unknown shop'
);

SELECT public.admin_record_payment(
  'bb000000-0000-0000-0000-000000000001'::uuid, 1, 5000, 'Janvier', 'ef000000-0000-0000-0000-000000000101'::uuid
) AS sub_pay_1 \gset
SELECT ok(
  (:'sub_pay_1'::jsonb)->>'months' = '1'
  AND (:'sub_pay_1'::jsonb)->>'amount_da' = '5000'
  AND (:'sub_pay_1'::jsonb)->>'note' = 'Janvier'
  AND (:'sub_pay_1'::jsonb)->>'recorded_by' = 'aa000000-0000-0000-0000-000000000001'
  AND (:'sub_pay_1'::jsonb)->>'voided_at' IS NULL
  AND ((:'sub_pay_1'::jsonb)->>'period_before')::timestamptz = :'sub_initial_paid'::timestamptz
  AND ((:'sub_pay_1'::jsonb)->>'period_after')::timestamptz = :'sub_initial_paid'::timestamptz + interval '1 month',
  'admin_record_payment extends from existing paid_until'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_shop_1 \gset
SELECT is(
  ((:'sub_admin_shop_1'::jsonb)->>'paid_until')::timestamptz,
  ((:'sub_pay_1'::jsonb)->>'period_after')::timestamptz,
  'recorded payment updates shops.paid_until'
);

SELECT public.admin_record_payment(
  'bb000000-0000-0000-0000-000000000001'::uuid, 1, 5000, 'Janvier', 'ef000000-0000-0000-0000-000000000101'::uuid
) AS sub_pay_1_dup \gset
SELECT is(
  (:'sub_pay_1_dup'::jsonb)->>'id',
  (:'sub_pay_1'::jsonb)->>'id',
  'duplicate request_id returns existing payment'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_shop_dup \gset
SELECT ok(
  ((:'sub_admin_shop_dup'::jsonb)->>'paid_until')::timestamptz = ((:'sub_pay_1'::jsonb)->>'period_after')::timestamptz
  AND jsonb_array_length((:'sub_admin_shop_dup'::jsonb)->'payments') = 1,
  'duplicate request_id adds nothing'
);

SELECT public.admin_record_payment(
  'bb000000-0000-0000-0000-000000000001'::uuid, 2, 12000, NULL, 'ef000000-0000-0000-0000-000000000102'::uuid
) AS sub_pay_2 \gset
SELECT ok(
  ((:'sub_pay_2'::jsonb)->>'period_before')::timestamptz = ((:'sub_pay_1'::jsonb)->>'period_after')::timestamptz
  AND ((:'sub_pay_2'::jsonb)->>'period_after')::timestamptz = ((:'sub_pay_2'::jsonb)->>'period_before')::timestamptz + interval '2 months',
  'second payment extends previous period'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_shop_2 \gset
SELECT is((:'sub_admin_shop_2'::jsonb)->>'status', 'active', 'paid shop status is active');
SELECT is(jsonb_array_length((:'sub_admin_shop_2'::jsonb)->'payments'), 2, 'admin_list_shops returns payment history');
SELECT is(((:'sub_admin_shop_2'::jsonb)->>'month_total_da')::int, 17000, 'admin_list_shops totals cash this month');

SELECT throws_ok(
  format($$ SELECT public.admin_void_payment(%L::uuid) $$, (:'sub_pay_1'::jsonb)->>'id'),
  'P0001', 'not_latest_payment',
  'void rejects non-latest non-voided payment'
);
SELECT throws_ok(
  $$ SELECT public.admin_void_payment('ef000000-0000-0000-0000-000000000999'::uuid) $$,
  'P0002', 'payment_not_found',
  'void rejects unknown payment'
);

SELECT public.admin_void_payment(((:'sub_pay_2'::jsonb)->>'id')::uuid) AS sub_void_2 \gset
SELECT ok(
  (:'sub_void_2'::jsonb)->>'voided_at' IS NOT NULL,
  'void sets voided_at on latest payment'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_shop_v2 \gset
SELECT is(
  ((:'sub_admin_shop_v2'::jsonb)->>'paid_until')::timestamptz,
  ((:'sub_pay_2'::jsonb)->>'period_before')::timestamptz,
  'void restores period_before'
);
SELECT throws_ok(
  format($$ SELECT public.admin_void_payment(%L::uuid) $$, (:'sub_pay_2'::jsonb)->>'id'),
  'P0001', 'payment_already_voided',
  'void rejects already voided payment'
);
SELECT is(((:'sub_admin_shop_v2'::jsonb)->>'month_total_da')::int, 5000, 'voided payment excluded from month total');

RESET ROLE;
SELECT throws_ok(
  $$ DELETE FROM public.subscription_payments $$,
  'P0001', 'payments_cannot_be_deleted',
  'subscription payments cannot be deleted'
);
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000001","role":"authenticated"}';

SELECT public.admin_void_payment(((:'sub_pay_1'::jsonb)->>'id')::uuid) AS sub_void_1 \gset
SELECT ok((:'sub_void_1'::jsonb)->>'voided_at' IS NOT NULL, 'void succeeds on remaining latest payment');
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_shop_v1 \gset
SELECT is(
  ((:'sub_admin_shop_v1'::jsonb)->>'paid_until')::timestamptz,
  :'sub_initial_paid'::timestamptz,
  'void restores original paid_until'
);
SELECT is(((:'sub_admin_shop_v1'::jsonb)->>'month_total_da')::int, 0, 'all voided clears month total');

RESET ROLE;
UPDATE public.shops
SET paid_until = now() - interval '1 day'
WHERE id = 'bb000000-0000-0000-0000-000000000001';
SET LOCAL ROLE authenticated;

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT public.get_subscription('sub-shop-a') AS sub_grace_sub \gset
SELECT ok(
  (:'sub_grace_sub'::jsonb)->>'status' = 'grace'
  AND ((:'sub_grace_sub'::jsonb)->>'days_left')::int <= 0,
  'owner subscription status is grace after paid_until'
);
SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_grace \gset
SELECT is((:'sub_admin_grace'::jsonb)->>'status', 'grace', 'admin list reports grace status');

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT public.earn_points('SUBCODE-A', 1000, 'ef000000-0000-0000-0000-000000000201'::uuid) AS sub_earn_grace \gset
SELECT is((:'sub_earn_grace'::jsonb)->>'points', '10', 'earn_points works during grace period');

RESET ROLE;
UPDATE public.shops
SET paid_until = now() - interval '3 days'
WHERE id = 'bb000000-0000-0000-0000-000000000001';
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT public.earn_points('SUBCODE-A', 1000, 'ef000000-0000-0000-0000-000000000202'::uuid) AS sub_earn_boundary \gset
SELECT is((:'sub_earn_boundary'::jsonb)->>'points', '10', 'earn_points works at exactly 3 days past paid_until');

RESET ROLE;
UPDATE public.shops
SET paid_until = now() - interval '3 days' - interval '1 second'
WHERE id = 'bb000000-0000-0000-0000-000000000001';
SELECT paid_until AS sub_expired_paid
FROM public.shops WHERE id = 'bb000000-0000-0000-0000-000000000001' \gset
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000003","role":"authenticated"}';

SELECT throws_ok(
  $$ SELECT public.earn_points('SUBCODE-A', 1000, 'ef000000-0000-0000-0000-000000000203'::uuid) $$,
  'P0001', 'subscription_expired',
  'earn_points rejects past grace period'
);
SELECT public.earn_points('SUBCODE-A', 1000, 'ef000000-0000-0000-0000-000000000202'::uuid) AS sub_earn_replay \gset
SELECT is(
  (:'sub_earn_replay'::jsonb)->>'id',
  (:'sub_earn_boundary'::jsonb)->>'id',
  'earn replay check runs before subscription check'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('SUBCODE-A', 1200, 'ef000000-0000-0000-0000-000000000202'::uuid) $$,
  'P0001', 'request_id_conflict',
  'earn conflict check runs before subscription check'
);

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT public.get_subscription('sub-shop-a') AS sub_expired_sub \gset
SELECT is((:'sub_expired_sub'::jsonb)->>'status', 'expired', 'owner subscription status is expired');
SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_expired \gset
SELECT is((:'sub_admin_expired'::jsonb)->>'status', 'expired', 'admin list reports expired status');

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT public.get_my_card('sub-shop-a') AS sub_student_card \gset
SELECT ok(
  (:'sub_student_card'::jsonb)->>'balance' = '20',
  'student card view keeps working when expired'
);
SELECT public.get_my_cards() AS sub_student_cards \gset
SELECT ok(
  EXISTS (
    SELECT 1 FROM jsonb_array_elements(:'sub_student_cards'::jsonb) e
    WHERE e->>'shop_slug' = 'sub-shop-a' AND (e->>'balance')::int = 20
  ),
  'student cards list keeps working when expired'
);
SELECT public.create_redeem_token('sub-shop-a') AS sub_token \gset
SELECT (:'sub_token'::jsonb)->>'redeem_token' AS sub_token_val \gset
SELECT ok(length(:'sub_token_val') > 0, 'student redeem token keeps working when expired');

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT public.lookup_card('SUBCODE-A') AS sub_lookup \gset
SELECT is((:'sub_lookup'::jsonb)->>'balance', '20', 'lookup_card keeps working when expired');
SELECT public.lookup_redeem_token(:'sub_token_val') AS sub_lookup_token \gset
SELECT ok(
  (:'sub_lookup_token'::jsonb)->>'name' = 'Sub Student',
  'lookup_redeem_token keeps working when expired'
);
SELECT public.redeem_reward(
  :'sub_token_val',
  'ee000000-0000-0000-0000-000000000001'::uuid,
  'ef000000-0000-0000-0000-000000000204'::uuid
) AS sub_redeem \gset
SELECT is((:'sub_redeem'::jsonb)->>'points', '-10', 'redeem_reward keeps working when expired');
SELECT public.reverse_transaction(((:'sub_redeem'::jsonb)->>'id')::uuid) AS sub_reversal \gset
SELECT ok(
  (:'sub_reversal'::jsonb)->>'type' = 'reversal'
  AND (:'sub_reversal'::jsonb)->>'points' = '10',
  'reverse_transaction keeps working when expired'
);

SET LOCAL request.jwt.claims = '{"sub":"aa000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT public.admin_record_payment(
  'bb000000-0000-0000-0000-000000000001'::uuid, 1, 6000, 'Renouvellement', 'ef000000-0000-0000-0000-000000000103'::uuid
) AS sub_pay_renewal \gset
SELECT ok(
  ((:'sub_pay_renewal'::jsonb)->>'period_before')::timestamptz = :'sub_expired_paid'::timestamptz
  AND ((:'sub_pay_renewal'::jsonb)->>'period_after')::timestamptz = now() + interval '1 month',
  'payment on expired shop extends from now()'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_id' = 'bb000000-0000-0000-0000-000000000001') AS sub_admin_renewed \gset
SELECT is((:'sub_admin_renewed'::jsonb)->>'status', 'active', 'renewed shop becomes active');

RESET ROLE;
SELECT throws_ok(
  $$ INSERT INTO public.subscription_payments (shop_id, months, amount_da, request_id, recorded_by, period_before, period_after) VALUES ('bb000000-0000-0000-0000-000000000001', 0, 1000, 'ef000000-0000-0000-0000-000000000301', 'aa000000-0000-0000-0000-000000000001', now(), now() + interval '1 month') $$,
  '23514', 'new row for relation "subscription_payments" violates check constraint "subscription_payments_months_check"',
  'subscription_payments enforces months > 0'
);
SELECT throws_ok(
  $$ INSERT INTO public.subscription_payments (shop_id, months, amount_da, request_id, recorded_by, period_before, period_after) VALUES ('bb000000-0000-0000-0000-000000000001', 1, 0, 'ef000000-0000-0000-0000-000000000302', 'aa000000-0000-0000-0000-000000000001', now(), now() + interval '1 month') $$,
  '23514', 'new row for relation "subscription_payments" violates check constraint "subscription_payments_amount_da_check"',
  'subscription_payments enforces amount_da > 0'
);

SELECT * FROM finish();
ROLLBACK;

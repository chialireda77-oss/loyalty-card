INSERT INTO auth.users (id, email) VALUES
  ('77777777-7777-7777-7777-777777777777', 'owner-conc@test.local'),
  ('13131313-1313-1313-1313-131313131313', 'student-conc@test.local');
INSERT INTO public.shops (id, name, slug, da_per_point, max_order_da) VALUES
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'Shop Conc', 'shop-conc', 100, 5000);
INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('eccccccc-cccc-cccc-cccc-cccccccccccc', '77777777-7777-7777-7777-777777777777', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'owner', true);
INSERT INTO public.cards (id, shop_id, user_id, name, card_code) VALUES
  ('c11c11c1-cccc-cccc-cccc-cccccccccccc', 'cccccccc-cccc-cccc-cccc-cccccccccccc', '13131313-1313-1313-1313-131313131313', 'Conc Student', 'CODE-C1');
INSERT INTO public.rewards (id, shop_id, name, cost, active) VALUES
  ('d11c11c1-cccc-cccc-cccc-cccccccccccc', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Conc Fries', 50, true);
INSERT INTO public.point_transactions (id, shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES
  ('f11c11c1-cccc-cccc-cccc-cccccccccccc', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'c11c11c1-cccc-cccc-cccc-cccccccccccc', 'earn', 50, 5000, 'eccccccc-cccc-cccc-cccc-cccccccccccc', 'f1111111-1111-1111-1111-111111111111');
INSERT INTO public.redeem_tokens (token, card_id, expires_at) VALUES
  ('conc-redeem-token-0001', 'c11c11c1-cccc-cccc-cccc-cccccccccccc', now() + interval '5 minutes');

BEGIN;
CREATE EXTENSION IF NOT EXISTS dblink;
SELECT plan(269);

INSERT INTO auth.users (id, email) VALUES
  ('11111111-1111-1111-1111-111111111111', 'owner-a@test.local'),
  ('22222222-2222-2222-2222-222222222222', 'cashier-a@test.local'),
  ('33333333-3333-3333-3333-333333333333', 'owner-b@test.local'),
  ('44444444-4444-4444-4444-444444444444', 'cashier-b@test.local'),
  ('55555555-5555-5555-5555-555555555555', 'inactive-a@test.local'),
  ('66666666-6666-6666-6666-666666666666', 'cashier-a2@test.local'),
  ('88888888-8888-8888-8888-888888888888', 'student-1@test.local'),
  ('99999999-9999-9999-9999-999999999999', 'student-2@test.local'),
  ('12121212-1212-1212-1212-121212121212', 'student-4@test.local'),
  ('14141414-1414-1414-1414-141414141414', 'student-new@test.local'),
  ('15151515-1515-1515-1515-151515151515', 'student-b1@test.local'),
  ('16161616-1616-1616-1616-161616161616', 'student-b2@test.local'),
  ('17171717-1717-1717-1717-171717171717', 'new-cashier@test.local'),
  ('18181818-1818-1818-1818-181818181818', 'student-b3@test.local'),
  ('19191919-1919-1919-1919-191919191919', 'inactive-owner@test.local'),
  ('20202020-2020-2020-2020-202020202020', 'unconfirmed@test.local');

UPDATE auth.users
SET email_confirmed_at = now()
WHERE id <> '20202020-2020-2020-2020-202020202020';

INSERT INTO auth.identities (provider_id, user_id, identity_data, provider)
SELECT 'google-' || id::text, id,
       jsonb_build_object('sub', 'google-' || id::text, 'email', email),
       'google'
FROM auth.users
WHERE id IN (
  '11111111-1111-1111-1111-111111111111',
  '22222222-2222-2222-2222-222222222222',
  '33333333-3333-3333-3333-333333333333',
  '44444444-4444-4444-4444-444444444444',
  '55555555-5555-5555-5555-555555555555',
  '66666666-6666-6666-6666-666666666666',
  '88888888-8888-8888-8888-888888888888',
  '99999999-9999-9999-9999-999999999999',
  '12121212-1212-1212-1212-121212121212',
  '14141414-1414-1414-1414-141414141414',
  '15151515-1515-1515-1515-151515151515',
  '16161616-1616-1616-1616-161616161616',
  '17171717-1717-1717-1717-171717171717',
  '18181818-1818-1818-1818-181818181818',
  '19191919-1919-1919-1919-191919191919',
  '20202020-2020-2020-2020-202020202020'
);

INSERT INTO public.shops (id, name, slug, da_per_point, max_order_da, min_earn_interval_minutes) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Shop A', 'shop-a', 100, 5000, 0);
INSERT INTO public.shops (id, name, slug, da_per_point, max_order_da) VALUES
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Shop B', 'shop-b', 200, 3000);

INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('e0000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'owner', true),
  ('e0000000-0000-0000-0000-000000000002', '22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'cashier', true),
  ('e0000000-0000-0000-0000-000000000003', '55555555-5555-5555-5555-555555555555', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'cashier', false),
  ('e0000000-0000-0000-0000-000000000004', '66666666-6666-6666-6666-666666666666', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'cashier', true),
  ('e0000000-0000-0000-0000-000000000005', '33333333-3333-3333-3333-333333333333', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'owner', true),
  ('e0000000-0000-0000-0000-000000000006', '44444444-4444-4444-4444-444444444444', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'cashier', true),
  ('e0000000-0000-0000-0000-000000000007', '19191919-1919-1919-1919-191919191919', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'owner', false);

INSERT INTO public.cards (id, shop_id, user_id, name, card_code) VALUES
  ('c0000000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '88888888-8888-8888-8888-888888888888', 'Student A', 'CODE-A1'),
  ('c0000000-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '99999999-9999-9999-9999-999999999999', 'Student A2', 'CODE-A2'),
  ('c0000000-0000-0000-0000-000000000004', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '12121212-1212-1212-1212-121212121212', 'Student A4', 'CODE-A4'),
  ('c0000000-0000-0000-0000-000000000006', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '15151515-1515-1515-1515-151515151515', 'Student B', 'CODE-B1'),
  ('c0000000-0000-0000-0000-000000000007', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '16161616-1616-1616-1616-161616161616', 'Student B2', 'CODE-B2'),
  ('c0000000-0000-0000-0000-000000000008', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Cashier Card', 'CODE-STAFF'),
  ('c0000000-0000-0000-0000-000000000009', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '18181818-1818-1818-1818-181818181818', 'Student B3', 'CODE-B3');

INSERT INTO public.rewards (id, shop_id, name, cost, active) VALUES
  ('d0000000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Fries', 30, true),
  ('d0000000-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Burger', 100, true),
  ('d0000000-0000-0000-0000-000000000003', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Secret Menu', 10, false),
  ('d0000000-0000-0000-0000-000000000004', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Drink B', 10, true);

SELECT is(
  (SELECT min_earn_interval_minutes FROM public.shops WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  60,
  'min_earn_interval_minutes defaults to 60'
);
SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'cards'
      AND column_name IN ('phone', 'access_token')
  ),
  'phone and access_token columns removed from cards'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, user_id, name, card_code) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', NULL, 'No User', 'NOUSER') $$,
  '23502', 'null value in column "user_id" of relation "cards" violates not-null constraint',
  'cards.user_id is required'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.redeem_tokens'::regclass)
  AND NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'redeem_tokens'
  ),
  'redeem_tokens has RLS enabled and no policies'
);

SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '{}';

SELECT throws_ok(
  $$ SELECT public.register_card('shop-a', 'Anon') $$,
  '42501', 'permission denied for function register_card',
  'anon cannot execute register_card'
);
SELECT throws_ok(
  $$ SELECT public.get_my_card('shop-a') $$,
  '42501', 'permission denied for function get_my_card',
  'anon cannot execute get_my_card'
);
SELECT throws_ok(
  $$ SELECT public.create_redeem_token('shop-a') $$,
  '42501', 'permission denied for function create_redeem_token',
  'anon cannot execute create_redeem_token'
);
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'permission denied for function lookup_card',
  'anon cannot execute lookup_card'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, '10000000-0000-0000-0000-000000000100') $$,
  '42501', 'permission denied for function earn_points',
  'anon cannot execute earn_points'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('token', 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000101') $$,
  '42501', 'permission denied for function redeem_reward',
  'anon cannot execute redeem_reward'
);
SELECT throws_ok(
  $$ SELECT public.reverse_transaction('f0000000-0000-0000-0000-000000000003'::uuid) $$,
  '42501', 'permission denied for function reverse_transaction',
  'anon cannot execute reverse_transaction'
);
SELECT throws_ok(
  $$ SELECT public.lookup_redeem_token('token') $$,
  '42501', 'permission denied for function lookup_redeem_token',
  'anon cannot execute lookup_redeem_token'
);
SELECT throws_ok(
  $$ SELECT public.list_staff('shop-a') $$,
  '42501', 'permission denied for function list_staff',
  'anon cannot execute list_staff'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', 'new-cashier@test.local') $$,
  '42501', 'permission denied for function add_cashier',
  'anon cannot execute add_cashier'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000004'::uuid, false) $$,
  '42501', 'permission denied for function set_staff_active',
  'anon cannot execute set_staff_active'
);
SELECT public.get_shop('shop-a') AS anon_shop \gset
SELECT ok((:'anon_shop'::jsonb) = '{"name":"Shop A"}'::jsonb, 'anon get_shop returns only shop name');
SELECT throws_ok(
  $$ SELECT public.get_shop('missing-shop') $$,
  'P0002', 'shop_not_found',
  'get_shop rejects unknown shop'
);
SELECT throws_ok(
  $$ SELECT * FROM public.cards $$,
  '42501', 'permission denied for table cards',
  'anon cannot read cards directly'
);
SELECT throws_ok(
  $$ SELECT * FROM public.redeem_tokens $$,
  '42501', 'permission denied for table redeem_tokens',
  'anon cannot read redeem_tokens directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, user_id, name, card_code) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '14141414-1414-1414-1414-141414141414', 'H', 'HACK') $$,
  '42501', 'permission denied for table cards',
  'anon cannot insert cards directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000102') $$,
  '42501', 'permission denied for table point_transactions',
  'anon cannot insert transactions directly'
);

RESET ROLE;
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"88888888-8888-8888-8888-888888888888","role":"authenticated"}';

SELECT public.register_card('shop-a', 'Ignored Name') AS s1_reg \gset
SELECT ok(
  (:'s1_reg'::jsonb)->>'card_code' = 'CODE-A1'
  AND (:'s1_reg'::jsonb)->>'name' = 'Student A',
  'student register returns existing card unchanged'
);
SELECT public.get_my_card('shop-a') AS s1_card_initial \gset
SELECT is((:'s1_card_initial'::jsonb)->>'card_code', 'CODE-A1', 'get_my_card returns own card_code');
SELECT is((:'s1_card_initial'::jsonb)->>'name', 'Student A', 'get_my_card returns own card name');
SELECT is((:'s1_card_initial'::jsonb)->>'shop_name', 'Shop A', 'get_my_card returns shop name');
SELECT is((:'s1_card_initial'::jsonb)->>'balance', '0', 'get_my_card returns own starting balance');
SELECT is(jsonb_array_length((:'s1_card_initial'::jsonb)->'rewards'), 2, 'get_my_card returns active rewards');
SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements((:'s1_card_initial'::jsonb)->'rewards') e
    WHERE e->>'name' = 'Secret Menu'
  ),
  'get_my_card hides inactive rewards'
);
SELECT is(jsonb_array_length((:'s1_card_initial'::jsonb)->'transactions'), 0, 'get_my_card returns recent transactions');
SELECT ok((:'s1_card_initial'::jsonb)::text !~* 'staff', 'get_my_card contains no staff data');
SELECT throws_ok(
  $$ SELECT public.get_my_card('shop-b') $$,
  'P0002', 'card_not_found',
  'student without card in shop gets card_not_found'
);
SELECT throws_ok(
  $$ SELECT public.create_redeem_token('shop-b') $$,
  'P0002', 'card_not_found',
  'student cannot create token for shop without card'
);
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'not_authorized',
  'student cannot call lookup_card'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, '10000000-0000-0000-0000-000000000103') $$,
  '42501', 'not_authorized',
  'student cannot call earn_points'
);
SELECT is((SELECT count(*)::int FROM public.shops), 0, 'student reads no shops directly');
SELECT is((SELECT count(*)::int FROM public.staff), 0, 'student reads no staff rows directly');
SELECT is((SELECT count(*)::int FROM public.cards), 0, 'student reads no cards directly');
SELECT is((SELECT count(*)::int FROM public.rewards), 0, 'student reads no rewards directly');
SELECT is((SELECT count(*)::int FROM public.point_transactions), 0, 'student reads no transactions directly');
SELECT throws_ok(
  $$ SELECT * FROM public.redeem_tokens $$,
  '42501', 'permission denied for table redeem_tokens',
  'student cannot read redeem_tokens directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, user_id, name, card_code) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '88888888-8888-8888-8888-888888888888', 'H', 'HACK') $$,
  '42501', 'permission denied for table cards',
  'student cannot insert cards directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000104') $$,
  '42501', 'permission denied for table point_transactions',
  'student cannot insert transactions directly'
);
SELECT throws_ok(
  $$ SELECT public.list_staff('shop-a') $$,
  '42501', 'not_authorized',
  'student cannot list staff'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', 'new-cashier@test.local') $$,
  '42501', 'not_authorized',
  'student cannot add cashier'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000004'::uuid, false) $$,
  '42501', 'not_authorized',
  'student cannot change staff active'
);
SELECT public.get_shop('shop-b') AS student_shop \gset
SELECT ok((:'student_shop'::jsonb) = '{"name":"Shop B"}'::jsonb, 'authenticated get_shop returns only shop name');

SELECT public.create_redeem_token('shop-a') AS s1_token0 \gset
SELECT ok(
  length((:'s1_token0'::jsonb)->>'redeem_token') > 0
  AND (:'s1_token0'::jsonb)->>'expires_at' IS NOT NULL,
  'student create_redeem_token returns token and expiry'
);
SELECT is(
  extract(epoch from ((:'s1_token0'::jsonb)->>'expires_at')::timestamptz - now())::int,
  300,
  'redeem token expires in 5 minutes'
);
SELECT (:'s1_token0'::jsonb)->>'redeem_token' AS s1_token0_val \gset
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_token0_val'),
  '42501', 'not_authorized',
  'student cannot lookup redeem token'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000105') $$, :'s1_token0_val'),
  '42501', 'not_authorized',
  'student cannot redeem rewards without staff membership'
);

SET LOCAL request.jwt.claims = '{"sub":"99999999-9999-9999-9999-999999999999","role":"authenticated"}';
SELECT public.register_card('shop-a', 'Different') AS s2_reg \gset
SELECT ok(
  (:'s2_reg'::jsonb)->>'card_code' = 'CODE-A2'
  AND (:'s2_reg'::jsonb)->>'name' = 'Student A2',
  'second student register returns second student card'
);
SELECT public.get_my_card('shop-a') AS s2_card \gset
SELECT ok(
  (:'s2_card'::jsonb)->>'card_code' = 'CODE-A2'
  AND (:'s2_card'::jsonb)->>'name' = 'Student A2'
  AND (:'s2_card'::jsonb)->>'balance' = '0',
  'second student get_my_card returns only own card'
);
SELECT public.create_redeem_token('shop-a') AS s2_token \gset
SELECT ok(length((:'s2_token'::jsonb)->>'redeem_token') > 0, 'second student can create own redeem token');
SELECT (:'s2_token'::jsonb)->>'redeem_token' AS s2_token_val \gset

SET LOCAL request.jwt.claims = '{"sub":"14141414-1414-1414-1414-141414141414","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.register_card('shop-a', '') $$,
  '22023', 'invalid_name',
  'empty student name rejected'
);
SELECT throws_ok(
  $$ SELECT public.register_card('shop-a', '   ') $$,
  '22023', 'invalid_name',
  'blank student name rejected'
);
SELECT throws_ok(
  $$ SELECT public.register_card('shop-a', repeat('a', 61)) $$,
  '22023', 'invalid_name',
  '61 character student name rejected'
);
SELECT throws_ok(
  $$ SELECT public.register_card('missing-shop', 'New Student') $$,
  'P0002', 'shop_not_found',
  'registration for unknown shop rejected'
);
SELECT public.register_card('shop-a', 'New Student') AS new_reg \gset
SELECT ok(
  length((:'new_reg'::jsonb)->>'card_code') > 0
  AND (:'new_reg'::jsonb)->>'name' = 'New Student',
  'new student can create card with valid name'
);
SELECT (:'new_reg'::jsonb)->>'card_code' AS new_card_code \gset
SELECT public.register_card('shop-a', 'Renamed Student') AS new_reg_again \gset
SELECT ok(
  (:'new_reg_again'::jsonb)->>'card_code' = :'new_card_code'
  AND (:'new_reg_again'::jsonb)->>'name' = 'New Student',
  'repeat register returns existing card without renaming'
);
SELECT public.get_my_card('shop-a') AS new_card \gset
SELECT ok(
  (:'new_card'::jsonb)->>'card_code' = :'new_card_code'
  AND (:'new_card'::jsonb)->>'name' = 'New Student',
  'new student get_my_card returns newly created card'
);

SET LOCAL request.jwt.claims = '{}';
SELECT throws_ok(
  $$ SELECT public.register_card('shop-a', 'No User') $$,
  '42501', 'not_authorized',
  'register_card requires auth.uid()'
);
SELECT throws_ok(
  $$ SELECT public.get_my_card('shop-a') $$,
  '42501', 'not_authorized',
  'get_my_card requires auth.uid()'
);
SELECT throws_ok(
  $$ SELECT public.create_redeem_token('shop-a') $$,
  '42501', 'not_authorized',
  'create_redeem_token requires auth.uid()'
);

SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.lookup_card('CODE-A1') AS lookup_a1 \gset
SELECT is((:'lookup_a1'::jsonb)->>'name', 'Student A', 'cashier can look up own shop card name');
SELECT is((:'lookup_a1'::jsonb)->>'balance', '0', 'cashier sees starting balance');
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-STAFF', 1000, '10000000-0000-0000-0000-000000000126') $$,
  'P0001', 'own_card',
  'staff cannot earn on own card'
);
SELECT public.create_redeem_token('shop-a') AS staff_card_token \gset
SELECT (:'staff_card_token'::jsonb)->>'redeem_token' AS staff_card_token_val \gset
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000127') $$, :'staff_card_token_val'),
  'P0001', 'own_card',
  'staff cannot redeem on own card'
);
SELECT throws_ok(
  $$ SELECT public.list_staff('shop-a') $$,
  '42501', 'not_authorized',
  'cashier cannot list staff'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', 'new-cashier@test.local') $$,
  '42501', 'not_authorized',
  'cashier cannot add cashier'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000004'::uuid, false) $$,
  '42501', 'not_authorized',
  'cashier cannot change staff active'
);

SELECT public.earn_points('CODE-A1', 1500, '10000000-0000-0000-0000-000000000001') AS ea_earn_1 \gset
SELECT ok(
  (:'ea_earn_1'::jsonb)->>'type' = 'earn'
  AND (:'ea_earn_1'::jsonb)->>'points' = '15'
  AND (:'ea_earn_1'::jsonb)->>'amount_da' = '1500',
  'earn_points computes floor(amount / da_per_point)'
);
SELECT (:'ea_earn_1'::jsonb)->>'id' AS ea_earn_1_id \gset
SELECT public.earn_points('CODE-A1', 1599, '10000000-0000-0000-0000-000000000002') AS ea_earn_floor \gset
SELECT is((:'ea_earn_floor'::jsonb)->>'points', '15', 'earn_points floors fractional points');
SELECT is(public.lookup_card('CODE-A1')->>'balance', '30', 'earn_points credits balance');

SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 0, '10000000-0000-0000-0000-000000000110') $$,
  '22023', 'invalid_amount',
  'zero amount rejected'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', -100, '10000000-0000-0000-0000-000000000111') $$,
  '22023', 'invalid_amount',
  'negative amount rejected'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 5001, '10000000-0000-0000-0000-000000000112') $$,
  '22023', 'amount_exceeds_max_order',
  'amount above max_order_da rejected'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-B1', 1000, '10000000-0000-0000-0000-000000000113') $$,
  '42501', 'not_authorized',
  'cashier cannot earn on another shop card'
);
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-B1') $$,
  '42501', 'not_authorized',
  'cashier cannot look up another shop card'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, 'reversal:abc') $$,
  '22P02', 'invalid input syntax for type uuid: "reversal:abc"',
  'earn_points request_id must be a UUID'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, NULL) $$,
  '22023', 'invalid_request_id',
  'earn_points rejects null request_id'
);

SET LOCAL request.jwt.claims = '{"sub":"88888888-8888-8888-8888-888888888888","role":"authenticated"}';
SELECT public.get_my_card('shop-a') AS s1_card_after_earn \gset
SELECT is((:'s1_card_after_earn'::jsonb)->>'balance', '30', 'student sees updated balance');
SELECT is((:'s1_card_after_earn'::jsonb)->>'card_code', 'CODE-A1', 'student view includes own card_code');
SELECT is(jsonb_array_length((:'s1_card_after_earn'::jsonb)->'transactions'), 2, 'student view shows recent transactions');
SELECT ok((:'s1_card_after_earn'::jsonb)::text !~* 'staff', 'student view still has no staff data');
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000114') $$, :'s1_token0_val'),
  '42501', 'not_authorized',
  'student cannot redeem even with own valid token'
);
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, :'ea_earn_1_id'),
  '42501', 'not_authorized',
  'student cannot reverse transactions'
);

SELECT public.create_redeem_token('shop-a') AS s1_tok1 \gset
SELECT (:'s1_tok1'::jsonb)->>'redeem_token' AS s1_tok1_val \gset
SELECT public.create_redeem_token('shop-a') AS s1_tok2 \gset
SELECT ok(
  (:'s1_tok2'::jsonb)->>'redeem_token' <> :'s1_tok1_val',
  'new redeem token replaces old token'
);
SELECT (:'s1_tok2'::jsonb)->>'redeem_token' AS s1_tok2_val \gset

SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000115') $$, :'s1_tok1_val'),
  'P0002', 'invalid_redeem_token',
  'old redeem token is cancelled by new token'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000004', '10000000-0000-0000-0000-000000000116') $$, :'s1_tok2_val'),
  'P0002', 'reward_not_found',
  'redeem rejects reward from another shop'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000117') $$, :'s1_tok2_val'),
  'P0001', 'reward_inactive',
  'redeem rejects inactive reward'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000118') $$, :'s1_tok2_val'),
  'P0001', 'insufficient_balance',
  'redeem rejects insufficient balance'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000119') $$,
  'P0002', 'invalid_redeem_token',
  'card_code alone cannot redeem'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', 'reversal:abc') $$, :'s1_tok2_val'),
  '22P02', 'invalid input syntax for type uuid: "reversal:abc"',
  'redeem_reward request_id must be a UUID'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', NULL) $$, :'s1_tok2_val'),
  '22023', 'invalid_request_id',
  'redeem_reward rejects null request_id'
);

SET LOCAL request.jwt.claims = '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000004', '10000000-0000-0000-0000-000000000120') $$, :'s2_token_val'),
  '42501', 'not_authorized',
  'other shop cashier cannot redeem with wrong-shop token'
);

SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.redeem_reward(:'s1_tok2_val', 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000004') AS redeem_1 \gset
SELECT ok(
  (:'redeem_1'::jsonb)->>'type' = 'redeem'
  AND (:'redeem_1'::jsonb)->>'points' = '-30',
  'redeem subtracts reward cost with valid token'
);
SELECT is(public.lookup_card('CODE-A1')->>'balance', '0', 'redeem lowers balance to zero');
SELECT public.redeem_reward(:'s1_tok2_val', 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000004') AS redeem_1_replay \gset
SELECT is(:'redeem_1_replay'::jsonb, :'redeem_1'::jsonb, 'valid replay of redeem works with used token');
SELECT is(public.lookup_card('CODE-A1')->>'balance', '0', 'replayed redeem subtracts nothing');
SELECT is((SELECT count(*)::int FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000004'), 1, 'replayed redeem stores one row');
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000004') $$, :'s1_tok2_val'),
  'P0001', 'request_id_conflict',
  'reused redeem request_id with different reward conflicts'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000004') $$, :'s2_token_val'),
  'P0001', 'request_id_conflict',
  'reused redeem request_id on different card conflicts'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000005') $$, :'s1_tok2_val'),
  'P0001', 'redeem_token_used',
  'used redeem token rejected for new request'
);

SET LOCAL request.jwt.claims = '{"sub":"88888888-8888-8888-8888-888888888888","role":"authenticated"}';
SELECT public.create_redeem_token('shop-a') AS s1_tok3 \gset
SELECT (:'s1_tok3'::jsonb)->>'redeem_token' AS s1_tok3_val \gset
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.redeem_reward(:'s1_tok2_val', 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000004') AS redeem_1_retry_after_qr \gset
SELECT is(:'redeem_1_retry_after_qr'::jsonb, :'redeem_1'::jsonb, 'redeem retry returns original after new QR created');
SELECT is(public.lookup_card('CODE-A1')->>'balance', '0', 'retry after new QR subtracts nothing');
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000130') $$, :'s1_tok2_val'),
  'P0001', 'redeem_token_used',
  'old used token remains unusable for new redemption after new QR'
);
RESET ROLE;
SELECT is(
  (SELECT count(*)::int FROM public.redeem_tokens WHERE card_id = 'c0000000-0000-0000-0000-000000000001'),
  4,
  'old redeem tokens are preserved for retries'
);
SELECT is(
  (SELECT count(*)::int FROM public.redeem_tokens WHERE card_id = 'c0000000-0000-0000-0000-000000000001' AND used_at IS NULL AND cancelled_at IS NULL),
  1,
  'only one active redeem token per card'
);
UPDATE public.redeem_tokens
SET expires_at = now() - interval '1 second'
WHERE token = :'s1_tok3_val';
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000006') $$, :'s1_tok3_val'),
  'P0001', 'redeem_token_expired',
  'expired redeem token rejected'
);
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok3_val'),
  'P0001', 'redeem_token_expired',
  'lookup_redeem_token rejects expired token'
);

SELECT public.earn_points('CODE-A2', 1000, '10000000-0000-0000-0000-000000000003') AS idem_earn_1 \gset
SELECT public.earn_points('CODE-A2', 1000, '10000000-0000-0000-0000-000000000003') AS idem_earn_2 \gset
SELECT is(:'idem_earn_2'::jsonb, :'idem_earn_1'::jsonb, 'repeated earn request_id returns original result');
SELECT is(public.lookup_card('CODE-A2')->>'balance', '10', 'repeated earn request_id adds nothing');
SELECT is((SELECT count(*)::int FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000003'), 1, 'repeated earn request_id stores one row');
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A2', 1500, '10000000-0000-0000-0000-000000000003') $$,
  'P0001', 'request_id_conflict',
  'reused earn request_id with different amount conflicts'
);
SELECT is(public.lookup_card('CODE-A2')->>'balance', '10', 'conflicting earn replay adds nothing');
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, '10000000-0000-0000-0000-000000000003') $$,
  'P0001', 'request_id_conflict',
  'reused earn request_id on different card conflicts'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000003') $$, :'s2_token_val'),
  'P0001', 'request_id_conflict',
  'reused request_id across earn and redeem conflicts'
);

SET LOCAL request.jwt.claims = '{"sub":"66666666-6666-6666-6666-666666666666","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, :'ea_earn_1_id'),
  '42501', 'not_own_transaction',
  'cashier cannot reverse another cashier transaction'
);

SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000003')) AS cashier_reverse_own \gset
SELECT ok(
  (:'cashier_reverse_own'::jsonb)->>'type' = 'reversal'
  AND (:'cashier_reverse_own'::jsonb)->>'points' = '-10',
  'cashier can reverse own recent earn'
);
SELECT is(public.lookup_card('CODE-A2')->>'balance', '0', 'cashier reversal restores balance');

RESET ROLE;
INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id, created_at) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000002', 'earn', 10, 1000, 'e0000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-00000000000e', now() - interval '11 minutes');
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-00000000000e')) $$,
  'P0001', 'reversal_window_expired',
  'cashier cannot reverse own transaction older than 10 minutes'
);
SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-00000000000e')) AS owner_reverse_old \gset
SELECT is((:'owner_reverse_old'::jsonb)->>'points', '-10', 'owner can reverse any time');
SELECT is(public.lookup_card('CODE-A2')->>'balance', '0', 'owner reversal of old earn restores balance');

SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000004')) AS owner_reverse_redeem \gset
SELECT is((:'owner_reverse_redeem'::jsonb)->>'points', '30', 'owner reversal of redeem returns points');
SELECT is(public.lookup_card('CODE-A1')->>'balance', '30', 'owner reversal of redeem restores balance');
SELECT throws_ok(
  $$ SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000004')) $$,
  'P0001', 'already_reversed',
  'transaction cannot be reversed twice'
);
SELECT throws_ok(
  $$ SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE reverses_id = (SELECT id FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000004'))) $$,
  'P0001', 'cannot_reverse_reversal',
  'reversal of a reversal rejected'
);

SET LOCAL request.jwt.claims = '{"sub":"88888888-8888-8888-8888-888888888888","role":"authenticated"}';
SELECT public.create_redeem_token('shop-a') AS s1_tok4 \gset
SELECT (:'s1_tok4'::jsonb)->>'redeem_token' AS s1_tok4_val \gset
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok4_val'),
  '42501', 'not_authorized',
  'student cannot lookup redeem token later'
);
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.lookup_redeem_token(:'s1_tok4_val') AS lookup_tok4 \gset
SELECT is((:'lookup_tok4'::jsonb)->>'name', 'Student A', 'lookup_redeem_token returns card name');
SELECT is((:'lookup_tok4'::jsonb)->>'balance', '30', 'lookup_redeem_token returns balance');
SELECT is(jsonb_array_length((:'lookup_tok4'::jsonb)->'rewards'), 2, 'lookup_redeem_token returns active rewards');
SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements((:'lookup_tok4'::jsonb)->'rewards') e
    WHERE e->>'name' = 'Secret Menu'
  ),
  'lookup_redeem_token hides inactive rewards'
);
SELECT ok(
  ((:'lookup_tok4'::jsonb) - 'name' - 'balance' - 'rewards') = '{}'::jsonb,
  'lookup_redeem_token returns only name, balance, rewards'
);
SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT public.lookup_redeem_token(:'s1_tok4_val') AS lookup_tok4_owner \gset
SELECT is(:'lookup_tok4_owner'::jsonb, :'lookup_tok4'::jsonb, 'owner can lookup redeem token');
SET LOCAL request.jwt.claims = '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok4_val'),
  '42501', 'not_authorized',
  'other shop cashier cannot lookup redeem token'
);
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.redeem_reward(:'s1_tok4_val', 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000040') AS redeem_after_lookup \gset
SELECT ok(
  (:'redeem_after_lookup'::jsonb)->>'type' = 'redeem'
  AND (:'redeem_after_lookup'::jsonb)->>'points' = '-30',
  'redeem works after lookup_redeem_token'
);
SELECT is(public.lookup_card('CODE-A1')->>'balance', '0', 'lookup_redeem_token did not consume token');
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok4_val'),
  'P0001', 'redeem_token_used',
  'lookup_redeem_token rejects used token'
);
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok2_val'),
  'P0001', 'redeem_token_used',
  'lookup_redeem_token rejects old used token'
);
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok1_val'),
  'P0002', 'invalid_redeem_token',
  'lookup_redeem_token rejects cancelled token'
);
SELECT throws_ok(
  $$ SELECT public.lookup_redeem_token('no-such-token') $$,
  'P0002', 'invalid_redeem_token',
  'lookup_redeem_token rejects unknown token'
);
SELECT throws_ok(
  $$ SELECT public.lookup_redeem_token('') $$,
  'P0002', 'invalid_redeem_token',
  'lookup_redeem_token rejects empty token'
);

SET LOCAL request.jwt.claims = '{"sub":"12121212-1212-1212-1212-121212121212","role":"authenticated"}';
SELECT public.create_redeem_token('shop-a') AS s4_token \gset
SELECT (:'s4_token'::jsonb)->>'redeem_token' AS s4_token_val \gset
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.earn_points('CODE-A4', 5000, '10000000-0000-0000-0000-000000000007') AS ea4_earn \gset
SELECT public.redeem_reward(:'s4_token_val', 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000008') AS ea4_redeem \gset
SELECT is(public.lookup_card('CODE-A4')->>'balance', '20', 'card A4 has 20 points before negative reversal');
SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000007')) $$,
  'P0001', 'would_go_negative',
  'reversal that would make balance negative rejected'
);
SELECT is(public.lookup_card('CODE-A4')->>'balance', '20', 'balance unchanged after rejected reversal');

SET LOCAL request.jwt.claims = '{"sub":"55555555-5555-5555-5555-555555555555","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'not_authorized',
  'inactive staff cannot look up cards'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, '10000000-0000-0000-0000-000000000121') $$,
  '42501', 'not_authorized',
  'inactive staff cannot earn points'
);
SELECT throws_ok(
  format($$ SELECT public.redeem_reward(%L, 'd0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000122') $$, :'s1_tok3_val'),
  '42501', 'not_authorized',
  'inactive staff cannot redeem rewards'
);
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok4_val'),
  '42501', 'not_authorized',
  'inactive staff cannot lookup redeem token'
);
SELECT throws_ok(
  $$ SELECT public.list_staff('shop-a') $$,
  '42501', 'not_authorized',
  'inactive staff cannot list staff'
);

SET LOCAL request.jwt.claims = '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';
SELECT public.lookup_card('CODE-B1') AS lookup_b1 \gset
SELECT is((:'lookup_b1'::jsonb)->>'name', 'Student B', 'other shop cashier can look up own card');
SELECT is((:'lookup_b1'::jsonb)->>'balance', '0', 'other shop cashier sees own starting balance');
SELECT public.earn_points('CODE-B1', 1000, '10000000-0000-0000-0000-000000000009') AS b1_earn_1 \gset
SELECT ok(
  (:'b1_earn_1'::jsonb)->>'type' = 'earn'
  AND (:'b1_earn_1'::jsonb)->>'points' = '5',
  'shop B earn computes points with its rate'
);
SELECT (:'b1_earn_1'::jsonb)->>'id' AS b1_earn_1_id \gset
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-B1', 1000, '10000000-0000-0000-0000-00000000000a') $$,
  'P0001', 'earn_too_soon',
  'second earn within default interval rejected'
);
SELECT public.earn_points('CODE-B1', 1000, '10000000-0000-0000-0000-000000000009') AS b1_earn_1_replay \gset
SELECT is(:'b1_earn_1_replay'::jsonb, :'b1_earn_1'::jsonb, 'earn replay checked before interval');
SELECT is(public.lookup_card('CODE-B1')->>'balance', '5', 'earn replay within interval adds nothing');
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-B1', 1200, '10000000-0000-0000-0000-000000000009') $$,
  'P0001', 'request_id_conflict',
  'earn replay during interval still checks request_id match'
);
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'not_authorized',
  'other shop cashier cannot look up card'
);
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok4_val'),
  '42501', 'not_authorized',
  'other shop cashier cannot lookup redeem token'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, '10000000-0000-0000-0000-000000000123') $$,
  '42501', 'not_authorized',
  'other shop cashier cannot earn points'
);
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, :'ea_earn_1_id'),
  '42501', 'not_authorized',
  'other shop cashier cannot reverse transaction'
);
WITH u AS (
  UPDATE public.shops SET min_earn_interval_minutes = 5
  WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'cashier cannot update min_earn_interval_minutes');
SELECT is(
  (SELECT min_earn_interval_minutes FROM public.shops WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  60,
  'cashier update left min_earn_interval_minutes unchanged'
);

SET LOCAL request.jwt.claims = '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'not_authorized',
  'other shop owner cannot look up card'
);
SELECT throws_ok(
  format($$ SELECT public.lookup_redeem_token(%L) $$, :'s1_tok4_val'),
  '42501', 'not_authorized',
  'other shop owner cannot lookup redeem token'
);
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, :'ea_earn_1_id'),
  '42501', 'not_authorized',
  'other shop owner cannot reverse transaction'
);
WITH u AS (
  UPDATE public.shops SET min_earn_interval_minutes = 0
  WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 1, 'owner can update min_earn_interval_minutes');
SELECT is(
  (SELECT min_earn_interval_minutes FROM public.shops WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  0,
  'owner update sets min_earn_interval_minutes to zero'
);
SELECT throws_ok(
  $$ UPDATE public.shops SET min_earn_interval_minutes = -1 WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb' $$,
  '23514', 'new row for relation "shops" violates check constraint "shops_min_earn_interval_minutes_check"',
  'owner cannot set negative min_earn_interval_minutes'
);
SELECT is(
  (SELECT min_earn_interval_minutes FROM public.shops WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  0,
  'negative interval update left value unchanged'
);

SET LOCAL request.jwt.claims = '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';
SELECT public.earn_points('CODE-B1', 1000, '10000000-0000-0000-0000-00000000000b') AS b1_earn_2 \gset
SELECT ok((:'b1_earn_2'::jsonb)->>'points' = '5', 'second earn allowed when interval is zero');
SELECT is(public.lookup_card('CODE-B1')->>'balance', '10', 'second earn credited when interval is zero');
SET LOCAL request.jwt.claims = '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';
WITH u AS (
  UPDATE public.shops SET min_earn_interval_minutes = 60
  WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 1, 'owner can restore min_earn_interval_minutes');
SELECT is(
  (SELECT min_earn_interval_minutes FROM public.shops WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  60,
  'min_earn_interval_minutes restored to 60'
);

SET LOCAL request.jwt.claims = '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';
SELECT public.earn_points('CODE-B2', 1000, '10000000-0000-0000-0000-00000000000c') AS b2_earn_1 \gset
SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-00000000000c')) AS b2_reverse_own \gset
SELECT is((:'b2_reverse_own'::jsonb)->>'points', '-5', 'cashier can reverse own B2 earn');
SELECT is(public.lookup_card('CODE-B2')->>'balance', '0', 'B2 balance returns to zero after reversal');
SELECT public.earn_points('CODE-B2', 1000, '10000000-0000-0000-0000-00000000000d') AS b2_earn_2 \gset
SELECT ok((:'b2_earn_2'::jsonb)->>'points' = '5', 'reversed earn does not block new earn');
SELECT is(public.lookup_card('CODE-B2')->>'balance', '5', 'new earn after reversal credited');
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-B3', 199, '10000000-0000-0000-0000-000000000131') $$,
  '22023', 'amount_too_small',
  'zero-point earn rejected'
);
SELECT is(
  (SELECT count(*)::int FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000131'),
  0,
  'zero-point earn records nothing'
);
SELECT is(public.lookup_card('CODE-B3')->>'balance', '0', 'zero-point earn leaves balance unchanged');
SELECT public.earn_points('CODE-B3', 200, '10000000-0000-0000-0000-000000000132') AS b3_earn \gset
SELECT ok((:'b3_earn'::jsonb)->>'points' = '1', 'earn succeeds immediately after rejected zero-point attempt');

SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-B1') $$,
  '42501', 'not_authorized',
  'owner cannot look up another shop card'
);
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, :'b1_earn_1_id'),
  '42501', 'not_authorized',
  'owner cannot reverse another shop transaction'
);

SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT is((SELECT count(*)::int FROM public.cards WHERE shop_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'), 5, 'staff can read own shop cards safely');
SELECT is((SELECT count(*)::int FROM public.cards WHERE shop_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'), 0, 'RLS hides other shop cards');
SELECT throws_ok(
  $$ SELECT user_id FROM public.cards WHERE card_code = 'CODE-A1' $$,
  '42501', 'permission denied for table cards',
  'cashier cannot read cards.user_id'
);
SELECT is((SELECT count(*)::int FROM public.staff), 1, 'staff sees only own staff row');
SELECT throws_ok(
  $$ SELECT * FROM public.redeem_tokens $$,
  '42501', 'permission denied for table redeem_tokens',
  'cashier cannot read redeem_tokens directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000124') $$,
  '42501', 'permission denied for table point_transactions',
  'cashier cannot insert transactions directly'
);
SELECT throws_ok(
  $$ UPDATE public.point_transactions SET points = 999 WHERE request_id = '10000000-0000-0000-0000-000000000001' $$,
  '42501', 'permission denied for table point_transactions',
  'cashier cannot update transactions directly'
);
SELECT throws_ok(
  $$ DELETE FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000001' $$,
  '42501', 'permission denied for table point_transactions',
  'cashier cannot delete transactions directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, user_id, name, card_code) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '88888888-8888-8888-8888-888888888888', 'H', 'HACK') $$,
  '42501', 'permission denied for table cards',
  'cashier cannot insert cards directly'
);
SELECT throws_ok(
  $$ UPDATE public.cards SET name = 'Hacked' WHERE card_code = 'CODE-A1' $$,
  '42501', 'permission denied for table cards',
  'cashier cannot update cards directly'
);
SELECT throws_ok(
  $$ DELETE FROM public.cards WHERE card_code = 'CODE-A1' $$,
  '42501', 'permission denied for table cards',
  'cashier cannot delete cards directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.staff (user_id, shop_id, role) VALUES ('66666666-6666-6666-6666-666666666666', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'owner') $$,
  '42501', 'permission denied for table staff',
  'cashier cannot insert staff directly'
);
WITH u AS (
  UPDATE public.shops SET max_order_da = 9999
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'cashier cannot change shop settings');
SELECT throws_ok(
  $$ INSERT INTO public.rewards (shop_id, name, cost) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Hacked', 10) $$,
  '42501', 'new row violates row-level security policy for table "rewards"',
  'cashier cannot add rewards'
);
WITH u AS (
  UPDATE public.rewards SET name = 'Hacked'
  WHERE id = 'd0000000-0000-0000-0000-000000000001'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'cashier cannot update rewards');
SELECT throws_ok(
  $$ DELETE FROM public.rewards WHERE id = 'd0000000-0000-0000-0000-000000000001' $$,
  '42501', 'permission denied for table rewards',
  'cashier cannot delete rewards'
);
SELECT is((SELECT name::text FROM public.rewards WHERE id = 'd0000000-0000-0000-0000-000000000001'), 'Fries', 'reward unchanged after cashier attempts');

SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT user_id FROM public.cards WHERE card_code = 'CODE-A1' $$,
  '42501', 'permission denied for table cards',
  'owner cannot read cards.user_id'
);
SELECT throws_ok(
  $$ SELECT * FROM public.redeem_tokens $$,
  '42501', 'permission denied for table redeem_tokens',
  'owner cannot read redeem_tokens directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000125') $$,
  '42501', 'permission denied for table point_transactions',
  'owner cannot insert transactions directly'
);
SELECT throws_ok(
  $$ UPDATE public.point_transactions SET points = 0 WHERE request_id = '10000000-0000-0000-0000-000000000001' $$,
  '42501', 'permission denied for table point_transactions',
  'owner cannot update transactions directly'
);
SELECT throws_ok(
  $$ DELETE FROM public.point_transactions WHERE request_id = '10000000-0000-0000-0000-000000000001' $$,
  '42501', 'permission denied for table point_transactions',
  'owner cannot delete transactions directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, user_id, name, card_code) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '88888888-8888-8888-8888-888888888888', 'H', 'HACK2') $$,
  '42501', 'permission denied for table cards',
  'owner cannot insert cards directly'
);
SELECT throws_ok(
  $$ UPDATE public.cards SET name = 'Hacked' WHERE card_code = 'CODE-A1' $$,
  '42501', 'permission denied for table cards',
  'owner cannot update cards directly'
);
SELECT throws_ok(
  $$ DELETE FROM public.cards WHERE card_code = 'CODE-A1' $$,
  '42501', 'permission denied for table cards',
  'owner cannot delete cards directly'
);
WITH u AS (
  UPDATE public.shops SET max_order_da = 4500
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 1, 'owner can update own shop settings');
SELECT throws_ok(
  $$ UPDATE public.shops SET slug = 'new-slug' WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' $$,
  '42501', 'permission denied for table shops',
  'owner cannot update shop slug'
);
SELECT is(
  (SELECT slug::text FROM public.shops WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  'shop-a',
  'shop slug unchanged after denied update'
);
WITH u AS (
  UPDATE public.shops SET max_order_da = 1234
  WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'owner cannot update another shop settings');
WITH u AS (
  UPDATE public.shops SET name = repeat('a', 60)
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 1, 'shop name accepts 60 characters');
SELECT throws_ok(
  $$ UPDATE public.shops SET name = repeat('a', 61) WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' $$,
  '23514', 'new row for relation "shops" violates check constraint "shops_name_check"',
  'shop name must be at most 60 characters'
);
SELECT throws_ok(
  $$ UPDATE public.shops SET name = '' WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' $$,
  '23514', 'new row for relation "shops" violates check constraint "shops_name_check"',
  'shop name must be at least 1 character'
);
SELECT throws_ok(
  $$ INSERT INTO public.rewards (shop_id, name, cost, active) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', repeat('a', 61), 10, true) $$,
  '23514', 'new row for relation "rewards" violates check constraint "rewards_name_check"',
  'reward name must be at most 60 characters'
);
SELECT throws_ok(
  $$ UPDATE public.rewards SET name = '' WHERE id = 'd0000000-0000-0000-0000-000000000001' $$,
  '23514', 'new row for relation "rewards" violates check constraint "rewards_name_check"',
  'reward name must be at least 1 character'
);
WITH u AS (
  UPDATE public.rewards SET name = repeat('b', 60)
  WHERE id = 'd0000000-0000-0000-0000-000000000001'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 1, 'reward name accepts 60 characters');
INSERT INTO public.rewards (shop_id, name, cost, active)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Owner Special', 25, true)
RETURNING id AS owner_reward_id \gset
SELECT ok(length(:'owner_reward_id') > 0, 'owner can add reward');
WITH u AS (
  UPDATE public.rewards SET cost = 30
  WHERE id = :'owner_reward_id'::uuid
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 1, 'owner can update reward');
WITH u AS (
  UPDATE public.rewards SET active = false
  WHERE id = :'owner_reward_id'::uuid
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 1, 'owner can deactivate reward');
SELECT throws_ok(
  format($$ DELETE FROM public.rewards WHERE id = %L::uuid $$, :'owner_reward_id'),
  '42501', 'permission denied for table rewards',
  'owner cannot delete rewards'
);
SELECT is((SELECT count(*)::int FROM public.rewards WHERE id = :'owner_reward_id'::uuid), 1, 'deactivated reward still exists');
SELECT public.list_staff('shop-a') AS staff_list_initial \gset
SELECT is(jsonb_array_length(:'staff_list_initial'::jsonb), 5, 'owner lists all shop staff');
SELECT ok(
  EXISTS (
    SELECT 1 FROM jsonb_array_elements(:'staff_list_initial'::jsonb) e
    WHERE e->>'email' = 'owner-a@test.local' AND e->>'role' = 'owner'
  ),
  'list_staff includes owner'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', '') $$,
  '22023', 'invalid_email',
  'add_cashier rejects empty email'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', 'nobody@test.local') $$,
  'P0002', 'user_not_found',
  'add_cashier requires an existing signed-in user'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', 'unconfirmed@test.local') $$,
  'P0002', 'user_not_found',
  'add_cashier ignores unconfirmed users'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', 'owner-a@test.local') $$,
  'P0001', 'already_staff',
  'add_cashier cannot create an existing owner'
);
SELECT public.add_cashier('shop-a', 'NEW-CASHIER@test.local') AS added_cashier \gset
SELECT ok(
  (:'added_cashier'::jsonb)->>'role' = 'cashier'
  AND (:'added_cashier'::jsonb)->>'active' = 'true'
  AND (:'added_cashier'::jsonb)->>'email' = 'new-cashier@test.local'
  AND (:'added_cashier'::jsonb)->>'user_id' = '17171717-1717-1717-1717-171717171717',
  'owner adds existing auth user as cashier'
);
SELECT (:'added_cashier'::jsonb)->>'id' AS new_staff_id \gset
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', 'new-cashier@test.local') $$,
  'P0001', 'already_staff',
  'adding the same cashier twice is rejected'
);
SELECT public.list_staff('shop-a') AS staff_list_after_add \gset
SELECT is(jsonb_array_length(:'staff_list_after_add'::jsonb), 6, 'list_staff includes added cashier');
SELECT ok(
  EXISTS (
    SELECT 1 FROM jsonb_array_elements(:'staff_list_after_add'::jsonb) e
    WHERE e->>'email' = 'new-cashier@test.local'
      AND e->>'role' = 'cashier'
      AND (e->>'active')::boolean
  ),
  'list_staff shows new active cashier'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000001'::uuid, false) $$,
  'P0001', 'cannot_deactivate_owner',
  'owner cannot deactivate owners'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000007'::uuid, true) $$,
  'P0001', 'cannot_change_owner',
  'owner cannot reactivate or modify owners'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000011'::uuid, true) $$,
  'P0002', 'staff_not_found',
  'set_staff_active rejects unknown staff'
);
SET LOCAL request.jwt.claims = '{"sub":"17171717-1717-1717-1717-171717171717","role":"authenticated"}';
SELECT is(public.lookup_card('CODE-A1')->>'name', 'Student A', 'new cashier can look up cards');
SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT public.set_staff_active(:'new_staff_id'::uuid, false) AS deactivated_staff \gset
SELECT ok(
  (:'deactivated_staff'::jsonb)->>'active' = 'false'
  AND (:'deactivated_staff'::jsonb)->>'role' = 'cashier',
  'owner deactivates cashier'
);
SET LOCAL request.jwt.claims = '{"sub":"17171717-1717-1717-1717-171717171717","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'not_authorized',
  'deactivated cashier cannot look up cards'
);
SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT public.set_staff_active(:'new_staff_id'::uuid, true) AS reactivated_staff \gset
SELECT is((:'reactivated_staff'::jsonb)->>'active', 'true', 'owner reactivates cashier');
SET LOCAL request.jwt.claims = '{"sub":"17171717-1717-1717-1717-171717171717","role":"authenticated"}';
SELECT is(public.lookup_card('CODE-A1')->>'name', 'Student A', 'reactivated cashier can look up cards');
SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.list_staff('shop-b') $$,
  '42501', 'not_authorized',
  'owner cannot list another shop staff'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-b', 'new-cashier@test.local') $$,
  '42501', 'not_authorized',
  'owner cannot add cashier to another shop'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000006'::uuid, false) $$,
  '42501', 'not_authorized',
  'owner cannot deactivate another shop cashier'
);
SET LOCAL request.jwt.claims = '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';
SELECT public.list_staff('shop-b') AS staff_list_b \gset
SELECT is(jsonb_array_length(:'staff_list_b'::jsonb), 2, 'owner B can list own staff');
SELECT throws_ok(
  $$ SELECT public.list_staff('shop-a') $$,
  '42501', 'not_authorized',
  'owner B cannot list other shop staff'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-a', 'new-cashier@test.local') $$,
  '42501', 'not_authorized',
  'owner B cannot add cashier to other shop'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000002'::uuid, false) $$,
  '42501', 'not_authorized',
  'owner B cannot deactivate other shop cashier'
);
SET LOCAL request.jwt.claims = '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.list_staff('shop-b') $$,
  '42501', 'not_authorized',
  'cashier B cannot list staff'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('shop-b', 'new-cashier@test.local') $$,
  '42501', 'not_authorized',
  'cashier B cannot add cashier'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('e0000000-0000-0000-0000-000000000006'::uuid, false) $$,
  '42501', 'not_authorized',
  'cashier B cannot change staff active'
);

RESET ROLE;
SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rewards' AND cmd = 'DELETE'
  ),
  'rewards has no delete policy'
);
SELECT is((SELECT max_order_da FROM public.shops WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'), 4500, 'cashier could not modify shop setting');
SELECT is((SELECT count(*)::int FROM public.cards WHERE shop_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' AND user_id = '14141414-1414-1414-1414-141414141414'), 1, 'student has exactly one card per shop');
SELECT is((SELECT count(*)::int FROM public.rewards WHERE id = 'd0000000-0000-0000-0000-000000000004'), 1, 'other shop reward still exists');
SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM (
      SELECT card_id, sum(points) AS balance
      FROM public.point_transactions
      GROUP BY card_id
    ) b
    WHERE b.balance < 0
  ),
  'no card has a negative balance'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000006', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000002', '30000000-0000-0000-0000-000000000001') $$,
  '23503', 'insert or update on table "point_transactions" violates foreign key constraint "point_transactions_card_shop_fk"',
  'transaction card must belong to same shop'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, reward_id, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'redeem', -10, 'd0000000-0000-0000-0000-000000000004', 'e0000000-0000-0000-0000-000000000002', '30000000-0000-0000-0000-000000000002') $$,
  '23503', 'insert or update on table "point_transactions" violates foreign key constraint "point_transactions_reward_shop_fk"',
  'transaction reward must belong to same shop'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000006', '30000000-0000-0000-0000-000000000003') $$,
  '23503', 'insert or update on table "point_transactions" violates foreign key constraint "point_transactions_staff_shop_fk"',
  'transaction staff must belong to same shop'
);
SELECT throws_ok(
  $$ DELETE FROM public.cards WHERE id = 'c0000000-0000-0000-0000-000000000007' $$,
  '23503', 'update or delete on table "cards" violates foreign key constraint "point_transactions_card_shop_fk" on table "point_transactions"',
  'deleting card with history is blocked'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000002', 'reversal:abc') $$,
  '23514', 'new row for relation "point_transactions" violates check constraint "point_transactions_request_id_check"',
  'callers cannot store reversal request_id values'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, user_id, name, card_code) VALUES ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '14141414-1414-1414-1414-141414141414', repeat('a', 61), 'HACKNAME') $$,
  '23514', 'new row for relation "cards" violates check constraint "cards_name_check"',
  'card name length constraint enforced in database'
);

SELECT dblink_connect('conc1', format('host=%s port=5432 dbname=postgres user=postgres password=postgres sslmode=disable', host(inet_server_addr()))) AS conc_setup \gset
SELECT dblink_connect('conc2', format('host=%s port=5432 dbname=postgres user=postgres password=postgres sslmode=disable', host(inet_server_addr()))) AS conc_setup \gset
SELECT dblink_exec('conc1', $$ SET request.jwt.claims = '{"sub":"77777777-7777-7777-7777-777777777777","role":"authenticated"}' $$) AS conc_setup \gset
SELECT dblink_exec('conc1', $$ SET ROLE authenticated $$) AS conc_setup \gset
SELECT dblink_exec('conc2', $$ SET request.jwt.claims = '{"sub":"77777777-7777-7777-7777-777777777777","role":"authenticated"}' $$) AS conc_setup \gset
SELECT dblink_exec('conc2', $$ SET ROLE authenticated $$) AS conc_setup \gset
SELECT dblink_exec('conc1', $$ BEGIN $$) AS conc_setup \gset
SELECT dblink_exec('conc2', $$ BEGIN $$) AS conc_setup \gset

SELECT res AS conc_first
FROM dblink('conc1', $$ SELECT public.redeem_reward('conc-redeem-token-0001', 'd11c11c1-cccc-cccc-cccc-cccccccccccc', '20000000-0000-0000-0000-000000000001') $$) AS t(res jsonb) \gset
SELECT is((:'conc_first'::jsonb)->>'points', '-50', 'first concurrent redemption succeeds');

SELECT is(
  dblink_send_query('conc2', $$ SELECT public.redeem_reward('conc-redeem-token-0001', 'd11c11c1-cccc-cccc-cccc-cccccccccccc', '20000000-0000-0000-0000-000000000002') $$),
  1,
  'second concurrent redemption started in separate session'
);
SELECT pg_sleep(0.3);
SELECT is(dblink_is_busy('conc2'), 1, 'second redemption blocks on card row lock');

SELECT dblink_exec('conc1', $$ COMMIT $$) AS conc_setup \gset
SELECT throws_ok(
  $$ SELECT * FROM dblink_get_result('conc2') AS t(res jsonb) $$,
  'P0001', 'redeem_token_used',
  'second concurrent redemption fails after first commits'
);
SELECT count(*) AS conc_drain FROM dblink_get_result('conc2') AS t(res jsonb) \gset
SELECT dblink_exec('conc2', $$ ROLLBACK $$) AS conc_setup \gset
SELECT is(
  (SELECT coalesce(sum(points), 0)::int FROM public.point_transactions WHERE card_id = 'c11c11c1-cccc-cccc-cccc-cccccccccccc'),
  0,
  'concurrent redemptions leave non-negative balance'
);
SELECT is(
  (SELECT count(*)::int FROM public.point_transactions WHERE card_id = 'c11c11c1-cccc-cccc-cccc-cccccccccccc' AND type = 'redeem'),
  1,
  'only one concurrent redemption recorded'
);
SELECT dblink_disconnect('conc1') AS conc_setup \gset
SELECT dblink_disconnect('conc2') AS conc_setup \gset

SELECT * FROM finish();
ROLLBACK;

DELETE FROM public.point_transactions WHERE shop_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM public.redeem_tokens WHERE card_id = 'c11c11c1-cccc-cccc-cccc-cccccccccccc';
DELETE FROM public.rewards WHERE shop_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM public.cards WHERE shop_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM public.staff WHERE shop_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM public.shops WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM auth.users WHERE id IN ('77777777-7777-7777-7777-777777777777', '13131313-1313-1313-1313-131313131313');

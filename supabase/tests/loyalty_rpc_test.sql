INSERT INTO auth.users (id, email) VALUES
  ('77777777-7777-7777-7777-777777777777', 'owner-conc@test.local');
INSERT INTO public.shops (id, name, slug, da_per_point, max_order_da) VALUES
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'Shop Conc', 'shop-conc', 100, 5000);
INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('eccccccc-cccc-cccc-cccc-cccccccccccc', '77777777-7777-7777-7777-777777777777', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'owner', true);
INSERT INTO public.cards (id, shop_id, name, phone, card_code, access_token) VALUES
  ('c11c11c1-cccc-cccc-cccc-cccccccccccc', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Conc Student', '0555777777', 'CODE-C1', 'token-c1-secret');
INSERT INTO public.rewards (id, shop_id, name, cost, active) VALUES
  ('d11c11c1-cccc-cccc-cccc-cccccccccccc', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Conc Fries', 50, true);
INSERT INTO public.point_transactions (id, shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES
  ('f11c11c1-cccc-cccc-cccc-cccccccccccc', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'c11c11c1-cccc-cccc-cccc-cccccccccccc', 'earn', 50, 5000, 'eccccccc-cccc-cccc-cccc-cccccccccccc', 'conc-fixture-earn');

BEGIN;
CREATE EXTENSION IF NOT EXISTS dblink;
SELECT plan(109);

INSERT INTO auth.users (id, email) VALUES
  ('11111111-1111-1111-1111-111111111111', 'owner-a@test.local'),
  ('22222222-2222-2222-2222-222222222222', 'cashier-a@test.local'),
  ('33333333-3333-3333-3333-333333333333', 'owner-b@test.local'),
  ('44444444-4444-4444-4444-444444444444', 'cashier-b@test.local'),
  ('55555555-5555-5555-5555-555555555555', 'inactive-a@test.local'),
  ('66666666-6666-6666-6666-666666666666', 'cashier-a2@test.local');

INSERT INTO public.shops (id, name, slug, da_per_point, max_order_da) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Shop A', 'shop-a', 100, 5000),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Shop B', 'shop-b', 200, 3000);

INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('e0000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'owner', true),
  ('e0000000-0000-0000-0000-000000000002', '22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'cashier', true),
  ('e0000000-0000-0000-0000-000000000003', '55555555-5555-5555-5555-555555555555', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'cashier', false),
  ('e0000000-0000-0000-0000-000000000004', '66666666-6666-6666-6666-666666666666', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'cashier', true),
  ('e0000000-0000-0000-0000-000000000005', '33333333-3333-3333-3333-333333333333', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'owner', true),
  ('e0000000-0000-0000-0000-000000000006', '44444444-4444-4444-4444-444444444444', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'cashier', true);

INSERT INTO public.cards (id, shop_id, name, phone, card_code, access_token) VALUES
  ('c0000000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Student A', '0555000111', 'CODE-A1', 'token-a1-secret'),
  ('c0000000-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Student A2', '0555000112', 'CODE-A2', 'token-a2-secret'),
  ('c0000000-0000-0000-0000-000000000004', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Student A4', '0555000114', 'CODE-A4', 'token-a4-secret'),
  ('c0000000-0000-0000-0000-000000000006', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Student B', '0666000111', 'CODE-B1', 'token-b1-secret');

INSERT INTO public.rewards (id, shop_id, name, cost, active) VALUES
  ('d0000000-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Fries', 30, true),
  ('d0000000-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Burger', 100, true),
  ('d0000000-0000-0000-0000-000000000003', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Secret Menu', 10, false),
  ('d0000000-0000-0000-0000-000000000004', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Drink B', 10, true);
INSERT INTO public.point_transactions (id, shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES
  ('f0000000-0000-0000-0000-000000000002', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'c0000000-0000-0000-0000-000000000006', 'earn', 5, 1000, 'e0000000-0000-0000-0000-000000000006', 'b-earn-fixture');

SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '{}';

SELECT public.register_card('shop-a', 'Walk In', '0555123000') AS reg_a \gset
SELECT ok(
  (:'reg_a'::jsonb)->>'card_code' <> ''
  AND (:'reg_a'::jsonb)->>'access_token' <> ''
  AND (:'reg_a'::jsonb)->>'card_code' <> (:'reg_a'::jsonb)->>'access_token',
  'anon can register and receives separate card_code and access_token'
);
SELECT ok(
  public.register_card('shop-b', 'Walk In B', '0555123000') ?& array['card_code', 'access_token'],
  'phone number is unique per shop'
);
SELECT throws_ok(
  $$ SELECT public.register_card('shop-a', 'Dup', '0555123000') $$,
  '23505', 'already_registered',
  'duplicate phone in same shop rejected'
);
SELECT throws_ok(
  $$ SELECT public.register_card('shop-a', 'Dup', '0555000111') $$,
  '23505', 'already_registered',
  'existing fixture phone rejected without returning card'
);
SELECT throws_ok(
  $$ SELECT public.register_card('missing-shop', 'X', '0555000999') $$,
  'P0002', 'shop_not_found',
  'registration for unknown shop rejected'
);
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'permission denied for function lookup_card',
  'anon cannot call lookup_card'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, 'anon-earn') $$,
  '42501', 'permission denied for function earn_points',
  'anon cannot call earn_points'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000001', '0111', 'anon-redeem') $$,
  '42501', 'permission denied for function redeem_reward',
  'anon cannot call redeem_reward'
);
SELECT throws_ok(
  $$ SELECT public.reverse_transaction('f11c11c1-cccc-cccc-cccc-cccccccccccc') $$,
  '42501', 'permission denied for function reverse_transaction',
  'anon cannot call reverse_transaction'
);
SELECT throws_ok(
  $$ SELECT * FROM public.cards $$,
  '42501', 'permission denied for table cards',
  'anon cannot read cards directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, name, phone, card_code, access_token) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'H', '1', 'HACK', 'HACK') $$,
  '42501', 'permission denied for table cards',
  'anon cannot insert cards directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000002', 'anon-direct') $$,
  '42501', 'permission denied for table point_transactions',
  'anon cannot insert transactions directly'
);
SELECT throws_ok(
  $$ SELECT public.get_my_card('wrong-token') $$,
  'P0002', 'card_not_found',
  'invalid access token rejected'
);

RESET ROLE;
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

SELECT public.lookup_card('CODE-A1') AS lookup_a1 \gset
SELECT is((:'lookup_a1'::jsonb)->>'name', 'Student A', 'cashier can look up own shop card name');
SELECT is((:'lookup_a1'::jsonb)->>'balance', '0', 'cashier sees starting balance');

SELECT public.earn_points('CODE-A1', 1500, 'ea-earn-1') AS ea_earn_1 \gset
SELECT ok(
  (:'ea_earn_1'::jsonb)->>'type' = 'earn'
  AND (:'ea_earn_1'::jsonb)->>'points' = '15'
  AND (:'ea_earn_1'::jsonb)->>'amount_da' = '1500',
  'earn_points computes floor(amount / da_per_point)'
);
SELECT (:'ea_earn_1'::jsonb)->>'id' AS ea_earn_1_id \gset
SELECT public.earn_points('CODE-A1', 1599, 'ea-earn-floor') AS ea_earn_floor \gset
SELECT is((:'ea_earn_floor'::jsonb)->>'points', '15', 'earn_points floors fractional points');
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 0, 'ea-zero') $$,
  '22023', 'invalid_amount',
  'zero amount rejected'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', -100, 'ea-negative') $$,
  '22023', 'invalid_amount',
  'negative amount rejected'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 5001, 'ea-over') $$,
  '22023', 'amount_exceeds_max_order',
  'amount above max_order_da rejected'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-B1', 1000, 'ea-cross') $$,
  '42501', 'not_authorized',
  'cashier cannot earn on another shop card'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-B1', 'd0000000-0000-0000-0000-000000000004', '0111', 'ea-cross-redeem') $$,
  '42501', 'not_authorized',
  'cashier cannot redeem on another shop card'
);
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-B1') $$,
  '42501', 'not_authorized',
  'cashier cannot look up another shop card directly'
);

SELECT public.earn_points('CODE-A2', 1000, 'idem-earn') AS idem_earn_1 \gset
SELECT public.earn_points('CODE-A2', 1000, 'idem-earn') AS idem_earn_2 \gset
SELECT is(:'idem_earn_2'::jsonb, :'idem_earn_1'::jsonb, 'repeated earn request_id returns original result');
SELECT is(public.lookup_card('CODE-A2')->>'balance', '10', 'repeated earn request_id adds nothing');
SELECT is((SELECT count(*)::int FROM public.point_transactions WHERE request_id = 'idem-earn'), 1, 'repeated earn request_id stores one row');

RESET ROLE;
SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '{}';

SELECT public.get_my_card('token-a1-secret') AS my_card \gset
SELECT is((:'my_card'::jsonb)->>'shop_name', 'Shop A', 'student card view returns shop name');
SELECT is((:'my_card'::jsonb)->>'balance', '30', 'student card view returns balance');
SELECT is(jsonb_array_length((:'my_card'::jsonb)->'rewards'), 2, 'student card view returns only active rewards');
SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements((:'my_card'::jsonb)->'rewards') e
    WHERE e->>'name' = 'Secret Menu'
  ),
  'inactive reward hidden from student card view'
);
SELECT is(jsonb_array_length((:'my_card'::jsonb)->'transactions'), 2, 'student card view returns recent transactions');
SELECT ok((:'my_card'::jsonb)::text !~* 'staff', 'student card view contains no staff data');
SELECT ok((:'my_card'::jsonb)::text !~ 'token-a1-secret', 'student card view does not leak access token');
SELECT throws_ok(
  $$ SELECT public.get_my_card('no-such-token') $$,
  'P0002', 'card_not_found',
  'get_my_card rejects unknown token'
);

RESET ROLE;
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000001', '9999', 'ea-redeem-wrong4') $$,
  '22023', 'wrong_phone_last4',
  'redeem rejects wrong phone last 4 digits'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000002', '0111', 'ea-redeem-insufficient') $$,
  'P0001', 'insufficient_balance',
  'redeem rejects insufficient balance'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000003', '0111', 'ea-redeem-inactive') $$,
  'P0001', 'reward_inactive',
  'redeem rejects inactive reward'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000004', '0111', 'ea-redeem-cross-reward') $$,
  'P0002', 'reward_not_found',
  'redeem rejects reward from another shop'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000001', '0111', '') $$,
  '22023', 'invalid_request_id',
  'redeem rejects empty request_id'
);

SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000001', '0111', 'ea-redeem-1') AS ea_redeem_1 \gset
SELECT ok(
  (:'ea_redeem_1'::jsonb)->>'type' = 'redeem'
  AND (:'ea_redeem_1'::jsonb)->>'points' = '-30',
  'redeem subtracts reward cost'
);
SELECT is(public.lookup_card('CODE-A1')->>'balance', '0', 'redeem lowers balance to zero');

SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000001', '0111', 'ea-redeem-1') AS ea_redeem_1_replay \gset
SELECT is(:'ea_redeem_1_replay'::jsonb, :'ea_redeem_1'::jsonb, 'repeated redeem request_id returns original result');
SELECT is(public.lookup_card('CODE-A1')->>'balance', '0', 'repeated redeem request_id subtracts nothing');
SELECT is((SELECT count(*)::int FROM public.point_transactions WHERE request_id = 'ea-redeem-1'), 1, 'repeated redeem request_id stores one row');

SET LOCAL request.jwt.claims = '{"sub":"66666666-6666-6666-6666-666666666666","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, :'ea_earn_1_id'),
  '42501', 'not_own_transaction',
  'cashier cannot reverse another cashier transaction'
);

SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = 'idem-earn')) AS cashier_reverse_own \gset
SELECT ok(
  (:'cashier_reverse_own'::jsonb)->>'type' = 'reversal'
  AND (:'cashier_reverse_own'::jsonb)->>'points' = '-10',
  'cashier can reverse own recent earn'
);
SELECT is(public.lookup_card('CODE-A2')->>'balance', '0', 'cashier reversal restores balance');

RESET ROLE;
INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id, created_at) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000002', 'earn', 10, 1000, 'e0000000-0000-0000-0000-000000000002', 'ea2-old-earn', now() - interval '11 minutes');
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, (SELECT id FROM public.point_transactions WHERE request_id = 'ea2-old-earn')),
  'P0001', 'reversal_window_expired',
  'cashier cannot reverse own transaction older than 10 minutes'
);

SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = 'ea2-old-earn')) AS owner_reverse_old \gset
SELECT is((:'owner_reverse_old'::jsonb)->>'points', '-10', 'owner can reverse any time');
SELECT is(public.lookup_card('CODE-A2')->>'balance', '0', 'owner reversal of old earn restores balance');

SELECT public.reverse_transaction((SELECT id FROM public.point_transactions WHERE request_id = 'ea-redeem-1')) AS owner_reverse_redeem \gset
SELECT is((:'owner_reverse_redeem'::jsonb)->>'points', '30', 'owner reversal of redeem returns points');
SELECT is(public.lookup_card('CODE-A1')->>'balance', '30', 'owner reversal of redeem restores balance');
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, (SELECT id FROM public.point_transactions WHERE request_id = 'ea-redeem-1')),
  'P0001', 'already_reversed',
  'transaction cannot be reversed twice'
);
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, (SELECT id FROM public.point_transactions WHERE reverses_id = (SELECT id FROM public.point_transactions WHERE request_id = 'ea-redeem-1'))),
  'P0001', 'cannot_reverse_reversal',
  'reversal of a reversal rejected'
);

SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT public.earn_points('CODE-A4', 5000, 'ea4-earn') AS ea4_earn \gset
SELECT public.redeem_reward('CODE-A4', 'd0000000-0000-0000-0000-000000000001', '0114', 'ea4-redeem') AS ea4_redeem \gset
SELECT is(public.lookup_card('CODE-A4')->>'balance', '20', 'card A4 has 20 points before negative reversal');

SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, (SELECT id FROM public.point_transactions WHERE request_id = 'ea4-earn')),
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
  $$ SELECT public.earn_points('CODE-A1', 1000, 'inactive-earn') $$,
  '42501', 'not_authorized',
  'inactive staff cannot earn points'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('CODE-A1', 'd0000000-0000-0000-0000-000000000001', '0111', 'inactive-redeem') $$,
  '42501', 'not_authorized',
  'inactive staff cannot redeem rewards'
);

SET LOCAL request.jwt.claims = '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';
SELECT public.lookup_card('CODE-B1') AS lookup_b1 \gset
SELECT is((:'lookup_b1'::jsonb)->>'name', 'Student B', 'other shop cashier can look up own card');
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'not_authorized',
  'other shop cashier cannot look up card'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('CODE-A1', 1000, 'cross-earn') $$,
  '42501', 'not_authorized',
  'other shop cashier cannot earn points'
);
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, :'ea_earn_1_id'),
  '42501', 'not_authorized',
  'other shop cashier cannot reverse transaction'
);

SET LOCAL request.jwt.claims = '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-A1') $$,
  '42501', 'not_authorized',
  'other shop owner cannot look up card'
);
SELECT throws_ok(
  format($$ SELECT public.reverse_transaction(%L::uuid) $$, :'ea_earn_1_id'),
  '42501', 'not_authorized',
  'other shop owner cannot reverse transaction'
);

SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.lookup_card('CODE-B1') $$,
  '42501', 'not_authorized',
  'owner cannot look up another shop card'
);
SELECT throws_ok(
  $$ SELECT public.reverse_transaction('f0000000-0000-0000-0000-000000000002'::uuid) $$,
  '42501', 'not_authorized',
  'owner cannot reverse another shop transaction'
);

SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
SELECT is((SELECT count(*)::int FROM public.cards WHERE card_code = 'CODE-A1'), 1, 'staff can read own shop card safe columns');
SELECT is((SELECT count(*)::int FROM public.cards WHERE shop_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'), 0, 'RLS hides other shop cards');
SELECT throws_ok(
  $$ SELECT access_token FROM public.cards WHERE card_code = 'CODE-A1' $$,
  '42501', 'permission denied for table cards',
  'cashier cannot read access_token column'
);
SELECT is((SELECT count(*)::int FROM public.staff), 1, 'staff sees only own staff row');
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000002', 'direct-insert') $$,
  '42501', 'permission denied for table point_transactions',
  'cashier cannot insert transactions directly'
);
SELECT throws_ok(
  $$ UPDATE public.point_transactions SET points = 999 WHERE request_id = 'ea-earn-1' $$,
  '42501', 'permission denied for table point_transactions',
  'cashier cannot update transactions directly'
);
SELECT throws_ok(
  $$ DELETE FROM public.point_transactions WHERE request_id = 'ea-earn-1' $$,
  '42501', 'permission denied for table point_transactions',
  'cashier cannot delete transactions directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, name, phone, card_code, access_token) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'H', '1', 'HACK', 'HACK') $$,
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
WITH d AS (
  DELETE FROM public.rewards
  WHERE id = 'd0000000-0000-0000-0000-000000000001'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM d), 0, 'cashier cannot delete rewards');
SELECT is((SELECT name::text FROM public.rewards WHERE id = 'd0000000-0000-0000-0000-000000000001'), 'Fries', 'reward unchanged after cashier attempts');

SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT access_token FROM public.cards WHERE card_code = 'CODE-A1' $$,
  '42501', 'permission denied for table cards',
  'owner cannot read access_token column'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000001', 'owner-direct-insert') $$,
  '42501', 'permission denied for table point_transactions',
  'owner cannot insert transactions directly'
);
SELECT throws_ok(
  $$ UPDATE public.point_transactions SET points = 0 WHERE request_id = 'ea-earn-1' $$,
  '42501', 'permission denied for table point_transactions',
  'owner cannot update transactions directly'
);
SELECT throws_ok(
  $$ DELETE FROM public.point_transactions WHERE request_id = 'ea-earn-1' $$,
  '42501', 'permission denied for table point_transactions',
  'owner cannot delete transactions directly'
);
SELECT throws_ok(
  $$ INSERT INTO public.cards (shop_id, name, phone, card_code, access_token) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'H', '1', 'HACK2', 'HACK2') $$,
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
WITH u AS (
  UPDATE public.shops SET max_order_da = 1234
  WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'owner cannot update another shop settings');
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
WITH d AS (
  DELETE FROM public.rewards
  WHERE id = :'owner_reward_id'::uuid
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM d), 1, 'owner can delete reward');

RESET ROLE;
SELECT is((SELECT max_order_da FROM public.shops WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'), 4500, 'cashier could not modify shop setting');
SELECT is((SELECT count(*)::int FROM public.rewards WHERE shop_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb' AND id = 'd0000000-0000-0000-0000-000000000004'), 1, 'other shop reward still exists');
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
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000006', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000002', 'fk-card') $$,
  '23503', 'insert or update on table "point_transactions" violates foreign key constraint "point_transactions_card_shop_fk"',
  'transaction card must belong to same shop'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, reward_id, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'redeem', -10, 'd0000000-0000-0000-0000-000000000004', 'e0000000-0000-0000-0000-000000000002', 'fk-reward') $$,
  '23503', 'insert or update on table "point_transactions" violates foreign key constraint "point_transactions_reward_shop_fk"',
  'transaction reward must belong to same shop'
);
SELECT throws_ok(
  $$ INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c0000000-0000-0000-0000-000000000001', 'earn', 1, 100, 'e0000000-0000-0000-0000-000000000006', 'fk-staff') $$,
  '23503', 'insert or update on table "point_transactions" violates foreign key constraint "point_transactions_staff_shop_fk"',
  'transaction staff must belong to same shop'
);
SELECT throws_ok(
  $$ DELETE FROM public.cards WHERE id = 'c0000000-0000-0000-0000-000000000001' $$,
  '23503', 'update or delete on table "cards" violates foreign key constraint "point_transactions_card_shop_fk" on table "point_transactions"',
  'deleting card with history is blocked'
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
FROM dblink('conc1', $$ SELECT public.redeem_reward('CODE-C1', 'd11c11c1-cccc-cccc-cccc-cccccccccccc', '7777', 'conc-req-1') $$) AS t(res jsonb) \gset
SELECT is((:'conc_first'::jsonb)->>'points', '-50', 'first concurrent redemption succeeds');

SELECT is(
  dblink_send_query('conc2', $$ SELECT public.redeem_reward('CODE-C1', 'd11c11c1-cccc-cccc-cccc-cccccccccccc', '7777', 'conc-req-2') $$),
  1,
  'second concurrent redemption started in separate session'
);
SELECT pg_sleep(0.3);
SELECT is(dblink_is_busy('conc2'), 1, 'second redemption blocks on card row lock');

SELECT dblink_exec('conc1', $$ COMMIT $$) AS conc_setup \gset
SELECT throws_ok(
  $$ SELECT * FROM dblink_get_result('conc2') AS t(res jsonb) $$,
  'P0001', 'insufficient_balance',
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
DELETE FROM public.rewards WHERE shop_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM public.cards WHERE shop_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM public.staff WHERE shop_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM public.shops WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
DELETE FROM auth.users WHERE id = '77777777-7777-7777-7777-777777777777';

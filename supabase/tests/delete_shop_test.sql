BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('af000000-0000-0000-0000-000000000001', 'admin-delete@test.local'),
  ('af000000-0000-0000-0000-000000000002', 'owner-delete@gmail.com'),
  ('af000000-0000-0000-0000-000000000003', 'cashier-delete@gmail.com'),
  ('af000000-0000-0000-0000-000000000004', 'student-delete@gmail.com'),
  ('af000000-0000-0000-0000-000000000005', 'second-delete@gmail.com');

UPDATE auth.users SET email_confirmed_at = now();

INSERT INTO auth.identities (provider_id, user_id, identity_data, provider)
SELECT 'google-' || id::text, id,
       jsonb_build_object('sub', 'google-' || id::text, 'email', email),
       'google'
FROM auth.users
WHERE id IN (
  'af000000-0000-0000-0000-000000000001',
  'af000000-0000-0000-0000-000000000002',
  'af000000-0000-0000-0000-000000000003',
  'af000000-0000-0000-0000-000000000004',
  'af000000-0000-0000-0000-000000000005'
);

INSERT INTO public.platform_admins (user_id) VALUES
  ('af000000-0000-0000-0000-000000000001');

INSERT INTO public.shops (
  id, name, slug, da_per_point, max_order_da, min_earn_interval_minutes,
  created_at, paid_until, trial_started_at
) VALUES
  (
    'bf000000-0000-0000-0000-000000000001', 'Delete Shop A', 'delete-shop-a',
    100, 5000, 0, now() - interval '10 days', now() + interval '10 days', now() - interval '10 days'
  ),
  (
    'bf000000-0000-0000-0000-000000000002', 'Keep Shop B', 'keep-shop-b',
    100, 5000, 0, now() - interval '10 days', now() + interval '10 days', now() - interval '10 days'
  );

INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('cf000000-0000-0000-0000-000000000001', 'af000000-0000-0000-0000-000000000002', 'bf000000-0000-0000-0000-000000000001', 'owner', true),
  ('cf000000-0000-0000-0000-000000000002', 'af000000-0000-0000-0000-000000000003', 'bf000000-0000-0000-0000-000000000001', 'cashier', true),
  ('cf000000-0000-0000-0000-000000000003', 'af000000-0000-0000-0000-000000000005', 'bf000000-0000-0000-0000-000000000002', 'owner', true);

INSERT INTO public.cards (id, shop_id, user_id, name, card_code) VALUES
  ('df000000-0000-0000-0000-000000000001', 'bf000000-0000-0000-0000-000000000001', 'af000000-0000-0000-0000-000000000004', 'Delete Student', 'DELCODE-A');

INSERT INTO public.rewards (id, shop_id, name, cost, active) VALUES
  ('ef000000-0000-0000-0000-000000000001', 'bf000000-0000-0000-0000-000000000001', 'Delete Reward', 10, true);

INSERT INTO public.point_transactions (
  id, shop_id, card_id, type, points, amount_da, staff_id, request_id
) VALUES (
  'ff000000-0000-0000-0000-000000000001',
  'bf000000-0000-0000-0000-000000000001',
  'df000000-0000-0000-0000-000000000001',
  'earn', 50, 5000, 'cf000000-0000-0000-0000-000000000002',
  '10000000-0000-0000-0000-000000000001'
);

INSERT INTO public.redeem_tokens (token, card_id, expires_at) VALUES
  ('delete-redeem-token-0001', 'df000000-0000-0000-0000-000000000001', now() + interval '5 minutes');

SELECT plan(60);

SELECT ok(
  EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shops'
      AND column_name = 'deleted_at' AND is_nullable = 'YES'
  ),
  'shops.deleted_at exists and is nullable'
);

SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '{}';

SELECT throws_ok(
  $$ SELECT public.admin_delete_shop('bf000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'permission denied for function admin_delete_shop',
  'anon cannot execute admin_delete_shop'
);
SELECT throws_ok(
  $$ SELECT public.admin_month_total() $$,
  '42501', 'permission denied for function admin_month_total',
  'anon cannot execute admin_month_total'
);
SELECT is(public.get_shop('delete-shop-a')->>'name', 'Delete Shop A', 'anon sees shop before deletion');
SELECT is(public.get_shop('keep-shop-b')->>'name', 'Keep Shop B', 'anon sees other shop');

RESET ROLE;
SET LOCAL ROLE authenticated;

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT is(
  (public.admin_month_total()->>'month_total_da')::int,
  0,
  'admin month total starts at zero'
);
SELECT public.admin_create_shop('Invite Delete', 1, 0) AS del_invite_shop \gset
SELECT (:'del_invite_shop'::jsonb)->>'shop_id' AS del_invite_shop_id \gset
SELECT (:'del_invite_shop'::jsonb)->>'invite_token' AS del_invite_token \gset
SELECT public.admin_record_payment(
  'bf000000-0000-0000-0000-000000000001'::uuid, 1, 5000, 'Avant suppression',
  '10000000-0000-0000-0000-000000000101'::uuid
) AS del_payment \gset
SELECT (:'del_payment'::jsonb)->>'id' AS del_payment_id \gset
SELECT public.admin_month_total() AS del_total_before \gset
SELECT is(
  (:'del_total_before'::jsonb->>'month_total_da')::int,
  5000,
  'month total includes payment before deletion'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.admin_list_shops()) e
    WHERE e->>'shop_id' = 'bf000000-0000-0000-0000-000000000001'
  )
  AND EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.admin_list_shops()) e
    WHERE e->>'shop_id' = :'del_invite_shop_id'
  ),
  'admin list includes shop and pending invite before deletion'
);

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT is(
  public.get_subscription('delete-shop-a')->>'status',
  'active',
  'owner sees subscription before deletion'
);
SELECT throws_ok(
  $$ SELECT public.admin_delete_shop('bf000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'not_authorized',
  'owner cannot delete shop'
);
SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT is(public.lookup_card('DELCODE-A')->>'balance', '50', 'cashier can look up card before deletion');
SELECT throws_ok(
  $$ SELECT public.admin_delete_shop('bf000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'not_authorized',
  'cashier cannot delete shop'
);
SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT is(
  public.get_my_card('delete-shop-a')->>'balance',
  '50',
  'student view works before deletion'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.get_my_cards()) e
    WHERE e->>'shop_slug' = 'delete-shop-a'
  ),
  'student cards include shop before deletion'
);
SELECT throws_ok(
  $$ SELECT public.admin_delete_shop('bf000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'not_authorized',
  'student cannot delete shop'
);
SELECT throws_ok(
  $$ SELECT public.admin_month_total() $$,
  '42501', 'not_authorized',
  'student cannot read admin month total'
);
SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000005","role":"authenticated"}';
SELECT is(
  public.get_claim_invite(:'del_invite_token')->>'shop_name',
  'Invite Delete',
  'invite preview works before deletion'
);
SELECT is(public.get_shop('delete-shop-a')->>'name', 'Delete Shop A', 'shop still reachable after refused deletes');

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_delete_shop('bf000000-0000-0000-0000-000000000099'::uuid) $$,
  'P0002', 'shop_not_found',
  'admin_delete_shop rejects unknown shop'
);
SELECT public.admin_delete_shop('bf000000-0000-0000-0000-000000000001'::uuid) AS del_shop_a \gset
SELECT ok(
  (:'del_shop_a'::jsonb)->>'deleted_at' IS NOT NULL,
  'admin_delete_shop soft deletes shop'
);
SELECT public.admin_delete_shop((:'del_invite_shop_id')::uuid) AS del_shop_invite \gset
SELECT ok(
  (:'del_shop_invite'::jsonb)->>'deleted_at' IS NOT NULL,
  'admin_delete_shop soft deletes pending invite shop'
);
SELECT public.admin_delete_shop('bf000000-0000-0000-0000-000000000001'::uuid) AS del_shop_a_again \gset
SELECT is(
  (:'del_shop_a_again'::jsonb)->>'deleted_at',
  (:'del_shop_a'::jsonb)->>'deleted_at',
  'deleting a shop again is idempotent'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.admin_list_shops()) e
    WHERE e->>'shop_id' IN ('bf000000-0000-0000-0000-000000000001', (:'del_invite_shop_id'))
  )
  AND EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.admin_list_shops()) e
    WHERE e->>'shop_id' = 'bf000000-0000-0000-0000-000000000002'
  ),
  'deleted shops disappear from admin list while other shop remains'
);
SELECT is(
  (public.admin_month_total()->>'month_total_da')::int,
  (:'del_total_before'::jsonb->>'month_total_da')::int,
  'month total unchanged after shop deletion'
);
SELECT throws_ok(
  format($$ SELECT public.admin_record_payment(%L::uuid, 1, 5000, 'x', '10000000-0000-0000-0000-000000000102'::uuid) $$, 'bf000000-0000-0000-0000-000000000001'::uuid),
  'P0002', 'shop_not_found',
  'admin_record_payment rejects deleted shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_void_payment(%L::uuid) $$, :'del_payment_id'),
  'P0002', 'payment_not_found',
  'admin_void_payment rejects payment of deleted shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_reset_invite_token(%L::uuid) $$, (:'del_invite_shop_id')::uuid),
  'P0002', 'shop_not_found',
  'admin_reset_invite_token rejects deleted shop'
);

RESET ROLE;
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000005","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.get_claim_invite(%L) $$, :'del_invite_token'),
  'P0002', 'invalid_link',
  'deleted shop invite preview is invalid'
);
SELECT throws_ok(
  format($$ SELECT public.claim_shop(%L) $$, :'del_invite_token'),
  'P0002', 'invalid_link',
  'deleted shop invite claim is invalid'
);
SELECT is(public.get_shop('keep-shop-b')->>'name', 'Keep Shop B', 'other shop stays reachable');

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.get_shop('delete-shop-a') $$,
  'P0002', 'shop_not_found',
  'get_shop rejects deleted shop'
);

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.get_subscription('delete-shop-a') $$,
  'P0002', 'shop_not_found',
  'get_subscription rejects deleted shop'
);
SELECT throws_ok(
  $$ SELECT public.list_staff('delete-shop-a') $$,
  'P0002', 'shop_not_found',
  'list_staff rejects deleted shop'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('delete-shop-a', 'cashier-delete@gmail.com') $$,
  'P0002', 'shop_not_found',
  'add_cashier rejects deleted shop'
);
SELECT throws_ok(
  $$ SELECT public.set_staff_active('cf000000-0000-0000-0000-000000000002'::uuid, false) $$,
  'P0002', 'staff_not_found',
  'set_staff_active rejects deleted shop staff'
);

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.lookup_card('DELCODE-A') $$,
  'P0002', 'card_not_found',
  'lookup_card rejects deleted shop card'
);
SELECT throws_ok(
  $$ SELECT public.earn_points('DELCODE-A', 1000, '10000000-0000-0000-0000-000000000103'::uuid) $$,
  'P0002', 'card_not_found',
  'earn_points rejects deleted shop card'
);
SELECT throws_ok(
  $$ SELECT public.lookup_redeem_token('delete-redeem-token-0001') $$,
  'P0002', 'invalid_redeem_token',
  'lookup_redeem_token rejects deleted shop token'
);
SELECT throws_ok(
  $$ SELECT public.redeem_reward('delete-redeem-token-0001', 'ef000000-0000-0000-0000-000000000001'::uuid, '10000000-0000-0000-0000-000000000104'::uuid) $$,
  'P0002', 'invalid_redeem_token',
  'redeem_reward rejects deleted shop token'
);
SELECT throws_ok(
  $$ SELECT public.reverse_transaction('ff000000-0000-0000-0000-000000000001'::uuid) $$,
  'P0002', 'transaction_not_found',
  'reverse_transaction rejects deleted shop transaction'
);

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.get_my_card('delete-shop-a') $$,
  'P0002', 'card_not_found',
  'get_my_card rejects deleted shop'
);
SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.get_my_cards()) e
    WHERE e->>'shop_slug' = 'delete-shop-a'
  ),
  'deleted shop disappears from get_my_cards'
);
SELECT throws_ok(
  $$ SELECT public.create_redeem_token('delete-shop-a') $$,
  'P0002', 'card_not_found',
  'create_redeem_token rejects deleted shop'
);
SELECT throws_ok(
  $$ SELECT public.register_card('delete-shop-a', 'New Student') $$,
  'P0002', 'shop_not_found',
  'register_card rejects deleted shop'
);

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT is(
  (SELECT count(*)::int FROM public.shops WHERE id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'owner cannot read deleted shop directly'
);
SELECT is(
  (SELECT count(*)::int FROM public.staff WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'owner cannot read deleted shop staff directly'
);
SELECT is(
  (SELECT count(*)::int FROM public.cards WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'owner cannot read deleted shop cards directly'
);
SELECT is(
  (SELECT count(*)::int FROM public.rewards WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'owner cannot read deleted shop rewards directly'
);
SELECT is(
  (SELECT count(*)::int FROM public.point_transactions WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'owner cannot read deleted shop transactions directly'
);
WITH u AS (
  UPDATE public.shops SET name = 'Hacked'
  WHERE id = 'bf000000-0000-0000-0000-000000000001'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'owner cannot update deleted shop directly');
WITH u AS (
  UPDATE public.rewards SET active = false
  WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'owner cannot update deleted shop rewards directly');

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT is(
  (SELECT count(*)::int FROM public.shops WHERE id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'cashier cannot read deleted shop directly'
);
SELECT is(
  (SELECT count(*)::int FROM public.staff WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'cashier cannot read deleted shop staff directly'
);
SELECT is(
  (SELECT count(*)::int FROM public.cards WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'cashier cannot read deleted shop cards directly'
);
SELECT is(
  (SELECT count(*)::int FROM public.rewards WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'cashier cannot read deleted shop rewards directly'
);
SELECT is(
  (SELECT count(*)::int FROM public.point_transactions WHERE shop_id = 'bf000000-0000-0000-0000-000000000001'),
  0,
  'cashier cannot read deleted shop transactions directly'
);
WITH u AS (
  UPDATE public.shops SET da_per_point = 999
  WHERE id = 'bf000000-0000-0000-0000-000000000001'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'cashier cannot update deleted shop directly');

SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT ok(
  (SELECT count(*)::int FROM public.shops WHERE id = 'bf000000-0000-0000-0000-000000000001') = 0
  AND (SELECT count(*)::int FROM public.cards WHERE shop_id = 'bf000000-0000-0000-0000-000000000001') = 0
  AND (SELECT count(*)::int FROM public.rewards WHERE shop_id = 'bf000000-0000-0000-0000-000000000001') = 0
  AND (SELECT count(*)::int FROM public.point_transactions WHERE shop_id = 'bf000000-0000-0000-0000-000000000001') = 0,
  'student reads nothing from deleted shop directly'
);

RESET ROLE;
SELECT ok(
  (SELECT deleted_at FROM public.shops WHERE id = 'bf000000-0000-0000-0000-000000000001') IS NOT NULL
  AND (SELECT count(*)::int FROM public.cards WHERE shop_id = 'bf000000-0000-0000-0000-000000000001') = 1
  AND (SELECT count(*)::int FROM public.point_transactions WHERE shop_id = 'bf000000-0000-0000-0000-000000000001') = 1
  AND (SELECT count(*)::int FROM public.subscription_payments WHERE shop_id = 'bf000000-0000-0000-0000-000000000001') = 1,
  'soft delete preserves shop cards, transactions and payments'
);

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"af000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT is(
  (public.admin_month_total()->>'month_total_da')::int,
  5000,
  'deleted shop payment still counts in month total'
);

SELECT * FROM finish();
ROLLBACK;

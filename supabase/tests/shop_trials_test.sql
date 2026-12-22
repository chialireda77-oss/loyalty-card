BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('ad000000-0000-0000-0000-000000000001', 'admin-invites@test.local'),
  ('ad000000-0000-0000-0000-000000000002', 'student@gmail.com'),
  ('ad000000-0000-0000-0000-000000000003', 'cashier@gmail.com'),
  ('ad000000-0000-0000-0000-000000000004', 'owner@gmail.com'),
  ('ad000000-0000-0000-0000-000000000005', 'second@gmail.com'),
  ('ad000000-0000-0000-0000-000000000006', 'nongoogle@gmail.com'),
  ('ad000000-0000-0000-0000-000000000007', 'freeowner@gmail.com'),
  ('ad000000-0000-0000-0000-000000000008', 'existing-owner@test.local'),
  ('ad000000-0000-0000-0000-000000000009', 'google-cashier@gmail.com');

UPDATE auth.users
SET email_confirmed_at = now();

INSERT INTO auth.identities (provider_id, user_id, identity_data, provider)
SELECT 'google-' || id::text, id,
       jsonb_build_object('sub', 'google-' || id::text, 'email', email),
       'google'
FROM auth.users
WHERE id <> 'ad000000-0000-0000-0000-000000000006';

INSERT INTO public.platform_admins (user_id) VALUES
  ('ad000000-0000-0000-0000-000000000001');

INSERT INTO public.shops (
  id, name, slug, da_per_point, max_order_da, min_earn_interval_minutes,
  created_at, paid_until, trial_started_at
) VALUES (
  'bd000000-0000-0000-0000-000000000001',
  'Existing Shop',
  'existing-shop',
  100,
  5000,
  0,
  now() - interval '20 days',
  now() + interval '10 days',
  now() - interval '20 days'
);

INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('cd000000-0000-0000-0000-000000000001', 'ad000000-0000-0000-0000-000000000008', 'bd000000-0000-0000-0000-000000000001', 'owner', true),
  ('cd000000-0000-0000-0000-000000000002', 'ad000000-0000-0000-0000-000000000003', 'bd000000-0000-0000-0000-000000000001', 'cashier', true);

SELECT paid_until AS inv_existing_paid,
       created_at AS inv_existing_created
FROM public.shops WHERE id = 'bd000000-0000-0000-0000-000000000001' \gset

SELECT plan(67);

SELECT ok(
  EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shop_owner_invites'
      AND column_name = 'email' AND is_nullable = 'YES'
  )
  AND EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shop_owner_invites'
      AND column_name = 'token'
  )
  AND EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shop_owner_invites'
      AND column_name = 'months'
  )
  AND EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shop_owner_invites'
      AND column_name = 'monthly_price_da'
  )
  AND EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shop_owner_invites'
      AND column_name = 'created_by'
  ),
  'shop_owner_invites supports optional email and token invite fields'
);

SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '{}';

SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 1, 0) $$,
  '42501', 'permission denied for function admin_create_shop',
  'anon cannot execute admin_create_shop'
);
SELECT throws_ok(
  $$ SELECT public.admin_reset_invite_token('bd000000-0000-0000-0000-000000000001'::uuid) $$,
  '42501', 'permission denied for function admin_reset_invite_token',
  'anon cannot execute admin_reset_invite_token'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('badtoken') $$,
  '42501', 'permission denied for function claim_shop',
  'anon cannot execute claim_shop'
);
SELECT throws_ok(
  $$ SELECT public.get_claim_invite('badtoken') $$,
  '42501', 'permission denied for function get_claim_invite',
  'anon cannot execute get_claim_invite'
);
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'permission denied for function admin_list_shops',
  'anon cannot execute admin_list_shops'
);
SELECT throws_ok(
  $$ SELECT * FROM public.shop_owner_invites $$,
  '42501', 'permission denied for table shop_owner_invites',
  'anon cannot read shop_owner_invites'
);
SELECT throws_ok(
  $$ INSERT INTO public.shop_owner_invites (shop_id, email) VALUES ('bd000000-0000-0000-0000-000000000001', 'a@b.c') $$,
  '42501', 'permission denied for table shop_owner_invites',
  'anon cannot insert shop_owner_invites'
);

RESET ROLE;
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000001","role":"authenticated"}';

SELECT throws_ok(
  $$ SELECT public.admin_create_shop('', 1, 0) $$,
  '22023', 'invalid_name',
  'admin_create_shop rejects empty name'
);
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 0, 0) $$,
  '22023', 'invalid_input',
  'admin_create_shop rejects zero months'
);
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 37, 0) $$,
  '22023', 'invalid_input',
  'admin_create_shop rejects more than 36 months'
);
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 1, -1) $$,
  '22023', 'invalid_input',
  'admin_create_shop rejects negative monthly price'
);

SELECT public.admin_create_shop('Café Central', 1, 0) AS inv_free \gset
SELECT ok(
  (:'inv_free'::jsonb)->>'shop_name' = 'Café Central'
  AND (:'inv_free'::jsonb)->>'shop_slug' = 'cafe-central'
  AND (:'inv_free'::jsonb)->>'da_per_point' = '10'
  AND (:'inv_free'::jsonb)->>'max_order_da' = '5000'
  AND (:'inv_free'::jsonb)->>'invite_months' = '1'
  AND (:'inv_free'::jsonb)->>'invite_monthly_price_da' = '0'
  AND char_length((:'inv_free'::jsonb)->>'invite_token') = 64,
  'admin_create_shop generates slug, defaults and inviter token'
);
SELECT (:'inv_free'::jsonb)->>'shop_id' AS inv_free_id \gset
SELECT (:'inv_free'::jsonb)->>'invite_token' AS inv_free_token \gset

SELECT public.admin_create_shop('Café Central', 2, 0) AS inv_free2 \gset
SELECT ok(
  (:'inv_free2'::jsonb)->>'shop_slug' = 'cafe-central-2'
  AND (:'inv_free2'::jsonb)->>'invite_token' <> :'inv_free_token',
  'admin_create_shop avoids duplicate slug'
);

SELECT public.admin_create_shop('مقهى النور', 1, 0) AS inv_nonlatin1 \gset
SELECT public.admin_create_shop('مقهى النور', 1, 0) AS inv_nonlatin2 \gset
SELECT ok(
  (:'inv_nonlatin1'::jsonb)->>'shop_slug' ~ '^[a-z0-9-]{3,40}$'
  AND (:'inv_nonlatin2'::jsonb)->>'shop_slug' ~ '^[a-z0-9-]{3,40}$'
  AND (:'inv_nonlatin1'::jsonb)->>'shop_slug' <> (:'inv_nonlatin2'::jsonb)->>'shop_slug',
  'admin_create_shop handles non-Latin names and duplicate fallback slugs'
);

SELECT public.admin_create_shop('Burger House', 3, 1500) AS inv_paid \gset
SELECT ok(
  (:'inv_paid'::jsonb)->>'shop_slug' = 'burger-house'
  AND (:'inv_paid'::jsonb)->>'invite_months' = '3'
  AND (:'inv_paid'::jsonb)->>'invite_monthly_price_da' = '1500',
  'admin_create_shop creates paid invite with months and price'
);
SELECT (:'inv_paid'::jsonb)->>'shop_id' AS inv_paid_id \gset
SELECT (:'inv_paid'::jsonb)->>'invite_token' AS inv_paid_token \gset

SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'cafe-central') AS inv_admin_pending \gset
SELECT ok(
  (:'inv_admin_pending'::jsonb)->>'status' = 'pending'
  AND (:'inv_admin_pending'::jsonb)->>'days_left' IS NULL
  AND (:'inv_admin_pending'::jsonb)->>'invite_token' = :'inv_free_token'
  AND (:'inv_admin_pending'::jsonb)->>'invite_months' = '1'
  AND (:'inv_admin_pending'::jsonb)->>'invite_monthly_price_da' = '0',
  'admin_list_shops exposes pending invite fields'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'cafe-central') AS inv_admin_pending_reload \gset
SELECT is(
  (:'inv_admin_pending_reload'::jsonb)->>'invite_token',
  :'inv_free_token',
  'invite token remains available after reload'
);

SELECT public.admin_reset_invite_token((:'inv_free_id')::uuid) AS inv_free_reset \gset
SELECT ok(
  (:'inv_free_reset'::jsonb)->>'invite_token' <> :'inv_free_token'
  AND char_length((:'inv_free_reset'::jsonb)->>'invite_token') = 64,
  'admin_reset_invite_token replaces the token'
);
SELECT (:'inv_free_reset'::jsonb)->>'invite_token' AS inv_free_token2 \gset
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'cafe-central') AS inv_admin_reset \gset
SELECT is(
  (:'inv_admin_reset'::jsonb)->>'invite_token',
  :'inv_free_token2',
  'admin_list_shops returns the replacement token'
);
SELECT throws_ok(
  $$ SELECT public.admin_reset_invite_token('bd000000-0000-0000-0000-000000000099'::uuid) $$,
  'P0002', 'shop_not_found',
  'admin_reset_invite_token rejects unknown shop'
);
SELECT throws_ok(
  $$ SELECT public.admin_reset_invite_token('bd000000-0000-0000-0000-000000000001'::uuid) $$,
  'P0002', 'invite_not_found',
  'admin_reset_invite_token rejects shop without invite'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Nope', 1, 0) $$,
  '42501', 'not_authorized',
  'student cannot call admin_create_shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_reset_invite_token(%L::uuid) $$, (:'inv_free_id')::uuid),
  '42501', 'not_authorized',
  'student cannot call admin_reset_invite_token'
);
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'student cannot call admin_list_shops'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('student-bad-token') $$,
  'P0002', 'invalid_link',
  'student cannot claim an invalid invite link'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Nope', 1, 0) $$,
  '42501', 'not_authorized',
  'cashier cannot call admin_create_shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_reset_invite_token(%L::uuid) $$, (:'inv_free_id')::uuid),
  '42501', 'not_authorized',
  'cashier cannot call admin_reset_invite_token'
);
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'cashier cannot call admin_list_shops'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('cashier-bad-token') $$,
  'P0002', 'invalid_link',
  'cashier cannot claim an invalid invite link'
);
WITH u AS (
  UPDATE public.shops
  SET da_per_point = 999
  WHERE id = 'bd000000-0000-0000-0000-000000000001'
  RETURNING 1
)
SELECT is((SELECT count(*)::int FROM u), 0, 'cashier cannot change conversion rate');
SELECT is(
  (SELECT da_per_point FROM public.shops WHERE id = 'bd000000-0000-0000-0000-000000000001'),
  100,
  'cashier update left conversion rate unchanged'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000006","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Nope', 1, 0) $$,
  '42501', 'not_authorized',
  'non-Google account cannot call admin_create_shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_reset_invite_token(%L::uuid) $$, (:'inv_free_id')::uuid),
  '42501', 'not_authorized',
  'non-Google account cannot call admin_reset_invite_token'
);
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'non-Google account cannot call admin_list_shops'
);
SELECT throws_ok(
  format($$ SELECT public.claim_shop(%L) $$, :'inv_free_token2'),
  'P0002', 'invalid_link',
  'non-Google account cannot claim an invite link'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Nope', 1, 0) $$,
  '42501', 'not_authorized',
  'Google owner cannot call admin_create_shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_reset_invite_token(%L::uuid) $$, (:'inv_free_id')::uuid),
  '42501', 'not_authorized',
  'Google owner cannot call admin_reset_invite_token'
);
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'Google owner cannot call admin_list_shops'
);
SELECT throws_ok(
  format($$ SELECT public.claim_shop(%L) $$, :'inv_free_token'),
  'P0002', 'invalid_link',
  'replaced token stops working'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('not-a-real-token') $$,
  'P0002', 'invalid_link',
  'bad token is rejected'
);
SELECT public.get_claim_invite(:'inv_paid_token') AS inv_preview_paid \gset
SELECT ok(
  (:'inv_preview_paid'::jsonb)->>'shop_name' = 'Burger House'
  AND (:'inv_preview_paid'::jsonb)->>'shop_slug' = 'burger-house'
  AND (:'inv_preview_paid'::jsonb)->>'months' = '3'
  AND (:'inv_preview_paid'::jsonb)->>'monthly_price_da' = '1500',
  'get_claim_invite previews shop without claiming'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'burger-house') AS inv_admin_paid_before \gset
SELECT ok(
  (:'inv_admin_paid_before'::jsonb)->>'status' = 'pending'
  AND (:'inv_admin_paid_before'::jsonb)->>'trial_started_at' IS NULL,
  'previewing or failing to claim leaves shop pending'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('not-a-real-token') $$,
  'P0002', 'invalid_link',
  'admin cannot claim an invite link'
);
SELECT throws_ok(
  format($$ SELECT public.claim_shop(%L) $$, :'inv_paid_token'),
  'P0002', 'invalid_link',
  'admin cannot claim a valid invite link'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT public.claim_shop(:'inv_paid_token') AS inv_claim_paid \gset
SELECT ok(
  (:'inv_claim_paid'::jsonb)->>'already_claimed' = 'false'
  AND (:'inv_claim_paid'::jsonb)->>'shop_slug' = 'burger-house'
  AND ((:'inv_claim_paid'::jsonb)->>'trial_started_at')::timestamptz = now()
  AND ((:'inv_claim_paid'::jsonb)->>'paid_until')::timestamptz = now() + interval '3 months',
  'paid claim sets trial start and paid_until from months'
);
SELECT ok(
  (SELECT trial_started_at FROM public.shops WHERE id = :'inv_paid_id'::uuid) = now()
  AND (SELECT paid_until FROM public.shops WHERE id = :'inv_paid_id'::uuid) = now() + interval '3 months',
  'paid claim stores exact shop dates with no extra free month'
);
SELECT is(
  (SELECT count(*)::int FROM public.staff WHERE user_id = 'ad000000-0000-0000-0000-000000000004' AND shop_id = :'inv_paid_id'::uuid AND role = 'owner' AND active),
  1,
  'paid claim creates active owner staff'
);
RESET ROLE;
SELECT ok(
  (SELECT count(*)::int FROM public.subscription_payments WHERE shop_id = :'inv_paid_id'::uuid) = 1
  AND (SELECT months FROM public.subscription_payments WHERE shop_id = :'inv_paid_id'::uuid) = 3
  AND (SELECT amount_da FROM public.subscription_payments WHERE shop_id = :'inv_paid_id'::uuid) = 4500
  AND (SELECT recorded_by FROM public.subscription_payments WHERE shop_id = :'inv_paid_id'::uuid) = 'ad000000-0000-0000-0000-000000000001'
  AND (SELECT period_before FROM public.subscription_payments WHERE shop_id = :'inv_paid_id'::uuid) = now()
  AND (SELECT period_after FROM public.subscription_payments WHERE shop_id = :'inv_paid_id'::uuid) = now() + interval '3 months',
  'paid claim records months x price payment by creating admin'
);
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000004","role":"authenticated"}';

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'burger-house') AS inv_admin_paid_after \gset
SELECT ok(
  (:'inv_admin_paid_after'::jsonb)->>'status' = 'active'
  AND ((:'inv_admin_paid_after'::jsonb)->>'days_left')::int >= 80
  AND (:'inv_admin_paid_after'::jsonb)->>'invite_token' IS NULL
  AND (:'inv_admin_paid_after'::jsonb)->>'invite_months' IS NULL
  AND (:'inv_admin_paid_after'::jsonb)->>'invite_monthly_price_da' IS NULL
  AND (:'inv_admin_paid_after'::jsonb)->>'owner_email' = 'owner@gmail.com',
  'claimed paid shop is active and hides invite fields'
);
SELECT throws_ok(
  format($$ SELECT public.admin_reset_invite_token(%L::uuid) $$, (:'inv_paid_id')::uuid),
  'P0001', 'invite_claimed',
  'admin_reset_invite_token rejects claimed invite'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000005","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.claim_shop(%L) $$, :'inv_paid_token'),
  'P0002', 'invalid_link',
  'second person cannot use a claimed link'
);
SELECT throws_ok(
  format($$ SELECT public.get_claim_invite(%L) $$, :'inv_paid_token'),
  'P0002', 'invalid_link',
  'claimed link preview is invalid'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT public.add_cashier('burger-house', 'google-cashier@gmail.com') AS inv_added_cashier \gset
SELECT ok(
  (:'inv_added_cashier'::jsonb)->>'role' = 'cashier'
  AND (:'inv_added_cashier'::jsonb)->>'email' = 'google-cashier@gmail.com',
  'add_cashier accepts a Google account'
);
SELECT throws_ok(
  $$ SELECT public.add_cashier('burger-house', 'nongoogle@gmail.com') $$,
  'P0002', 'user_not_found',
  'add_cashier rejects a non-Google account'
);

RESET ROLE;
SELECT claimed_at AS inv_paid_claimed_at FROM public.shop_owner_invites
WHERE shop_id = :'inv_paid_id'::uuid \gset
UPDATE public.shops
SET trial_started_at = now() - interval '40 days',
    paid_until = now() - interval '10 days'
WHERE id = :'inv_paid_id'::uuid;
SELECT trial_started_at AS inv_backdated_start,
       paid_until AS inv_backdated_paid
FROM public.shops WHERE id = :'inv_paid_id'::uuid \gset
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT public.claim_shop(:'inv_paid_token') AS inv_claim_paid_repeat \gset
SELECT ok(
  (:'inv_claim_paid_repeat'::jsonb)->>'already_claimed' = 'true'
  AND ((:'inv_claim_paid_repeat'::jsonb)->>'paid_until')::timestamptz = :'inv_backdated_paid'::timestamptz
  AND ((:'inv_claim_paid_repeat'::jsonb)->>'trial_started_at')::timestamptz = :'inv_backdated_start'::timestamptz,
  'repeat claim returns existing dates without resetting'
);
SELECT ok(
  (SELECT paid_until FROM public.shops WHERE id = :'inv_paid_id'::uuid) = :'inv_backdated_paid'::timestamptz
  AND (SELECT trial_started_at FROM public.shops WHERE id = :'inv_paid_id'::uuid) = :'inv_backdated_start'::timestamptz,
  'repeat claim leaves shop dates untouched'
);
SELECT is(
  (SELECT count(*)::int FROM public.staff WHERE user_id = 'ad000000-0000-0000-0000-000000000004' AND shop_id = :'inv_paid_id'::uuid),
  1,
  'repeat claim does not duplicate staff row'
);
RESET ROLE;
SELECT is(
  (SELECT count(*)::int FROM public.subscription_payments WHERE shop_id = :'inv_paid_id'::uuid),
  1,
  'repeat claim does not add another payment'
);
SELECT is(
  (SELECT claimed_at FROM public.shop_owner_invites WHERE shop_id = :'inv_paid_id'::uuid),
  :'inv_paid_claimed_at'::timestamptz,
  'repeat claim leaves claimed_at untouched'
);

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000007","role":"authenticated"}';
SELECT public.get_claim_invite(:'inv_free_token2') AS inv_preview_free \gset
SELECT ok(
  (:'inv_preview_free'::jsonb)->>'shop_name' = 'Café Central'
  AND (:'inv_preview_free'::jsonb)->>'months' = '1'
  AND (:'inv_preview_free'::jsonb)->>'monthly_price_da' = '0',
  'free invite preview shows shop and free terms'
);
SELECT public.claim_shop(:'inv_free_token2') AS inv_claim_free \gset
SELECT ok(
  (:'inv_claim_free'::jsonb)->>'already_claimed' = 'false'
  AND ((:'inv_claim_free'::jsonb)->>'paid_until')::timestamptz = now() + interval '1 month',
  'free claim sets paid_until from months'
);
SELECT ok(
  (SELECT paid_until FROM public.shops WHERE id = :'inv_free_id'::uuid) = now() + interval '1 month',
  'free claim stores exact shop paid_until'
);
RESET ROLE;
SELECT is(
  (SELECT count(*)::int FROM public.subscription_payments WHERE shop_id = :'inv_free_id'::uuid),
  0,
  'free activation records no payment'
);
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'existing-shop') AS inv_admin_existing \gset
SELECT ok(
  (:'inv_admin_existing'::jsonb)->>'status' = 'trial'
  AND (:'inv_admin_existing'::jsonb)->>'owner_email' = 'existing-owner@test.local'
  AND ((:'inv_admin_existing'::jsonb)->>'days_left')::int IS NOT NULL
  AND ((:'inv_admin_existing'::jsonb)->>'paid_until')::timestamptz = :'inv_existing_paid'::timestamptz,
  'existing shop remains unchanged and non-pending'
);

SET LOCAL request.jwt.claims = '{"sub":"ad000000-0000-0000-0000-000000000008","role":"authenticated"}';
SELECT ok(
  (SELECT trial_started_at FROM public.shops WHERE id = 'bd000000-0000-0000-0000-000000000001')
    = :'inv_existing_created'::timestamptz
  AND (SELECT paid_until FROM public.shops WHERE id = 'bd000000-0000-0000-0000-000000000001')
    = :'inv_existing_paid'::timestamptz,
  'existing shop trial_started_at and paid_until untouched'
);
SELECT ok(
  (SELECT da_per_point FROM public.shops WHERE id = 'bd000000-0000-0000-0000-000000000001') = 100,
  'conversion rate remains unchanged after cashier attempt'
);

SELECT * FROM finish();
ROLLBACK;

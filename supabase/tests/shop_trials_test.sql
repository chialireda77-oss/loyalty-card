BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('ac000000-0000-0000-0000-000000000001', 'admin-trials@test.local'),
  ('ac000000-0000-0000-0000-000000000002', 'Owner@Gmail.com'),
  ('ac000000-0000-0000-0000-000000000003', 'wrong@gmail.com'),
  ('ac000000-0000-0000-0000-000000000004', 'student@gmail.com'),
  ('ac000000-0000-0000-0000-000000000005', 'existing-owner@test.local'),
  ('ac000000-0000-0000-0000-000000000006', 'New.Owner@Gmail.com'),
  ('ac000000-0000-0000-0000-000000000007', 'unconfirmed@gmail.com');

UPDATE auth.users
SET email_confirmed_at = now()
WHERE id <> 'ac000000-0000-0000-0000-000000000007';

INSERT INTO public.platform_admins (user_id) VALUES
  ('ac000000-0000-0000-0000-000000000001');

INSERT INTO public.shops (
  id, name, slug, da_per_point, max_order_da, created_at, paid_until, trial_started_at
) VALUES (
  'bc000000-0000-0000-0000-000000000001',
  'Existing Shop',
  'existing-shop',
  100,
  5000,
  now() - interval '20 days',
  now() + interval '10 days',
  now() - interval '20 days'
);

INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('cc000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000005', 'bc000000-0000-0000-0000-000000000001', 'owner', true);

SELECT paid_until AS trial_existing_paid,
       created_at AS trial_existing_created
FROM public.shops WHERE id = 'bc000000-0000-0000-0000-000000000001' \gset

SELECT plan(61);

SELECT ok(
  EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shops'
      AND column_name = 'trial_started_at' AND is_nullable = 'YES'
  ),
  'shops.trial_started_at exists and is nullable'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.shop_owner_invites'::regclass),
  'shop_owner_invites has RLS enabled'
);

SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '{}';

SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 'shop-anon', 'a@b.c', 10, 5000) $$,
  '42501', 'permission denied for function admin_create_shop',
  'anon cannot execute admin_create_shop'
);
SELECT throws_ok(
  $$ SELECT public.admin_set_owner_email('bc000000-0000-0000-0000-000000000001'::uuid, 'a@b.c') $$,
  '42501', 'permission denied for function admin_set_owner_email',
  'anon cannot execute admin_set_owner_email'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('existing-shop') $$,
  '42501', 'permission denied for function claim_shop',
  'anon cannot execute claim_shop'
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
  $$ INSERT INTO public.shop_owner_invites (shop_id, email) VALUES ('bc000000-0000-0000-0000-000000000001', 'a@b.c') $$,
  '42501', 'permission denied for table shop_owner_invites',
  'anon cannot insert shop_owner_invites'
);

RESET ROLE;
SET LOCAL ROLE authenticated;

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('', 'shop-x1', 'a@b.c', 10, 5000) $$,
  '22023', 'invalid_name',
  'admin_create_shop rejects empty name'
);
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 'Bad_Slug', 'a@b.c', 10, 5000) $$,
  '22023', 'invalid_slug',
  'admin_create_shop rejects invalid slug'
);
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 'ab', 'a@b.c', 10, 5000) $$,
  '22023', 'invalid_slug',
  'admin_create_shop rejects too-short slug'
);
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 'shop-x2', 'not-an-email', 10, 5000) $$,
  '22023', 'invalid_email',
  'admin_create_shop rejects invalid email'
);
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 'shop-x3', 'a@b.c', 0, 5000) $$,
  '22023', 'invalid_input',
  'admin_create_shop rejects zero da_per_point'
);
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Shop', 'shop-x4', 'a@b.c', 10, 0) $$,
  '22023', 'invalid_input',
  'admin_create_shop rejects zero max_order_da'
);

SELECT public.admin_create_shop(
  'Club Café', 'club-cafe', 'Owner@Gmail.com', 10, 5000
) AS trial_shop_a \gset
SELECT ok(
  (:'trial_shop_a'::jsonb)->>'name' = 'Club Café'
  AND (:'trial_shop_a'::jsonb)->>'slug' = 'club-cafe'
  AND (:'trial_shop_a'::jsonb)->>'owner_email' = 'owner@gmail.com'
  AND (:'trial_shop_a'::jsonb)->>'da_per_point' = '10'
  AND (:'trial_shop_a'::jsonb)->>'max_order_da' = '5000',
  'admin_create_shop creates shop with lowercase invite email'
);
SELECT (:'trial_shop_a'::jsonb)->>'id' AS trial_shop_a_id \gset
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Other', 'club-cafe', 'other@gmail.com', 10, 5000) $$,
  'P0001', 'slug_taken',
  'admin_create_shop rejects duplicate slug'
);

RESET ROLE;
SELECT ok(
  (SELECT trial_started_at FROM public.shops WHERE id = :'trial_shop_a_id'::uuid) IS NULL,
  'new shop trial_started_at is null before claim'
);
SELECT ok(
  (SELECT claimed_at FROM public.shop_owner_invites WHERE shop_id = :'trial_shop_a_id'::uuid) IS NULL
  AND (SELECT email FROM public.shop_owner_invites WHERE shop_id = :'trial_shop_a_id'::uuid) = 'owner@gmail.com',
  'new shop invite is lowercase and unclaimed'
);
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000001","role":"authenticated"}';

SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'club-cafe') AS trial_admin_a \gset
SELECT ok(
  (:'trial_admin_a'::jsonb)->>'status' = 'pending'
  AND (:'trial_admin_a'::jsonb)->>'days_left' IS NULL
  AND (:'trial_admin_a'::jsonb)->>'owner_email' = 'owner@gmail.com'
  AND jsonb_array_length((:'trial_admin_a'::jsonb)->'payments') = 0
  AND ((:'trial_admin_a'::jsonb)->>'month_total_da')::int = 0,
  'admin_list_shops shows pending shop with invited email and no days'
);
SELECT throws_ok(
  format($$ SELECT public.admin_record_payment(%L::uuid, 1, 5000, 'x', 'ef100000-0000-0000-0000-000000000001'::uuid) $$, (:'trial_shop_a_id')::uuid),
  'P0001', 'shop_not_started',
  'admin_record_payment rejects unclaimed shop'
);

SELECT public.admin_create_shop(
  'Boutique B', 'boutique-b', 'old@gmail.com', 10, 5000
) AS trial_shop_b \gset
SELECT (:'trial_shop_b'::jsonb)->>'id' AS trial_shop_b_id \gset
SELECT ok(
  (:'trial_shop_b'::jsonb)->>'slug' = 'boutique-b',
  'admin_create_shop creates second shop'
);
SELECT public.admin_set_owner_email(
  (:'trial_shop_b_id')::uuid, 'NEW.Owner@Gmail.com'
) AS trial_set_owner_b \gset
SELECT is(
  (:'trial_set_owner_b'::jsonb)->>'email',
  'new.owner@gmail.com',
  'admin_set_owner_email stores lowercase email'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'boutique-b') AS trial_admin_b \gset
SELECT is(
  (:'trial_admin_b'::jsonb)->>'owner_email',
  'new.owner@gmail.com',
  'admin_list_shops shows updated invited email'
);
SELECT throws_ok(
  format($$ SELECT public.admin_set_owner_email(%L::uuid, 'not-an-email') $$, (:'trial_shop_b_id')::uuid),
  '22023', 'invalid_email',
  'admin_set_owner_email rejects invalid email'
);
SELECT throws_ok(
  $$ SELECT public.admin_set_owner_email('bc000000-0000-0000-0000-000000000099'::uuid, 'x@y.z') $$,
  'P0002', 'shop_not_found',
  'admin_set_owner_email rejects unknown shop'
);
SELECT throws_ok(
  $$ SELECT public.admin_set_owner_email('bc000000-0000-0000-0000-000000000001'::uuid, 'x@y.z') $$,
  'P0002', 'invite_not_found',
  'admin_set_owner_email rejects shop without invite'
);

SELECT public.admin_create_shop(
  'Unconfirmed Shop', 'unconfirmed-shop', 'unconfirmed@gmail.com', 10, 5000
) AS trial_shop_c \gset
SELECT (:'trial_shop_c'::jsonb)->>'id' AS trial_shop_c_id \gset
SELECT ok(
  (:'trial_shop_c'::jsonb)->>'slug' = 'unconfirmed-shop',
  'admin_create_shop creates shop for unconfirmed invite test'
);

SELECT throws_ok(
  $$ SELECT public.claim_shop('club-cafe') $$,
  '42501', 'not_authorized',
  'admin cannot claim a shop they are not invited to'
);

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Nope', 'nope-shop', 'a@b.c', 10, 5000) $$,
  '42501', 'not_authorized',
  'invited owner cannot call admin_create_shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_set_owner_email(%L::uuid, 'x@y.z') $$, (:'trial_shop_b_id')::uuid),
  '42501', 'not_authorized',
  'invited owner cannot call admin_set_owner_email'
);
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'invited owner cannot call admin_list_shops'
);
SELECT throws_ok(
  format($$ SELECT public.admin_record_payment(%L::uuid, 1, 5000, 'x', 'ef100000-0000-0000-0000-000000000002'::uuid) $$, (:'trial_shop_b_id')::uuid),
  '42501', 'not_authorized',
  'invited owner cannot call admin_record_payment'
);

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000004","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Nope', 'nope-student', 'a@b.c', 10, 5000) $$,
  '42501', 'not_authorized',
  'student cannot call admin_create_shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_set_owner_email(%L::uuid, 'x@y.z') $$, (:'trial_shop_b_id')::uuid),
  '42501', 'not_authorized',
  'student cannot call admin_set_owner_email'
);
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'student cannot call admin_list_shops'
);
SELECT throws_ok(
  format($$ SELECT public.admin_record_payment(%L::uuid, 1, 5000, 'x', 'ef100000-0000-0000-0000-000000000003'::uuid) $$, (:'trial_shop_b_id')::uuid),
  '42501', 'not_authorized',
  'student cannot call admin_record_payment'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('club-cafe') $$,
  '42501', 'not_authorized',
  'student cannot claim another owner invite'
);

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000003","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.admin_create_shop('Nope', 'nope-wrong', 'a@b.c', 10, 5000) $$,
  '42501', 'not_authorized',
  'wrong account cannot call admin_create_shop'
);
SELECT throws_ok(
  format($$ SELECT public.admin_set_owner_email(%L::uuid, 'x@y.z') $$, (:'trial_shop_b_id')::uuid),
  '42501', 'not_authorized',
  'wrong account cannot call admin_set_owner_email'
);
SELECT throws_ok(
  $$ SELECT public.admin_list_shops() $$,
  '42501', 'not_authorized',
  'wrong account cannot call admin_list_shops'
);
SELECT throws_ok(
  format($$ SELECT public.admin_record_payment(%L::uuid, 1, 5000, 'x', 'ef100000-0000-0000-0000-000000000004'::uuid) $$, (:'trial_shop_b_id')::uuid),
  '42501', 'not_authorized',
  'wrong account cannot call admin_record_payment'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('club-cafe') $$,
  '42501', 'not_authorized',
  'wrong account cannot claim invite'
);
SELECT throws_ok(
  $$ SELECT public.claim_shop('missing-shop') $$,
  '42501', 'not_authorized',
  'claim_shop rejects unknown shop'
);

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000007","role":"authenticated"}';
SELECT throws_ok(
  $$ SELECT public.claim_shop('unconfirmed-shop') $$,
  '42501', 'not_authorized',
  'unconfirmed email cannot claim invite'
);

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'club-cafe') AS trial_admin_a_after_fail \gset
SELECT ok(
  (:'trial_admin_a_after_fail'::jsonb)->>'status' = 'pending'
  AND (:'trial_admin_a_after_fail'::jsonb)->>'trial_started_at' IS NULL,
  'failed claims leave shop pending and unchanged'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'unconfirmed-shop') AS trial_admin_c \gset
SELECT is(
  (:'trial_admin_c'::jsonb)->>'status',
  'pending',
  'unconfirmed claim leaves shop pending'
);

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT public.claim_shop('club-cafe') AS trial_claim_a \gset
SELECT ok(
  (:'trial_claim_a'::jsonb)->>'already_claimed' = 'false'
  AND (:'trial_claim_a'::jsonb)->>'shop_slug' = 'club-cafe'
  AND ((:'trial_claim_a'::jsonb)->>'trial_started_at')::timestamptz = now()
  AND ((:'trial_claim_a'::jsonb)->>'paid_until')::timestamptz = now() + interval '1 month',
  'claim_shop starts trial for invited owner with case-insensitive email'
);
SELECT is(
  (SELECT count(*)::int FROM public.staff WHERE user_id = 'ac000000-0000-0000-0000-000000000002' AND shop_id = :'trial_shop_a_id'::uuid AND role = 'owner' AND active),
  1,
  'claim_shop creates active owner staff row'
);
SELECT ok(
  (SELECT trial_started_at FROM public.shops WHERE slug = 'club-cafe') = now()
  AND (SELECT paid_until FROM public.shops WHERE slug = 'club-cafe') = now() + interval '1 month',
  'claim_shop sets shop trial_started_at and paid_until'
);

RESET ROLE;
SELECT is(
  (SELECT claimed_at FROM public.shop_owner_invites WHERE shop_id = :'trial_shop_a_id'::uuid),
  now(),
  'claim_shop marks invite claimed'
);
SELECT claimed_at AS trial_a_claimed_at FROM public.shop_owner_invites WHERE shop_id = :'trial_shop_a_id'::uuid \gset
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'club-cafe') AS trial_admin_a_claimed \gset
SELECT ok(
  (:'trial_admin_a_claimed'::jsonb)->>'status' = 'trial'
  AND ((:'trial_admin_a_claimed'::jsonb)->>'days_left')::int >= 28
  AND ((:'trial_admin_a_claimed'::jsonb)->>'days_left') IS NOT NULL
  AND (:'trial_admin_a_claimed'::jsonb)->>'owner_email' = 'owner@gmail.com',
  'claimed shop is no longer pending and has days left'
);
SELECT public.admin_record_payment(
  (:'trial_shop_a_id')::uuid, 1, 5000, 'Après activation', 'ef100000-0000-0000-0000-000000000101'::uuid
) AS trial_pay_a \gset
SELECT ok(
  (:'trial_pay_a'::jsonb)->>'months' = '1'
  AND (:'trial_pay_a'::jsonb)->>'amount_da' = '5000',
  'admin_record_payment works after claim'
);

RESET ROLE;
UPDATE public.shops
SET trial_started_at = now() - interval '40 days',
    paid_until = now() - interval '10 days'
WHERE id = :'trial_shop_a_id'::uuid;
SELECT trial_started_at AS trial_a_backdated_start,
       paid_until AS trial_a_backdated_paid
FROM public.shops WHERE id = :'trial_shop_a_id'::uuid \gset
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000002","role":"authenticated"}';
SELECT public.claim_shop('club-cafe') AS trial_claim_a_repeat \gset
SELECT ok(
  (:'trial_claim_a_repeat'::jsonb)->>'already_claimed' = 'true'
  AND ((:'trial_claim_a_repeat'::jsonb)->>'paid_until')::timestamptz = :'trial_a_backdated_paid'::timestamptz
  AND ((:'trial_claim_a_repeat'::jsonb)->>'trial_started_at')::timestamptz = :'trial_a_backdated_start'::timestamptz,
  'repeat claim returns existing trial without resetting'
);
SELECT ok(
  (SELECT paid_until FROM public.shops WHERE slug = 'club-cafe') = :'trial_a_backdated_paid'::timestamptz
  AND (SELECT trial_started_at FROM public.shops WHERE slug = 'club-cafe') = :'trial_a_backdated_start'::timestamptz,
  'repeat claim leaves shop dates untouched'
);
SELECT is(
  (SELECT count(*)::int FROM public.staff WHERE user_id = 'ac000000-0000-0000-0000-000000000002' AND shop_id = :'trial_shop_a_id'::uuid),
  1,
  'repeat claim does not duplicate staff row'
);
RESET ROLE;
SELECT is(
  (SELECT claimed_at FROM public.shop_owner_invites WHERE shop_id = :'trial_shop_a_id'::uuid),
  :'trial_a_claimed_at'::timestamptz,
  'repeat claim does not change claimed_at'
);

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000006","role":"authenticated"}';
SELECT public.claim_shop('boutique-b') AS trial_claim_b \gset
SELECT ok(
  (:'trial_claim_b'::jsonb)->>'already_claimed' = 'false'
  AND ((:'trial_claim_b'::jsonb)->>'trial_started_at')::timestamptz = now(),
  'second invited owner claims shop with updated email'
);

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000001","role":"authenticated"}';
SELECT throws_ok(
  format($$ SELECT public.admin_set_owner_email(%L::uuid, 'late@gmail.com') $$, (:'trial_shop_b_id')::uuid),
  'P0001', 'invite_claimed',
  'admin_set_owner_email rejects claimed invite'
);
SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'boutique-b') AS trial_admin_b_claimed \gset
SELECT ok(
  (:'trial_admin_b_claimed'::jsonb)->>'status' = 'trial'
  AND (:'trial_admin_b_claimed'::jsonb)->>'owner_email' = 'new.owner@gmail.com',
  'admin_list_shops shows claimed shop owner email'
);

SELECT (SELECT e FROM jsonb_array_elements(public.admin_list_shops()) e WHERE e->>'shop_slug' = 'existing-shop') AS trial_admin_existing \gset
SELECT ok(
  (:'trial_admin_existing'::jsonb)->>'status' = 'trial'
  AND (:'trial_admin_existing'::jsonb)->>'owner_email' = 'existing-owner@test.local'
  AND ((:'trial_admin_existing'::jsonb)->>'days_left')::int IS NOT NULL
  AND ((:'trial_admin_existing'::jsonb)->>'paid_until')::timestamptz = :'trial_existing_paid'::timestamptz,
  'existing shop remains unchanged and non-pending'
);

SET LOCAL request.jwt.claims = '{"sub":"ac000000-0000-0000-0000-000000000005","role":"authenticated"}';
SELECT ok(
  (SELECT trial_started_at FROM public.shops WHERE id = 'bc000000-0000-0000-0000-000000000001')
    = :'trial_existing_created'::timestamptz
  AND (SELECT paid_until FROM public.shops WHERE id = 'bc000000-0000-0000-0000-000000000001')
    = :'trial_existing_paid'::timestamptz,
  'existing shop trial_started_at and paid_until untouched'
);

SELECT * FROM finish();
ROLLBACK;

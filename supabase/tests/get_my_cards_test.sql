BEGIN;
SELECT plan(14);

INSERT INTO auth.users (id, email) VALUES
  ('a1a1a1a1-1111-1111-1111-111111111111', 'cards-student-a@test.local'),
  ('b2b2b2b2-2222-2222-2222-222222222222', 'cards-student-b@test.local'),
  ('c3c3c3c3-3333-3333-3333-333333333333', 'cards-student-empty@test.local');

INSERT INTO public.shops (id, name, slug, da_per_point, max_order_da) VALUES
  ('d4d4d4d4-4444-4444-4444-444444444444', 'Cards Shop A', 'cards-shop-a', 100, 5000),
  ('e5e5e5e5-5555-5555-5555-555555555555', 'Cards Shop B', 'cards-shop-b', 100, 5000);

INSERT INTO public.staff (id, user_id, shop_id, role, active) VALUES
  ('f6f6f6f6-6666-6666-6666-666666666666', 'a1a1a1a1-1111-1111-1111-111111111111', 'd4d4d4d4-4444-4444-4444-444444444444', 'owner', true),
  ('f7f7f7f7-7777-7777-7777-777777777777', 'a1a1a1a1-1111-1111-1111-111111111111', 'e5e5e5e5-5555-5555-5555-555555555555', 'owner', true);

INSERT INTO public.cards (id, shop_id, user_id, name, card_code) VALUES
  ('1111aaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'd4d4d4d4-4444-4444-4444-444444444444', 'a1a1a1a1-1111-1111-1111-111111111111', 'Cards Student A', 'MCARDS-A'),
  ('2222bbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'e5e5e5e5-5555-5555-5555-555555555555', 'b2b2b2b2-2222-2222-2222-222222222222', 'Cards Student B', 'MCARDS-B');

INSERT INTO public.rewards (id, shop_id, name, cost, active) VALUES
  ('3333cccc-cccc-cccc-cccc-cccccccccccc', 'd4d4d4d4-4444-4444-4444-444444444444', 'Gâteau', 80, true),
  ('4444dddd-dddd-dddd-dddd-dddddddddddd', 'd4d4d4d4-4444-4444-4444-444444444444', 'Café', 20, true),
  ('5555eeee-eeee-eeee-eeee-eeeeeeeeeeee', 'd4d4d4d4-4444-4444-4444-444444444444', 'Secret Menu', 5, false),
  ('6666ffff-ffff-ffff-ffff-ffffffffffff', 'e5e5e5e5-5555-5555-5555-555555555555', 'Jus', 15, true);

INSERT INTO public.point_transactions (shop_id, card_id, type, points, amount_da, staff_id, request_id) VALUES
  ('d4d4d4d4-4444-4444-4444-444444444444', '1111aaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'earn', 30, 3000, 'f6f6f6f6-6666-6666-6666-666666666666', '70000000-0000-0000-0000-000000000001'),
  ('e5e5e5e5-5555-5555-5555-555555555555', '2222bbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'earn', 10, 1000, 'f7f7f7f7-7777-7777-7777-777777777777', '70000000-0000-0000-0000-000000000002');

SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '{}';

SELECT throws_ok(
  $$ SELECT public.get_my_cards() $$,
  '42501', 'permission denied for function get_my_cards',
  'anon cannot execute get_my_cards'
);
SELECT ok(
  NOT has_function_privilege('anon', 'public.get_my_cards()', 'execute'),
  'anon has no execute privilege on get_my_cards'
);

RESET ROLE;
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"a1a1a1a1-1111-1111-1111-111111111111","role":"authenticated"}';

SELECT public.get_my_cards() AS a_cards \gset
SELECT is(jsonb_array_length(:'a_cards'::jsonb), 1, 'student A sees exactly one card');
SELECT ok(
  (:'a_cards'::jsonb)->0->>'shop_slug' = 'cards-shop-a'
  AND (:'a_cards'::jsonb)->0->>'shop_name' = 'Cards Shop A',
  'student A sees own shop name and slug'
);
SELECT is(
  (:'a_cards'::jsonb)->0->>'balance',
  '30',
  'student A sees own balance'
);
SELECT is(
  jsonb_array_length((:'a_cards'::jsonb)->0->'rewards'),
  2,
  'student A gets only active rewards'
);
SELECT ok(
  (:'a_cards'::jsonb)->0->'rewards'->0->>'name' = 'Café'
  AND (:'a_cards'::jsonb)->0->'rewards'->1->>'name' = 'Gâteau',
  'rewards ordered by cost'
);
SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements((:'a_cards'::jsonb)->0->'rewards') e
    WHERE e->>'name' = 'Secret Menu'
  ),
  'inactive reward hidden'
);
SELECT ok(
  :'a_cards'::text !~ 'cards-shop-b'
  AND :'a_cards'::text !~ 'MCARDS-B'
  AND :'a_cards'::text !~ 'Jus',
  'student A does not see student B card'
);

SET LOCAL request.jwt.claims = '{"sub":"b2b2b2b2-2222-2222-2222-222222222222","role":"authenticated"}';

SELECT public.get_my_cards() AS b_cards \gset
SELECT is(jsonb_array_length(:'b_cards'::jsonb), 1, 'student B sees exactly one card');
SELECT ok(
  (:'b_cards'::jsonb)->0->>'shop_slug' = 'cards-shop-b'
  AND (:'b_cards'::jsonb)->0->>'balance' = '10'
  AND jsonb_array_length((:'b_cards'::jsonb)->0->'rewards') = 1
  AND (:'b_cards'::jsonb)->0->'rewards'->0->>'name' = 'Jus',
  'student B sees own shop, balance and reward'
);
SELECT ok(
  :'b_cards'::text !~ 'cards-shop-a'
  AND :'b_cards'::text !~ 'MCARDS-A'
  AND :'b_cards'::text !~ 'Café',
  'student B does not see student A card'
);

SET LOCAL request.jwt.claims = '{"sub":"c3c3c3c3-3333-3333-3333-333333333333","role":"authenticated"}';

SELECT public.get_my_cards() AS empty_cards \gset
SELECT is(:'empty_cards'::jsonb, '[]'::jsonb, 'student without cards gets empty array');

SET LOCAL request.jwt.claims = '{}';
SELECT throws_ok(
  $$ SELECT public.get_my_cards() $$,
  '42501', 'not_authorized',
  'get_my_cards requires auth.uid()'
);

SELECT * FROM finish();
ROLLBACK;

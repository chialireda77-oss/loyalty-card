create table public.shops (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  da_per_point integer not null check (da_per_point > 0),
  max_order_da integer not null check (max_order_da > 0),
  created_at timestamptz not null default now()
);

create table public.staff (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  shop_id uuid not null references public.shops(id) on delete restrict,
  role text not null check (role in ('owner', 'cashier')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (user_id, shop_id),
  unique (id, shop_id)
);

create table public.cards (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops(id) on delete restrict,
  name text not null,
  phone text not null,
  card_code text not null unique,
  access_token text not null unique,
  created_at timestamptz not null default now(),
  unique (shop_id, phone),
  unique (id, shop_id)
);

create table public.rewards (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops(id) on delete restrict,
  name text not null,
  cost integer not null check (cost > 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (id, shop_id)
);

create table public.point_transactions (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops(id) on delete restrict,
  card_id uuid not null,
  type text not null check (type in ('earn', 'redeem', 'reversal')),
  points integer not null,
  amount_da integer,
  reward_id uuid,
  staff_id uuid not null,
  request_id text not null,
  reverses_id uuid,
  created_at timestamptz not null default now(),
  unique (id, shop_id),
  unique (shop_id, request_id),
  unique (reverses_id),
  constraint point_transactions_card_shop_fk
    foreign key (card_id, shop_id) references public.cards (id, shop_id) on delete restrict,
  constraint point_transactions_reward_shop_fk
    foreign key (reward_id, shop_id) references public.rewards (id, shop_id) on delete restrict,
  constraint point_transactions_staff_shop_fk
    foreign key (staff_id, shop_id) references public.staff (id, shop_id) on delete restrict,
  constraint point_transactions_reverses_shop_fk
    foreign key (reverses_id, shop_id) references public.point_transactions (id, shop_id) on delete restrict,
  constraint point_transactions_reversal_check
    check ((type = 'reversal') = (reverses_id is not null)),
  constraint point_transactions_sign_check
    check (
      (type = 'earn' and points >= 0)
      or (type = 'redeem' and points < 0)
      or type = 'reversal'
    ),
  constraint point_transactions_shape_check
    check (
      (type = 'earn' and amount_da is not null and reward_id is null)
      or (type = 'redeem' and amount_da is null and reward_id is not null)
      or type = 'reversal'
    ),
  constraint point_transactions_amount_check
    check (amount_da is null or amount_da > 0)
);

create index point_transactions_card_created_idx
  on public.point_transactions (card_id, created_at desc, id desc);
create index point_transactions_shop_created_idx
  on public.point_transactions (shop_id, created_at desc, id desc);
create index point_transactions_reward_idx
  on public.point_transactions (reward_id);
create index point_transactions_staff_idx
  on public.point_transactions (staff_id);
create index cards_shop_idx on public.cards (shop_id);
create index rewards_shop_idx on public.rewards (shop_id);
create index staff_shop_idx on public.staff (shop_id);
create index staff_user_idx on public.staff (user_id);

alter table public.shops enable row level security;
alter table public.staff enable row level security;
alter table public.cards enable row level security;
alter table public.rewards enable row level security;
alter table public.point_transactions enable row level security;

create policy staff_select_own on public.staff
  for select to authenticated
  using (user_id = auth.uid());

create policy shops_select_staff on public.shops
  for select to authenticated
  using (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = shops.id and s.active
    )
  );

create policy shops_update_owner on public.shops
  for update to authenticated
  using (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = shops.id
        and s.role = 'owner' and s.active
    )
  )
  with check (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = shops.id
        and s.role = 'owner' and s.active
    )
  );

create policy cards_select_staff on public.cards
  for select to authenticated
  using (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = cards.shop_id and s.active
    )
  );

create policy rewards_select_staff on public.rewards
  for select to authenticated
  using (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id and s.active
    )
  );

create policy rewards_insert_owner on public.rewards
  for insert to authenticated
  with check (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id
        and s.role = 'owner' and s.active
    )
  );

create policy rewards_update_owner on public.rewards
  for update to authenticated
  using (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id
        and s.role = 'owner' and s.active
    )
  )
  with check (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id
        and s.role = 'owner' and s.active
    )
  );

create policy rewards_delete_owner on public.rewards
  for delete to authenticated
  using (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id
        and s.role = 'owner' and s.active
    )
  );

create policy point_transactions_select_staff on public.point_transactions
  for select to authenticated
  using (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = point_transactions.shop_id and s.active
    )
  );

revoke all on table public.shops, public.staff, public.cards, public.rewards, public.point_transactions
  from public, anon, authenticated;

grant select on public.staff to authenticated;
grant select, update (name, slug, da_per_point, max_order_da) on public.shops to authenticated;
grant select (id, shop_id, name, phone, card_code, created_at) on public.cards to authenticated;
grant select (id, shop_id, name, cost, active, created_at) on public.rewards to authenticated;
grant insert (shop_id, name, cost, active) on public.rewards to authenticated;
grant update (name, cost, active) on public.rewards to authenticated;
grant delete on public.rewards to authenticated;
grant select on public.point_transactions to authenticated;

create function public.register_card(p_shop_slug text, p_name text, p_phone text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_shop_id uuid;
  v_name text := btrim(coalesce(p_name, ''));
  v_phone text := btrim(coalesce(p_phone, ''));
  v_card_code text;
  v_access_token text;
begin
  if v_name = '' or v_phone = '' then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  select id into v_shop_id from public.shops where slug = p_shop_slug;
  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;

  if exists (select 1 from public.cards where shop_id = v_shop_id and phone = v_phone) then
    raise exception 'already_registered' using errcode = '23505';
  end if;

  v_card_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 16));
  v_access_token := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');

  begin
    insert into public.cards (shop_id, name, phone, card_code, access_token)
    values (v_shop_id, v_name, v_phone, v_card_code, v_access_token);
  exception when unique_violation then
    raise exception 'already_registered' using errcode = '23505';
  end;

  return jsonb_build_object('card_code', v_card_code, 'access_token', v_access_token);
end;
$$;

create function public.get_my_card(p_access_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_card record;
  v_balance bigint;
  v_rewards jsonb;
  v_transactions jsonb;
begin
  select c.id, c.shop_id, s.name as shop_name
    into v_card
  from public.cards c
  join public.shops s on s.id = c.shop_id
  where c.access_token = p_access_token;

  if not found then
    raise exception 'card_not_found' using errcode = 'P0002';
  end if;

  select coalesce(sum(points), 0)
    into v_balance
  from public.point_transactions
  where card_id = v_card.id;

  select coalesce(
    jsonb_agg(
      jsonb_build_object('id', r.id, 'name', r.name, 'cost', r.cost)
      order by r.cost, r.name, r.id
    ),
    '[]'::jsonb
  )
    into v_rewards
  from public.rewards r
  where r.shop_id = v_card.shop_id and r.active;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', t.id,
        'type', t.type,
        'points', t.points,
        'amount_da', t.amount_da,
        'reward_id', t.reward_id,
        'reward_name', rw.name,
        'created_at', t.created_at
      )
      order by t.created_at desc, t.id desc
    ),
    '[]'::jsonb
  )
    into v_transactions
  from (
    select *
    from public.point_transactions
    where card_id = v_card.id
    order by created_at desc, id desc
    limit 20
  ) t
  left join public.rewards rw on rw.id = t.reward_id;

  return jsonb_build_object(
    'shop_name', v_card.shop_name,
    'balance', v_balance,
    'rewards', v_rewards,
    'transactions', v_transactions
  );
end;
$$;

create function public.lookup_card(p_card_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_card record;
  v_balance bigint;
begin
  select c.id, c.shop_id, c.name
    into v_card
  from public.cards c
  where c.card_code = p_card_code;

  if not found then
    raise exception 'card_not_found' using errcode = 'P0002';
  end if;

  if not exists (
    select 1 from public.staff s
    where s.user_id = auth.uid() and s.shop_id = v_card.shop_id and s.active
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select coalesce(sum(points), 0)
    into v_balance
  from public.point_transactions
  where card_id = v_card.id;

  return jsonb_build_object('name', v_card.name, 'balance', v_balance);
end;
$$;

create function public.earn_points(p_card_code text, p_amount_da integer, p_request_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_card record;
  v_locked_card_id uuid;
  v_staff record;
  v_shop record;
  v_points integer;
  v_tx record;
begin
  if p_request_id is null or btrim(p_request_id) = '' then
    raise exception 'invalid_request_id' using errcode = '22023';
  end if;

  if p_amount_da is null or p_amount_da <= 0 then
    raise exception 'invalid_amount' using errcode = '22023';
  end if;

  select c.id, c.shop_id
    into v_card
  from public.cards c
  where c.card_code = p_card_code;

  if not found then
    raise exception 'card_not_found' using errcode = 'P0002';
  end if;

  select s.id, s.role
    into v_staff
  from public.staff s
  where s.user_id = auth.uid() and s.shop_id = v_card.shop_id and s.active;

  if not found then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select sh.da_per_point, sh.max_order_da
    into v_shop
  from public.shops sh
  where sh.id = v_card.shop_id;

  if p_amount_da > v_shop.max_order_da then
    raise exception 'amount_exceeds_max_order' using errcode = '22023';
  end if;

  select c.id into v_locked_card_id from public.cards c where c.id = v_card.id for update;

  select * into v_tx
  from public.point_transactions
  where shop_id = v_card.shop_id and request_id = p_request_id;

  if found then
    return jsonb_build_object(
      'id', v_tx.id,
      'type', v_tx.type,
      'points', v_tx.points,
      'amount_da', v_tx.amount_da,
      'reward_id', v_tx.reward_id,
      'reverses_id', v_tx.reverses_id,
      'created_at', v_tx.created_at
    );
  end if;

  v_points := p_amount_da / v_shop.da_per_point;

  insert into public.point_transactions (
    shop_id, card_id, type, points, amount_da, staff_id, request_id
  )
  values (
    v_card.shop_id, v_card.id, 'earn', v_points, p_amount_da, v_staff.id, p_request_id
  )
  on conflict (shop_id, request_id) do nothing
  returning * into v_tx;

  if not found then
    select * into v_tx
    from public.point_transactions
    where shop_id = v_card.shop_id and request_id = p_request_id;
  end if;

  return jsonb_build_object(
    'id', v_tx.id,
    'type', v_tx.type,
    'points', v_tx.points,
    'amount_da', v_tx.amount_da,
    'reward_id', v_tx.reward_id,
    'reverses_id', v_tx.reverses_id,
    'created_at', v_tx.created_at
  );
end;
$$;

create function public.redeem_reward(
  p_card_code text,
  p_reward_id uuid,
  p_phone_last4 text,
  p_request_id text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_card record;
  v_locked_card_id uuid;
  v_staff record;
  v_reward record;
  v_balance bigint;
  v_tx record;
begin
  if p_request_id is null or btrim(p_request_id) = '' then
    raise exception 'invalid_request_id' using errcode = '22023';
  end if;

  select c.id, c.shop_id, c.phone
    into v_card
  from public.cards c
  where c.card_code = p_card_code;

  if not found then
    raise exception 'card_not_found' using errcode = 'P0002';
  end if;

  select s.id, s.role
    into v_staff
  from public.staff s
  where s.user_id = auth.uid() and s.shop_id = v_card.shop_id and s.active;

  if not found then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select c.id into v_locked_card_id from public.cards c where c.id = v_card.id for update;

  select * into v_tx
  from public.point_transactions
  where shop_id = v_card.shop_id and request_id = p_request_id;

  if found then
    return jsonb_build_object(
      'id', v_tx.id,
      'type', v_tx.type,
      'points', v_tx.points,
      'amount_da', v_tx.amount_da,
      'reward_id', v_tx.reward_id,
      'reverses_id', v_tx.reverses_id,
      'created_at', v_tx.created_at
    );
  end if;

  if p_phone_last4 is null or right(v_card.phone, 4) <> p_phone_last4 then
    raise exception 'wrong_phone_last4' using errcode = '22023';
  end if;

  select r.id, r.cost, r.active
    into v_reward
  from public.rewards r
  where r.id = p_reward_id and r.shop_id = v_card.shop_id;

  if not found then
    raise exception 'reward_not_found' using errcode = 'P0002';
  end if;

  if not v_reward.active then
    raise exception 'reward_inactive' using errcode = 'P0001';
  end if;

  select coalesce(sum(points), 0)
    into v_balance
  from public.point_transactions
  where card_id = v_card.id;

  if v_balance < v_reward.cost then
    raise exception 'insufficient_balance' using errcode = 'P0001';
  end if;

  insert into public.point_transactions (
    shop_id, card_id, type, points, reward_id, staff_id, request_id
  )
  values (
    v_card.shop_id, v_card.id, 'redeem', -v_reward.cost, v_reward.id, v_staff.id, p_request_id
  )
  on conflict (shop_id, request_id) do nothing
  returning * into v_tx;

  if not found then
    select * into v_tx
    from public.point_transactions
    where shop_id = v_card.shop_id and request_id = p_request_id;
  end if;

  return jsonb_build_object(
    'id', v_tx.id,
    'type', v_tx.type,
    'points', v_tx.points,
    'amount_da', v_tx.amount_da,
    'reward_id', v_tx.reward_id,
    'reverses_id', v_tx.reverses_id,
    'created_at', v_tx.created_at
  );
end;
$$;

create function public.reverse_transaction(p_transaction_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_orig record;
  v_locked_card_id uuid;
  v_staff record;
  v_balance bigint;
  v_points integer;
  v_tx record;
begin
  select *
    into v_orig
  from public.point_transactions
  where id = p_transaction_id;

  if not found then
    raise exception 'transaction_not_found' using errcode = 'P0002';
  end if;

  select s.id, s.role
    into v_staff
  from public.staff s
  where s.user_id = auth.uid() and s.shop_id = v_orig.shop_id and s.active;

  if not found then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select c.id into v_locked_card_id from public.cards c where c.id = v_orig.card_id for update;

  if v_orig.type = 'reversal' then
    raise exception 'cannot_reverse_reversal' using errcode = 'P0001';
  end if;

  if exists (select 1 from public.point_transactions where reverses_id = p_transaction_id) then
    raise exception 'already_reversed' using errcode = 'P0001';
  end if;

  if v_staff.role = 'cashier' then
    if v_orig.staff_id <> v_staff.id then
      raise exception 'not_own_transaction' using errcode = '42501';
    end if;
    if v_orig.created_at < now() - interval '10 minutes' then
      raise exception 'reversal_window_expired' using errcode = 'P0001';
    end if;
  end if;

  v_points := -v_orig.points;

  select coalesce(sum(points), 0)
    into v_balance
  from public.point_transactions
  where card_id = v_orig.card_id;

  if v_balance + v_points < 0 then
    raise exception 'would_go_negative' using errcode = 'P0001';
  end if;

  insert into public.point_transactions (
    shop_id, card_id, type, points, amount_da, reward_id, staff_id, request_id, reverses_id
  )
  values (
    v_orig.shop_id,
    v_orig.card_id,
    'reversal',
    v_points,
    v_orig.amount_da,
    v_orig.reward_id,
    v_staff.id,
    'reversal:' || p_transaction_id::text,
    p_transaction_id
  )
  returning * into v_tx;

  return jsonb_build_object(
    'id', v_tx.id,
    'type', v_tx.type,
    'points', v_tx.points,
    'amount_da', v_tx.amount_da,
    'reward_id', v_tx.reward_id,
    'reverses_id', v_tx.reverses_id,
    'created_at', v_tx.created_at
  );
end;
$$;

revoke all on function public.register_card(text, text, text) from public, anon, authenticated;
revoke all on function public.get_my_card(text) from public, anon, authenticated;
revoke all on function public.lookup_card(text) from public, anon, authenticated;
revoke all on function public.earn_points(text, integer, text) from public, anon, authenticated;
revoke all on function public.redeem_reward(text, uuid, text, text) from public, anon, authenticated;
revoke all on function public.reverse_transaction(uuid) from public, anon, authenticated;

grant execute on function public.register_card(text, text, text) to anon;
grant execute on function public.get_my_card(text) to anon;
grant execute on function public.lookup_card(text) to authenticated;
grant execute on function public.earn_points(text, integer, text) to authenticated;
grant execute on function public.redeem_reward(text, uuid, text, text) to authenticated;
grant execute on function public.reverse_transaction(uuid) to authenticated;

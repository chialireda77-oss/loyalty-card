create table public.shops (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 60),
  slug text not null unique,
  da_per_point integer not null check (da_per_point > 0),
  max_order_da integer not null check (max_order_da > 0),
  min_earn_interval_minutes integer not null default 60
    check (min_earn_interval_minutes >= 0),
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
  user_id uuid not null references auth.users(id) on delete restrict,
  name text not null check (char_length(name) between 1 and 60),
  card_code text not null unique,
  created_at timestamptz not null default now(),
  unique (shop_id, user_id),
  unique (id, shop_id)
);

create table public.redeem_tokens (
  token text primary key,
  card_id uuid not null references public.cards(id) on delete restrict,
  expires_at timestamptz not null,
  used_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.rewards (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops(id) on delete restrict,
  name text not null check (char_length(name) between 1 and 60),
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
    check (amount_da is null or amount_da > 0),
  constraint point_transactions_request_id_check
    check (
      (
        type = 'reversal'
        and request_id = 'reversal:' || reverses_id::text
      )
      or (
        type in ('earn', 'redeem')
        and request_id ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      )
    )
);

create index point_transactions_card_created_idx
  on public.point_transactions (card_id, created_at desc, id desc);
create index point_transactions_card_earn_idx
  on public.point_transactions (card_id, created_at desc)
  where type = 'earn';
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
create unique index redeem_tokens_one_active_idx
  on public.redeem_tokens (card_id)
  where used_at is null and cancelled_at is null;

alter table public.shops enable row level security;
alter table public.staff enable row level security;
alter table public.cards enable row level security;
alter table public.redeem_tokens enable row level security;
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

create policy point_transactions_select_staff on public.point_transactions
  for select to authenticated
  using (
    exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = point_transactions.shop_id and s.active
    )
  );

revoke all on table
  public.shops,
  public.staff,
  public.cards,
  public.redeem_tokens,
  public.rewards,
  public.point_transactions
  from public, anon, authenticated;

grant select on public.staff to authenticated;
grant select, update (name, da_per_point, max_order_da, min_earn_interval_minutes)
  on public.shops to authenticated;
grant select (id, shop_id, name, card_code, created_at) on public.cards to authenticated;
grant select (id, shop_id, name, cost, active, created_at) on public.rewards to authenticated;
grant insert (shop_id, name, cost, active) on public.rewards to authenticated;
grant update (name, cost, active) on public.rewards to authenticated;
grant select on public.point_transactions to authenticated;

create function public.register_card(p_shop_slug text, p_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop_id uuid;
  v_name text := btrim(coalesce(p_name, ''));
  v_card_code text;
  v_card record;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if char_length(v_name) < 1 or char_length(v_name) > 60 then
    raise exception 'invalid_name' using errcode = '22023';
  end if;

  select id into v_shop_id from public.shops where slug = p_shop_slug;
  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;

  select c.id, c.card_code, c.name
    into v_card
  from public.cards c
  where c.shop_id = v_shop_id and c.user_id = v_user_id;

  if found then
    return jsonb_build_object('card_code', v_card.card_code, 'name', v_card.name);
  end if;

  v_card_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 16));

  insert into public.cards (shop_id, user_id, name, card_code)
  values (v_shop_id, v_user_id, v_name, v_card_code)
  on conflict (shop_id, user_id) do nothing
  returning id, card_code, name into v_card;

  if not found then
    select c.id, c.card_code, c.name
      into v_card
    from public.cards c
    where c.shop_id = v_shop_id and c.user_id = v_user_id;
  end if;

  return jsonb_build_object('card_code', v_card.card_code, 'name', v_card.name);
end;
$$;

create function public.get_my_card(p_shop_slug text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_card record;
  v_balance bigint;
  v_rewards jsonb;
  v_transactions jsonb;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select c.id, c.shop_id, c.card_code, c.name, s.name as shop_name
    into v_card
  from public.cards c
  join public.shops s on s.id = c.shop_id
  where s.slug = p_shop_slug and c.user_id = v_user_id;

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
    'card_code', v_card.card_code,
    'name', v_card.name,
    'shop_name', v_card.shop_name,
    'balance', v_balance,
    'rewards', v_rewards,
    'transactions', v_transactions
  );
end;
$$;

create function public.create_redeem_token(p_shop_slug text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_card record;
  v_locked_card_id uuid;
  v_token text;
  v_expires_at timestamptz;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select c.id, c.shop_id
    into v_card
  from public.cards c
  join public.shops s on s.id = c.shop_id
  where s.slug = p_shop_slug and c.user_id = v_user_id;

  if not found then
    raise exception 'card_not_found' using errcode = 'P0002';
  end if;

  select c.id into v_locked_card_id from public.cards c where c.id = v_card.id for update;

  update public.redeem_tokens
  set cancelled_at = now()
  where card_id = v_card.id
    and used_at is null
    and cancelled_at is null;

  v_token := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  v_expires_at := now() + interval '5 minutes';

  insert into public.redeem_tokens (token, card_id, expires_at)
  values (v_token, v_card.id, v_expires_at);

  return jsonb_build_object('redeem_token', v_token, 'expires_at', v_expires_at);
end;
$$;

create function public.lookup_redeem_token(p_redeem_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_token record;
  v_balance bigint;
  v_rewards jsonb;
begin
  if p_redeem_token is null or btrim(p_redeem_token) = '' then
    raise exception 'invalid_redeem_token' using errcode = 'P0002';
  end if;

  select rt.token, rt.card_id, rt.expires_at, rt.used_at, rt.cancelled_at,
         c.shop_id, c.name
    into v_token
  from public.redeem_tokens rt
  join public.cards c on c.id = rt.card_id
  where rt.token = p_redeem_token;

  if not found then
    raise exception 'invalid_redeem_token' using errcode = 'P0002';
  end if;

  if not exists (
    select 1 from public.staff s
    where s.user_id = auth.uid() and s.shop_id = v_token.shop_id and s.active
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if v_token.cancelled_at is not null then
    raise exception 'invalid_redeem_token' using errcode = 'P0002';
  end if;

  if v_token.used_at is not null then
    raise exception 'redeem_token_used' using errcode = 'P0001';
  end if;

  if v_token.expires_at <= now() then
    raise exception 'redeem_token_expired' using errcode = 'P0001';
  end if;

  select coalesce(sum(points), 0)
    into v_balance
  from public.point_transactions
  where card_id = v_token.card_id;

  select coalesce(
    jsonb_agg(
      jsonb_build_object('id', r.id, 'name', r.name, 'cost', r.cost)
      order by r.cost, r.name, r.id
    ),
    '[]'::jsonb
  )
    into v_rewards
  from public.rewards r
  where r.shop_id = v_token.shop_id and r.active;

  return jsonb_build_object(
    'name', v_token.name,
    'balance', v_balance,
    'rewards', v_rewards
  );
end;
$$;

create function public.get_shop(p_shop_slug text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
begin
  select name into v_name from public.shops where slug = p_shop_slug;
  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('name', v_name);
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

create function public.earn_points(p_card_code text, p_amount_da integer, p_request_id uuid)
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
  if p_request_id is null then
    raise exception 'invalid_request_id' using errcode = '22023';
  end if;

  if p_amount_da is null or p_amount_da <= 0 then
    raise exception 'invalid_amount' using errcode = '22023';
  end if;

  select c.id, c.shop_id, c.user_id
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

  if v_card.user_id = auth.uid() then
    raise exception 'own_card' using errcode = 'P0001';
  end if;

  select sh.da_per_point, sh.max_order_da, sh.min_earn_interval_minutes
    into v_shop
  from public.shops sh
  where sh.id = v_card.shop_id;

  if p_amount_da > v_shop.max_order_da then
    raise exception 'amount_exceeds_max_order' using errcode = '22023';
  end if;

  select c.id into v_locked_card_id from public.cards c where c.id = v_card.id for update;

  v_tx := null;
  select * into v_tx
  from public.point_transactions
  where shop_id = v_card.shop_id and request_id = p_request_id::text;

  if found then
    if v_tx.card_id = v_card.id
      and v_tx.type = 'earn'
      and v_tx.amount_da is not distinct from p_amount_da then
      return jsonb_build_object(
        'id', v_tx.id,
        'type', v_tx.type,
        'points', v_tx.points,
        'amount_da', v_tx.amount_da,
        'reward_id', v_tx.reward_id,
        'reverses_id', v_tx.reverses_id,
        'created_at', v_tx.created_at
      );
    else
      raise exception 'request_id_conflict' using errcode = 'P0001';
    end if;
  end if;

  v_points := p_amount_da / v_shop.da_per_point;
  if v_points = 0 then
    raise exception 'amount_too_small' using errcode = '22023';
  end if;

  if v_shop.min_earn_interval_minutes > 0 then
    if exists (
      select 1
      from public.point_transactions t
      where t.card_id = v_card.id
        and t.type = 'earn'
        and t.created_at > now() - (v_shop.min_earn_interval_minutes * interval '1 minute')
        and not exists (
          select 1
          from public.point_transactions r
          where r.reverses_id = t.id
        )
    ) then
      raise exception 'earn_too_soon' using errcode = 'P0001';
    end if;
  end if;

  v_tx := null;
  insert into public.point_transactions (
    shop_id, card_id, type, points, amount_da, staff_id, request_id
  )
  values (
    v_card.shop_id, v_card.id, 'earn', v_points, p_amount_da, v_staff.id, p_request_id::text
  )
  on conflict (shop_id, request_id) do nothing
  returning * into v_tx;

  if not found then
    select * into v_tx
    from public.point_transactions
    where shop_id = v_card.shop_id and request_id = p_request_id::text;
  end if;

  if v_tx.card_id is distinct from v_card.id
    or v_tx.type is distinct from 'earn'
    or v_tx.amount_da is distinct from p_amount_da then
    raise exception 'request_id_conflict' using errcode = 'P0001';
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
  p_redeem_token text,
  p_reward_id uuid,
  p_request_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_token record;
  v_locked_card_id uuid;
  v_staff record;
  v_reward record;
  v_balance bigint;
  v_tx record;
begin
  if p_request_id is null then
    raise exception 'invalid_request_id' using errcode = '22023';
  end if;

  if p_redeem_token is null or btrim(p_redeem_token) = '' then
    raise exception 'invalid_redeem_token' using errcode = 'P0002';
  end if;

  select rt.token, rt.card_id, rt.expires_at, rt.used_at, rt.cancelled_at,
         c.shop_id, c.user_id
    into v_token
  from public.redeem_tokens rt
  join public.cards c on c.id = rt.card_id
  where rt.token = p_redeem_token;

  if not found then
    raise exception 'invalid_redeem_token' using errcode = 'P0002';
  end if;

  select s.id, s.role
    into v_staff
  from public.staff s
  where s.user_id = auth.uid() and s.shop_id = v_token.shop_id and s.active;

  if not found then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if v_token.user_id = auth.uid() then
    raise exception 'own_card' using errcode = 'P0001';
  end if;

  select c.id into v_locked_card_id from public.cards c where c.id = v_token.card_id for update;

  v_token := null;
  select rt.token, rt.card_id, rt.expires_at, rt.used_at, rt.cancelled_at,
         c.shop_id, c.user_id
    into v_token
  from public.redeem_tokens rt
  join public.cards c on c.id = rt.card_id
  where rt.token = p_redeem_token
  for update of rt;

  if not found then
    raise exception 'invalid_redeem_token' using errcode = 'P0002';
  end if;

  if v_token.user_id = auth.uid() then
    raise exception 'own_card' using errcode = 'P0001';
  end if;

  v_tx := null;
  select * into v_tx
  from public.point_transactions
  where shop_id = v_token.shop_id and request_id = p_request_id::text;

  if found then
    if v_tx.card_id = v_token.card_id
      and v_tx.type = 'redeem'
      and v_tx.reward_id is not distinct from p_reward_id then
      return jsonb_build_object(
        'id', v_tx.id,
        'type', v_tx.type,
        'points', v_tx.points,
        'amount_da', v_tx.amount_da,
        'reward_id', v_tx.reward_id,
        'reverses_id', v_tx.reverses_id,
        'created_at', v_tx.created_at
      );
    else
      raise exception 'request_id_conflict' using errcode = 'P0001';
    end if;
  end if;

  if v_token.cancelled_at is not null then
    raise exception 'invalid_redeem_token' using errcode = 'P0002';
  end if;

  if v_token.used_at is not null then
    raise exception 'redeem_token_used' using errcode = 'P0001';
  end if;

  if v_token.expires_at <= now() then
    raise exception 'redeem_token_expired' using errcode = 'P0001';
  end if;

  select r.id, r.cost, r.active
    into v_reward
  from public.rewards r
  where r.id = p_reward_id and r.shop_id = v_token.shop_id;

  if not found then
    raise exception 'reward_not_found' using errcode = 'P0002';
  end if;

  if not v_reward.active then
    raise exception 'reward_inactive' using errcode = 'P0001';
  end if;

  select coalesce(sum(points), 0)
    into v_balance
  from public.point_transactions
  where card_id = v_token.card_id;

  if v_balance < v_reward.cost then
    raise exception 'insufficient_balance' using errcode = 'P0001';
  end if;

  v_tx := null;
  insert into public.point_transactions (
    shop_id, card_id, type, points, reward_id, staff_id, request_id
  )
  values (
    v_token.shop_id, v_token.card_id, 'redeem', -v_reward.cost, v_reward.id, v_staff.id, p_request_id::text
  )
  on conflict (shop_id, request_id) do nothing
  returning * into v_tx;

  if not found then
    select * into v_tx
    from public.point_transactions
    where shop_id = v_token.shop_id and request_id = p_request_id::text;
  end if;

  if v_tx.card_id is distinct from v_token.card_id
    or v_tx.type is distinct from 'redeem'
    or v_tx.reward_id is distinct from p_reward_id then
    raise exception 'request_id_conflict' using errcode = 'P0001';
  end if;

  update public.redeem_tokens
  set used_at = now()
  where token = p_redeem_token
    and card_id = v_token.card_id
    and used_at is null
    and cancelled_at is null;

  if not found then
    raise exception 'redeem_token_used' using errcode = 'P0001';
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

create function public.list_staff(p_shop_slug text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop_id uuid;
  v_staff jsonb;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select id into v_shop_id from public.shops where slug = p_shop_slug;
  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;

  if not exists (
    select 1 from public.staff s
    where s.user_id = v_user_id and s.shop_id = v_shop_id
      and s.role = 'owner' and s.active
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', s.id,
        'user_id', s.user_id,
        'email', u.email,
        'role', s.role,
        'active', s.active,
        'created_at', s.created_at
      )
      order by s.created_at, s.id
    ),
    '[]'::jsonb
  )
    into v_staff
  from public.staff s
  join auth.users u on u.id = s.user_id
  where s.shop_id = v_shop_id;

  return v_staff;
end;
$$;

create function public.add_cashier(p_shop_slug text, p_email text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop_id uuid;
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_target_user_id uuid;
  v_target_email text;
  v_target record;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if v_email = '' then
    raise exception 'invalid_email' using errcode = '22023';
  end if;

  select id into v_shop_id from public.shops where slug = p_shop_slug;
  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;

  if not exists (
    select 1 from public.staff s
    where s.user_id = v_user_id and s.shop_id = v_shop_id
      and s.role = 'owner' and s.active
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select u.id, u.email
    into v_target_user_id, v_target_email
  from auth.users u
  where lower(u.email) = v_email
    and u.email_confirmed_at is not null
  limit 1;

  if not found then
    raise exception 'user_not_found' using errcode = 'P0002';
  end if;

  v_target := null;
  insert into public.staff (user_id, shop_id, role, active)
  values (v_target_user_id, v_shop_id, 'cashier', true)
  on conflict (user_id, shop_id) do nothing
  returning * into v_target;

  if v_target.id is null then
    raise exception 'already_staff' using errcode = 'P0001';
  end if;

  return jsonb_build_object(
    'id', v_target.id,
    'user_id', v_target.user_id,
    'email', v_target_email,
    'role', v_target.role,
    'active', v_target.active
  );
end;
$$;

create function public.set_staff_active(p_staff_id uuid, p_active boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_target record;
  v_email text;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if p_active is null then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  select s.id, s.user_id, s.shop_id, s.role, s.active
    into v_target
  from public.staff s
  where s.id = p_staff_id;

  if not found then
    raise exception 'staff_not_found' using errcode = 'P0002';
  end if;

  if not exists (
    select 1 from public.staff s
    where s.user_id = v_user_id and s.shop_id = v_target.shop_id
      and s.role = 'owner' and s.active
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if v_target.role = 'owner' then
    if not p_active then
      raise exception 'cannot_deactivate_owner' using errcode = 'P0001';
    end if;
    raise exception 'cannot_change_owner' using errcode = 'P0001';
  end if;

  update public.staff set active = p_active where id = p_staff_id;

  select u.email into v_email from auth.users u where u.id = v_target.user_id;

  return jsonb_build_object(
    'id', v_target.id,
    'user_id', v_target.user_id,
    'email', v_email,
    'role', v_target.role,
    'active', p_active
  );
end;
$$;

revoke all on function public.register_card(text, text) from public, anon, authenticated;
revoke all on function public.get_my_card(text) from public, anon, authenticated;
revoke all on function public.create_redeem_token(text) from public, anon, authenticated;
revoke all on function public.lookup_redeem_token(text) from public, anon, authenticated;
revoke all on function public.get_shop(text) from public, anon, authenticated;
revoke all on function public.lookup_card(text) from public, anon, authenticated;
revoke all on function public.earn_points(text, integer, uuid) from public, anon, authenticated;
revoke all on function public.redeem_reward(text, uuid, uuid) from public, anon, authenticated;
revoke all on function public.reverse_transaction(uuid) from public, anon, authenticated;
revoke all on function public.list_staff(text) from public, anon, authenticated;
revoke all on function public.add_cashier(text, text) from public, anon, authenticated;
revoke all on function public.set_staff_active(uuid, boolean) from public, anon, authenticated;

grant execute on function public.register_card(text, text) to authenticated;
grant execute on function public.get_my_card(text) to authenticated;
grant execute on function public.create_redeem_token(text) to authenticated;
grant execute on function public.lookup_redeem_token(text) to authenticated;
grant execute on function public.get_shop(text) to anon, authenticated;
grant execute on function public.lookup_card(text) to authenticated;
grant execute on function public.earn_points(text, integer, uuid) to authenticated;
grant execute on function public.redeem_reward(text, uuid, uuid) to authenticated;
grant execute on function public.reverse_transaction(uuid) to authenticated;
grant execute on function public.list_staff(text) to authenticated;
grant execute on function public.add_cashier(text, text) to authenticated;
grant execute on function public.set_staff_active(uuid, boolean) to authenticated;

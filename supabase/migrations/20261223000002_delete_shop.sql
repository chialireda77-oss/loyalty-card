alter table public.shops
  add column deleted_at timestamptz;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create function private.shop_is_active(p_shop_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.shops s
    where s.id = p_shop_id and s.deleted_at is null
  );
$$;

revoke all on function private.shop_is_active(uuid) from public, anon, authenticated;
grant execute on function private.shop_is_active(uuid) to authenticated;

drop policy if exists staff_select_own on public.staff;
create policy staff_select_own on public.staff
  for select to authenticated
  using (user_id = auth.uid() and private.shop_is_active(shop_id));

drop policy if exists shops_select_staff on public.shops;
create policy shops_select_staff on public.shops
  for select to authenticated
  using (
    deleted_at is null
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = shops.id and s.active
    )
  );

drop policy if exists shops_update_owner on public.shops;
create policy shops_update_owner on public.shops
  for update to authenticated
  using (
    deleted_at is null
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = shops.id
        and s.role = 'owner' and s.active
    )
  )
  with check (
    deleted_at is null
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = shops.id
        and s.role = 'owner' and s.active
    )
  );

drop policy if exists cards_select_staff on public.cards;
create policy cards_select_staff on public.cards
  for select to authenticated
  using (
    private.shop_is_active(cards.shop_id)
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = cards.shop_id and s.active
    )
  );

drop policy if exists rewards_select_staff on public.rewards;
create policy rewards_select_staff on public.rewards
  for select to authenticated
  using (
    private.shop_is_active(rewards.shop_id)
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id and s.active
    )
  );

drop policy if exists rewards_insert_owner on public.rewards;
create policy rewards_insert_owner on public.rewards
  for insert to authenticated
  with check (
    private.shop_is_active(rewards.shop_id)
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id
        and s.role = 'owner' and s.active
    )
  );

drop policy if exists rewards_update_owner on public.rewards;
create policy rewards_update_owner on public.rewards
  for update to authenticated
  using (
    private.shop_is_active(rewards.shop_id)
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id
        and s.role = 'owner' and s.active
    )
  )
  with check (
    private.shop_is_active(rewards.shop_id)
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = rewards.shop_id
        and s.role = 'owner' and s.active
    )
  );

drop policy if exists point_transactions_select_staff on public.point_transactions;
create policy point_transactions_select_staff on public.point_transactions
  for select to authenticated
  using (
    private.shop_is_active(point_transactions.shop_id)
    and exists (
      select 1 from public.staff s
      where s.user_id = auth.uid() and s.shop_id = point_transactions.shop_id and s.active
    )
  );

create or replace function public.register_card(p_shop_slug text, p_name text)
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

  select id into v_shop_id from public.shops where slug = p_shop_slug and deleted_at is null;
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

create or replace function public.get_my_card(p_shop_slug text)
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
  where s.slug = p_shop_slug and s.deleted_at is null and c.user_id = v_user_id;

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

create or replace function public.get_my_cards()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_cards jsonb;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'shop_name', s.name,
        'shop_slug', s.slug,
        'balance', coalesce(b.balance, 0),
        'rewards', coalesce(r.rewards, '[]'::jsonb)
      )
      order by s.name, s.id
    ),
    '[]'::jsonb
  )
    into v_cards
  from public.cards c
  join public.shops s on s.id = c.shop_id
  left join lateral (
    select sum(pt.points) as balance
    from public.point_transactions pt
    where pt.card_id = c.id
  ) b on true
  left join lateral (
    select jsonb_agg(
      jsonb_build_object('id', rw.id, 'name', rw.name, 'cost', rw.cost)
      order by rw.cost, rw.name, rw.id
    ) as rewards
    from public.rewards rw
    where rw.shop_id = c.shop_id and rw.active
  ) r on true
  where c.user_id = v_user_id and s.deleted_at is null;

  return v_cards;
end;
$$;

create or replace function public.create_redeem_token(p_shop_slug text)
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
  where s.slug = p_shop_slug and s.deleted_at is null and c.user_id = v_user_id;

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

create or replace function public.lookup_redeem_token(p_redeem_token text)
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
  join public.shops sh on sh.id = c.shop_id and sh.deleted_at is null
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

create or replace function public.get_shop(p_shop_slug text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
begin
  select name into v_name from public.shops where slug = p_shop_slug and deleted_at is null;
  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('name', v_name);
end;
$$;

create or replace function public.lookup_card(p_card_code text)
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
  join public.shops sh on sh.id = c.shop_id and sh.deleted_at is null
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

create or replace function public.earn_points(p_card_code text, p_amount_da integer, p_request_id uuid)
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
  join public.shops sh on sh.id = c.shop_id and sh.deleted_at is null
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

  select sh.da_per_point, sh.max_order_da, sh.min_earn_interval_minutes, sh.paid_until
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

  if now() > v_shop.paid_until + interval '3 days' then
    raise exception 'subscription_expired' using errcode = 'P0001';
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

create or replace function public.redeem_reward(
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
  join public.shops sh on sh.id = c.shop_id and sh.deleted_at is null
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
  join public.shops sh on sh.id = c.shop_id and sh.deleted_at is null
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

create or replace function public.reverse_transaction(p_transaction_id uuid)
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
  select t.*
    into v_orig
  from public.point_transactions t
  join public.shops s on s.id = t.shop_id and s.deleted_at is null
  where t.id = p_transaction_id;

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

create or replace function public.list_staff(p_shop_slug text)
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

  select id into v_shop_id from public.shops where slug = p_shop_slug and deleted_at is null;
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

create or replace function public.add_cashier(p_shop_slug text, p_email text)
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

  select id into v_shop_id from public.shops where slug = p_shop_slug and deleted_at is null;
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
    and exists (
      select 1 from auth.identities i
      where i.user_id = u.id and i.provider = 'google'
    )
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

create or replace function public.set_staff_active(p_staff_id uuid, p_active boolean)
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
    select 1 from public.shops s
    where s.id = v_target.shop_id and s.deleted_at is null
  ) then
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

create or replace function public.admin_list_shops()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shops jsonb;
begin
  if v_user_id is null or not exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'shop_id', s.id,
        'shop_name', s.name,
        'shop_slug', s.slug,
        'owner_email', coalesce(oi.email, o.email),
        'paid_until', s.paid_until,
        'trial_started_at', s.trial_started_at,
        'status',
          case
            when s.trial_started_at is null then 'pending'
            when now() > s.paid_until + interval '3 days' then 'expired'
            when now() > s.paid_until then 'grace'
            when not exists (
              select 1 from public.subscription_payments p
              where p.shop_id = s.id and p.voided_at is null
            ) then 'trial'
            else 'active'
          end,
        'days_left',
          case
            when s.trial_started_at is null then null
            else ceil(extract(epoch from (s.paid_until - now())) / 86400)::int
          end,
        'invite_token',
          case when s.trial_started_at is null then oi.token else null end,
        'invite_months',
          case when s.trial_started_at is null then oi.months else null end,
        'invite_monthly_price_da',
          case when s.trial_started_at is null then oi.monthly_price_da else null end,
        'payments', coalesce(pm.payments, '[]'::jsonb),
        'month_total_da', coalesce(pm.month_total_da, 0)
      )
      order by s.name, s.id
    ),
    '[]'::jsonb
  )
    into v_shops
  from public.shops s
  left join public.shop_owner_invites oi on oi.shop_id = s.id
  left join lateral (
    select u.email
    from public.staff st
    join auth.users u on u.id = st.user_id
    where st.shop_id = s.id and st.role = 'owner'
    order by st.active desc, st.created_at, st.id
    limit 1
  ) o on true
  left join lateral (
    select
      coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', p.id,
            'shop_id', p.shop_id,
            'months', p.months,
            'amount_da', p.amount_da,
            'note', p.note,
            'request_id', p.request_id,
            'recorded_by', p.recorded_by,
            'created_at', p.created_at,
            'voided_at', p.voided_at,
            'period_before', p.period_before,
            'period_after', p.period_after
          )
          order by p.created_at desc, p.id desc
        ),
        '[]'::jsonb
      ) as payments,
      coalesce(sum(p.amount_da) filter (
        where p.voided_at is null
          and p.created_at >= date_trunc('month', now())
          and p.created_at < date_trunc('month', now()) + interval '1 month'
      ), 0) as month_total_da
    from public.subscription_payments p
    where p.shop_id = s.id
  ) pm on true
  where s.deleted_at is null;

  return v_shops;
end;
$$;

create or replace function public.admin_record_payment(
  p_shop_id uuid,
  p_months integer,
  p_amount_da integer,
  p_note text,
  p_request_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop record;
  v_payment record;
  v_note text;
  v_period_after timestamptz;
begin
  if v_user_id is null or not exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if p_request_id is null then
    raise exception 'invalid_request_id' using errcode = '22023';
  end if;

  if p_months is null or p_months <= 0 then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  if p_amount_da is null or p_amount_da <= 0 then
    raise exception 'invalid_amount' using errcode = '22023';
  end if;

  v_note := nullif(btrim(coalesce(p_note, '')), '');
  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(p_request_id::text, 0));

  select * into v_shop
  from public.shops
  where id = p_shop_id and deleted_at is null
  for update;

  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;

  if v_shop.trial_started_at is null then
    raise exception 'shop_not_started' using errcode = 'P0001';
  end if;

  select * into v_payment
  from public.subscription_payments
  where request_id = p_request_id;

  if found then
    return jsonb_build_object(
      'id', v_payment.id,
      'shop_id', v_payment.shop_id,
      'months', v_payment.months,
      'amount_da', v_payment.amount_da,
      'note', v_payment.note,
      'request_id', v_payment.request_id,
      'recorded_by', v_payment.recorded_by,
      'created_at', v_payment.created_at,
      'voided_at', v_payment.voided_at,
      'period_before', v_payment.period_before,
      'period_after', v_payment.period_after
    );
  end if;

  v_period_after := greatest(now(), v_shop.paid_until) + (p_months * interval '1 month');

  update public.shops
  set paid_until = v_period_after
  where id = p_shop_id;

  insert into public.subscription_payments (
    shop_id, months, amount_da, note, request_id, recorded_by, period_before, period_after
  )
  values (
    p_shop_id, p_months, p_amount_da, v_note, p_request_id, v_user_id,
    v_shop.paid_until, v_period_after
  )
  returning * into v_payment;

  return jsonb_build_object(
    'id', v_payment.id,
    'shop_id', v_payment.shop_id,
    'months', v_payment.months,
    'amount_da', v_payment.amount_da,
    'note', v_payment.note,
    'request_id', v_payment.request_id,
    'recorded_by', v_payment.recorded_by,
    'created_at', v_payment.created_at,
    'voided_at', v_payment.voided_at,
    'period_before', v_payment.period_before,
    'period_after', v_payment.period_after
  );
end;
$$;

create or replace function public.admin_void_payment(p_payment_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop_id uuid;
  v_locked_shop_id uuid;
  v_payment record;
begin
  if v_user_id is null or not exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select p.shop_id into v_shop_id
  from public.subscription_payments p
  join public.shops s on s.id = p.shop_id and s.deleted_at is null
  where p.id = p_payment_id;

  if not found then
    raise exception 'payment_not_found' using errcode = 'P0002';
  end if;

  select s.id into v_locked_shop_id
  from public.shops s
  where s.id = v_shop_id and s.deleted_at is null
  for update;

  if not found then
    raise exception 'payment_not_found' using errcode = 'P0002';
  end if;

  select * into v_payment
  from public.subscription_payments p
  where p.id = p_payment_id
  for update;

  if not found then
    raise exception 'payment_not_found' using errcode = 'P0002';
  end if;

  if v_payment.voided_at is not null then
    raise exception 'payment_already_voided' using errcode = 'P0001';
  end if;

  if exists (
    select 1
    from public.subscription_payments p
    where p.shop_id = v_payment.shop_id
      and p.voided_at is null
      and p.id <> v_payment.id
      and (
        p.created_at > v_payment.created_at
        or (p.created_at = v_payment.created_at and p.id > v_payment.id)
      )
  ) then
    raise exception 'not_latest_payment' using errcode = 'P0001';
  end if;

  update public.subscription_payments
  set voided_at = now()
  where id = p_payment_id
  returning * into v_payment;

  update public.shops
  set paid_until = v_payment.period_before
  where id = v_payment.shop_id;

  return jsonb_build_object(
    'id', v_payment.id,
    'shop_id', v_payment.shop_id,
    'months', v_payment.months,
    'amount_da', v_payment.amount_da,
    'note', v_payment.note,
    'request_id', v_payment.request_id,
    'recorded_by', v_payment.recorded_by,
    'created_at', v_payment.created_at,
    'voided_at', v_payment.voided_at,
    'period_before', v_payment.period_before,
    'period_after', v_payment.period_after
  );
end;
$$;

create or replace function public.get_subscription(p_shop_slug text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop record;
  v_status text;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select s.id, s.paid_until
    into v_shop
  from public.shops s
  where s.slug = p_shop_slug and s.deleted_at is null;

  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;

  if not exists (
    select 1
    from public.staff st
    where st.user_id = v_user_id
      and st.shop_id = v_shop.id
      and st.role = 'owner'
      and st.active
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  v_status := case
    when now() > v_shop.paid_until + interval '3 days' then 'expired'
    when now() > v_shop.paid_until then 'grace'
    when not exists (
      select 1 from public.subscription_payments p
      where p.shop_id = v_shop.id and p.voided_at is null
    ) then 'trial'
    else 'active'
  end;

  return jsonb_build_object(
    'paid_until', v_shop.paid_until,
    'status', v_status,
    'days_left', ceil(extract(epoch from (v_shop.paid_until - now())) / 86400)::int
  );
end;
$$;

create or replace function public.admin_reset_invite_token(p_shop_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop record;
  v_invite record;
  v_token text;
begin
  if v_user_id is null or not exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select * into v_shop
  from public.shops s
  where s.id = p_shop_id and s.deleted_at is null
  for update;

  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;

  select * into v_invite
  from public.shop_owner_invites oi
  where oi.shop_id = p_shop_id
  for update;

  if not found then
    raise exception 'invite_not_found' using errcode = 'P0002';
  end if;

  if v_invite.claimed_at is not null then
    raise exception 'invite_claimed' using errcode = 'P0001';
  end if;

  loop
    v_token := replace(gen_random_uuid()::text, '-', '')
      || replace(gen_random_uuid()::text, '-', '');
    exit when not exists (
      select 1 from public.shop_owner_invites oi where oi.token = v_token
    );
  end loop;

  update public.shop_owner_invites
  set token = v_token
  where shop_id = p_shop_id;

  return jsonb_build_object(
    'shop_id', v_shop.id,
    'shop_name', v_shop.name,
    'shop_slug', v_shop.slug,
    'invite_token', v_token,
    'invite_months', v_invite.months,
    'invite_monthly_price_da', v_invite.monthly_price_da
  );
end;
$$;

create or replace function public.get_claim_invite(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_invite record;
begin
  if auth.uid() is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if p_token is null or btrim(p_token) = '' then
    raise exception 'invalid_link' using errcode = 'P0002';
  end if;

  select s.name as shop_name, s.slug as shop_slug,
         oi.months, oi.monthly_price_da
    into v_invite
  from public.shop_owner_invites oi
  join public.shops s on s.id = oi.shop_id
  where oi.token = p_token
    and oi.claimed_at is null
    and s.deleted_at is null;

  if not found then
    raise exception 'invalid_link' using errcode = 'P0002';
  end if;

  return jsonb_build_object(
    'shop_name', v_invite.shop_name,
    'shop_slug', v_invite.shop_slug,
    'months', v_invite.months,
    'monthly_price_da', v_invite.monthly_price_da
  );
end;
$$;

create or replace function public.claim_shop(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop_id uuid;
  v_shop record;
  v_invite record;
  v_staff record;
  v_now timestamptz := now();
  v_period_after timestamptz;
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if not exists (
    select 1 from auth.identities i
    where i.user_id = v_user_id and i.provider = 'google'
  ) then
    raise exception 'invalid_link' using errcode = 'P0002';
  end if;

  if exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'invalid_link' using errcode = 'P0002';
  end if;

  if p_token is null or btrim(p_token) = '' then
    raise exception 'invalid_link' using errcode = 'P0002';
  end if;

  select oi.shop_id into v_shop_id
  from public.shop_owner_invites oi
  where oi.token = p_token;

  if not found then
    raise exception 'invalid_link' using errcode = 'P0002';
  end if;

  select s.id, s.name, s.slug, s.trial_started_at, s.paid_until
    into v_shop
  from public.shops s
  where s.id = v_shop_id and s.deleted_at is null
  for update;

  if not found then
    raise exception 'invalid_link' using errcode = 'P0002';
  end if;

  select * into v_invite
  from public.shop_owner_invites oi
  where oi.shop_id = v_shop_id and oi.token = p_token
  for update;

  if not found then
    raise exception 'invalid_link' using errcode = 'P0002';
  end if;

  if v_invite.claimed_at is not null then
    select * into v_staff
    from public.staff st
    where st.user_id = v_user_id and st.shop_id = v_shop.id;

    if not found or v_staff.role <> 'owner' or not v_staff.active then
      raise exception 'invalid_link' using errcode = 'P0002';
    end if;

    return jsonb_build_object(
      'shop_slug', v_shop.slug,
      'shop_name', v_shop.name,
      'trial_started_at', v_shop.trial_started_at,
      'paid_until', v_shop.paid_until,
      'already_claimed', true
    );
  end if;

  v_period_after := v_now + (v_invite.months * interval '1 month');

  update public.shops
  set trial_started_at = v_now,
      paid_until = v_period_after
  where id = v_shop.id;

  insert into public.staff (user_id, shop_id, role, active)
  values (v_user_id, v_shop.id, 'owner', true)
  on conflict (user_id, shop_id) do update
  set role = 'owner', active = true;

  update public.shop_owner_invites
  set claimed_at = v_now
  where shop_id = v_shop.id;

  if v_invite.monthly_price_da > 0 then
    insert into public.subscription_payments (
      shop_id, months, amount_da, note, request_id, recorded_by,
      period_before, period_after, created_at
    )
    values (
      v_shop.id,
      v_invite.months,
      v_invite.months * v_invite.monthly_price_da,
      'Activation',
      gen_random_uuid(),
      coalesce(v_invite.created_by, v_user_id),
      v_now,
      v_period_after,
      clock_timestamp()
    );
  end if;

  return jsonb_build_object(
    'shop_slug', v_shop.slug,
    'shop_name', v_shop.name,
    'trial_started_at', v_now,
    'paid_until', v_period_after,
    'already_claimed', false
  );
end;
$$;

create function public.admin_delete_shop(p_shop_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_shop record;
begin
  if v_user_id is null or not exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select * into v_shop
  from public.shops s
  where s.id = p_shop_id
  for update;

  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
  end if;

  if v_shop.deleted_at is null then
    update public.shops
    set deleted_at = now()
    where id = p_shop_id
    returning * into v_shop;
  end if;

  return jsonb_build_object(
    'shop_id', v_shop.id,
    'deleted_at', v_shop.deleted_at
  );
end;
$$;

create function public.admin_month_total()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_total bigint;
begin
  if v_user_id is null or not exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select coalesce(sum(p.amount_da), 0)
    into v_total
  from public.subscription_payments p
  where p.voided_at is null
    and p.created_at >= date_trunc('month', now())
    and p.created_at < date_trunc('month', now()) + interval '1 month';

  return jsonb_build_object('month_total_da', v_total);
end;
$$;

revoke all on function public.admin_delete_shop(uuid) from public, anon, authenticated;
revoke all on function public.admin_month_total() from public, anon, authenticated;
grant execute on function public.admin_delete_shop(uuid) to authenticated;
grant execute on function public.admin_month_total() to authenticated;

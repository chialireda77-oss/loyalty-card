alter table public.shops
  add column paid_until timestamptz not null default (now() + interval '1 month');

create table public.platform_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.platform_admins enable row level security;
revoke all on table public.platform_admins from public, anon, authenticated;

create table public.subscription_payments (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops(id) on delete restrict,
  months integer not null check (months > 0),
  amount_da integer not null check (amount_da > 0),
  note text check (note is null or char_length(note) <= 500),
  request_id uuid not null unique,
  recorded_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default clock_timestamp(),
  voided_at timestamptz,
  period_before timestamptz not null,
  period_after timestamptz not null,
  constraint subscription_payments_period_check check (period_after > period_before)
);

create index subscription_payments_shop_created_idx
  on public.subscription_payments (shop_id, created_at desc, id desc);
create index subscription_payments_recorded_by_idx
  on public.subscription_payments (recorded_by);
create index subscription_payments_created_idx
  on public.subscription_payments (created_at desc);

alter table public.subscription_payments enable row level security;
revoke all on table public.subscription_payments from public, anon, authenticated;

create function public.block_subscription_payment_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  raise exception 'payments_cannot_be_deleted' using errcode = 'P0001';
end;
$$;

revoke all on function public.block_subscription_payment_delete() from public, anon, authenticated;

create trigger subscription_payments_no_delete
  before delete on public.subscription_payments
  for each row execute function public.block_subscription_payment_delete();

create function public.admin_list_shops()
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
        'owner_email', o.email,
        'paid_until', s.paid_until,
        'status',
          case
            when now() > s.paid_until + interval '3 days' then 'expired'
            when now() > s.paid_until then 'grace'
            when not exists (
              select 1 from public.subscription_payments p
              where p.shop_id = s.id and p.voided_at is null
            ) then 'trial'
            else 'active'
          end,
        'days_left', ceil(extract(epoch from (s.paid_until - now())) / 86400)::int,
        'payments', coalesce(pm.payments, '[]'::jsonb),
        'month_total_da', coalesce(pm.month_total_da, 0)
      )
      order by s.name, s.id
    ),
    '[]'::jsonb
  )
    into v_shops
  from public.shops s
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
  ) pm on true;

  return v_shops;
end;
$$;

create function public.admin_record_payment(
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
  where id = p_shop_id
  for update;

  if not found then
    raise exception 'shop_not_found' using errcode = 'P0002';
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

create function public.admin_void_payment(p_payment_id uuid)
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
  where p.id = p_payment_id;

  if not found then
    raise exception 'payment_not_found' using errcode = 'P0002';
  end if;

  select s.id into v_locked_shop_id
  from public.shops s
  where s.id = v_shop_id
  for update;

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

create function public.get_subscription(p_shop_slug text)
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
  where s.slug = p_shop_slug;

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

revoke all on function public.admin_list_shops() from public, anon, authenticated;
revoke all on function public.admin_record_payment(uuid, integer, integer, text, uuid) from public, anon, authenticated;
revoke all on function public.admin_void_payment(uuid) from public, anon, authenticated;
revoke all on function public.get_subscription(text) from public, anon, authenticated;
revoke all on function public.earn_points(text, integer, uuid) from public, anon, authenticated;

grant execute on function public.admin_list_shops() to authenticated;
grant execute on function public.admin_record_payment(uuid, integer, integer, text, uuid) to authenticated;
grant execute on function public.admin_void_payment(uuid) to authenticated;
grant execute on function public.get_subscription(text) to authenticated;
grant execute on function public.earn_points(text, integer, uuid) to authenticated;

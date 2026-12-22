alter table public.shops
  add column trial_started_at timestamptz;

update public.shops
set trial_started_at = created_at
where trial_started_at is null;

create table public.shop_owner_invites (
  shop_id uuid primary key references public.shops(id) on delete restrict,
  email text not null check (
    email = lower(email)
    and char_length(email) between 3 and 320
  ),
  claimed_at timestamptz,
  created_at timestamptz not null default now()
);

alter table public.shop_owner_invites enable row level security;
revoke all on table public.shop_owner_invites from public, anon, authenticated;

create function public.admin_create_shop(
  p_name text,
  p_slug text,
  p_owner_email text,
  p_da_per_point integer,
  p_max_order_da integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_name text := btrim(coalesce(p_name, ''));
  v_slug text := btrim(coalesce(p_slug, ''));
  v_email text := lower(btrim(coalesce(p_owner_email, '')));
  v_shop record;
begin
  if v_user_id is null or not exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if char_length(v_name) < 1 or char_length(v_name) > 60 then
    raise exception 'invalid_name' using errcode = '22023';
  end if;

  if v_slug !~ '^[a-z0-9-]{3,40}$' then
    raise exception 'invalid_slug' using errcode = '22023';
  end if;

  if v_email = ''
    or v_email !~ '^[^@\s]+@[^@\s]+$'
    or char_length(v_email) > 320 then
    raise exception 'invalid_email' using errcode = '22023';
  end if;

  if p_da_per_point is null or p_da_per_point <= 0 then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  if p_max_order_da is null or p_max_order_da <= 0 then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  insert into public.shops (name, slug, da_per_point, max_order_da)
  values (v_name, v_slug, p_da_per_point, p_max_order_da)
  on conflict (slug) do nothing
  returning * into v_shop;

  if not found then
    raise exception 'slug_taken' using errcode = 'P0001';
  end if;

  insert into public.shop_owner_invites (shop_id, email)
  values (v_shop.id, v_email);

  return jsonb_build_object(
    'id', v_shop.id,
    'name', v_shop.name,
    'slug', v_shop.slug,
    'owner_email', v_email,
    'da_per_point', v_shop.da_per_point,
    'max_order_da', v_shop.max_order_da
  );
end;
$$;

create function public.admin_set_owner_email(p_shop_id uuid, p_email text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_shop_id uuid;
  v_invite record;
begin
  if v_user_id is null or not exists (
    select 1 from public.platform_admins a where a.user_id = v_user_id
  ) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if v_email = ''
    or v_email !~ '^[^@\s]+@[^@\s]+$'
    or char_length(v_email) > 320 then
    raise exception 'invalid_email' using errcode = '22023';
  end if;

  select s.id into v_shop_id
  from public.shops s
  where s.id = p_shop_id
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

  update public.shop_owner_invites
  set email = v_email
  where shop_id = p_shop_id;

  return jsonb_build_object('shop_id', p_shop_id, 'email', v_email);
end;
$$;

create function public.claim_shop(p_shop_slug text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text;
  v_confirmed_at timestamptz;
  v_shop record;
  v_invite record;
  v_staff record;
  v_now timestamptz := now();
begin
  if v_user_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select lower(u.email), u.email_confirmed_at
    into v_email, v_confirmed_at
  from auth.users u
  where u.id = v_user_id;

  if not found or v_email is null or v_confirmed_at is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select s.id, s.name, s.slug, s.trial_started_at, s.paid_until
    into v_shop
  from public.shops s
  where s.slug = p_shop_slug
  for update;

  if not found then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select * into v_invite
  from public.shop_owner_invites oi
  where oi.shop_id = v_shop.id
  for update;

  if not found or v_invite.email <> v_email then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if v_invite.claimed_at is not null then
    select * into v_staff
    from public.staff st
    where st.user_id = v_user_id and st.shop_id = v_shop.id;

    if not found or v_staff.role <> 'owner' or not v_staff.active then
      raise exception 'not_authorized' using errcode = '42501';
    end if;

    return jsonb_build_object(
      'shop_slug', v_shop.slug,
      'shop_name', v_shop.name,
      'trial_started_at', v_shop.trial_started_at,
      'paid_until', v_shop.paid_until,
      'already_claimed', true
    );
  end if;

  update public.shops
  set trial_started_at = v_now,
      paid_until = v_now + interval '1 month'
  where id = v_shop.id;

  insert into public.staff (user_id, shop_id, role, active)
  values (v_user_id, v_shop.id, 'owner', true)
  on conflict (user_id, shop_id) do update
  set role = 'owner', active = true;

  update public.shop_owner_invites
  set claimed_at = v_now
  where shop_id = v_shop.id;

  return jsonb_build_object(
    'shop_slug', v_shop.slug,
    'shop_name', v_shop.name,
    'trial_started_at', v_now,
    'paid_until', v_now + interval '1 month',
    'already_claimed', false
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
  ) pm on true;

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
  where id = p_shop_id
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

revoke all on function public.admin_create_shop(text, text, text, integer, integer) from public, anon, authenticated;
revoke all on function public.admin_set_owner_email(uuid, text) from public, anon, authenticated;
revoke all on function public.claim_shop(text) from public, anon, authenticated;
revoke all on function public.admin_list_shops() from public, anon, authenticated;
revoke all on function public.admin_record_payment(uuid, integer, integer, text, uuid) from public, anon, authenticated;

grant execute on function public.admin_create_shop(text, text, text, integer, integer) to authenticated;
grant execute on function public.admin_set_owner_email(uuid, text) to authenticated;
grant execute on function public.claim_shop(text) to authenticated;
grant execute on function public.admin_list_shops() to authenticated;
grant execute on function public.admin_record_payment(uuid, integer, integer, text, uuid) to authenticated;

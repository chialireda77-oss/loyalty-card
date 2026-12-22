alter table public.shop_owner_invites
  alter column email drop not null,
  add column token text,
  add column months integer not null default 1,
  add column monthly_price_da integer not null default 0,
  add column created_by uuid references auth.users(id) on delete restrict;

alter table public.shop_owner_invites
  add constraint shop_owner_invites_months_check check (months between 1 and 36),
  add constraint shop_owner_invites_monthly_price_da_check check (monthly_price_da >= 0),
  add constraint shop_owner_invites_token_check check (
    token is null or token ~ '^[a-f0-9]{64}$'
  );

update public.shop_owner_invites
set token = replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '')
where claimed_at is null and token is null;

alter table public.shop_owner_invites
  add constraint shop_owner_invites_token_key unique (token);

drop function public.admin_set_owner_email(uuid, text);
drop function public.admin_create_shop(text, text, text, integer, integer);
drop function public.claim_shop(text);

create function public.admin_create_shop(
  p_name text,
  p_months integer,
  p_monthly_price_da integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_name text := btrim(coalesce(p_name, ''));
  v_base text;
  v_slug text;
  v_suffix integer := 1;
  v_token text;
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

  if p_months is null or p_months < 1 or p_months > 36 then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  if p_monthly_price_da is null or p_monthly_price_da < 0 then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  v_base := lower(v_name);
  v_base := translate(
    v_base,
    'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ',
    'aaaaaaceeeeiiiinooooouuuuyy'
  );
  v_base := regexp_replace(v_base, '[^a-z0-9]+', '-', 'g');
  v_base := btrim(left(v_base, 30), '-');
  if char_length(v_base) < 3 then
    v_base := 'shop';
  end if;

  v_slug := v_base;
  while exists (select 1 from public.shops s where s.slug = v_slug) loop
    v_suffix := v_suffix + 1;
    v_slug := btrim(left(v_base, 40 - char_length(v_suffix::text) - 1), '-')
      || '-' || v_suffix::text;
  end loop;

  loop
    v_token := replace(gen_random_uuid()::text, '-', '')
      || replace(gen_random_uuid()::text, '-', '');
    exit when not exists (
      select 1 from public.shop_owner_invites oi where oi.token = v_token
    );
  end loop;

  insert into public.shops (name, slug, da_per_point, max_order_da)
  values (v_name, v_slug, 10, 5000)
  returning * into v_shop;

  insert into public.shop_owner_invites (
    shop_id, email, token, months, monthly_price_da, created_by
  )
  values (
    v_shop.id, null, v_token, p_months, p_monthly_price_da, v_user_id
  );

  return jsonb_build_object(
    'shop_id', v_shop.id,
    'shop_name', v_shop.name,
    'shop_slug', v_shop.slug,
    'invite_token', v_token,
    'invite_months', p_months,
    'invite_monthly_price_da', p_monthly_price_da,
    'da_per_point', v_shop.da_per_point,
    'max_order_da', v_shop.max_order_da
  );
end;
$$;

create function public.admin_reset_invite_token(p_shop_id uuid)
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

create function public.get_claim_invite(p_token text)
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
    and oi.claimed_at is null;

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

create function public.claim_shop(p_token text)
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
  where s.id = v_shop_id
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
  ) pm on true;

  return v_shops;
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

revoke all on function public.admin_create_shop(text, integer, integer) from public, anon, authenticated;
revoke all on function public.admin_reset_invite_token(uuid) from public, anon, authenticated;
revoke all on function public.claim_shop(text) from public, anon, authenticated;
revoke all on function public.get_claim_invite(text) from public, anon, authenticated;
revoke all on function public.admin_list_shops() from public, anon, authenticated;
revoke all on function public.add_cashier(text, text) from public, anon, authenticated;

grant execute on function public.admin_create_shop(text, integer, integer) to authenticated;
grant execute on function public.admin_reset_invite_token(uuid) to authenticated;
grant execute on function public.claim_shop(text) to authenticated;
grant execute on function public.get_claim_invite(text) to authenticated;
grant execute on function public.admin_list_shops() to authenticated;
grant execute on function public.add_cashier(text, text) to authenticated;

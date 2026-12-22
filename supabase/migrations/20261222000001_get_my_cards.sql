create function public.get_my_cards()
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
  where c.user_id = v_user_id;

  return v_cards;
end;
$$;

revoke all on function public.get_my_cards() from public, anon, authenticated;
grant execute on function public.get_my_cards() to authenticated;

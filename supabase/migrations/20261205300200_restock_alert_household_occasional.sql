-- تنبيه «محتاجه وقريب»: المرشحين بقوا زي «هيخلص إمتى؟»: مخزن وقايمة البيت (نفس اللي العضو شايفه بالـRLS)،
-- والأصناف اللي على فترات (zad_item_is_occasional) مابتطلعش من المخزن. باقي الدالة زي 20261123120000 حرفياً.

create or replace function public.zad_restock_alert_candidates(p_limit integer default 500)
returns table (
  user_id uuid,
  country text,
  tz text,
  lat numeric,
  lng numeric,
  sleep_bed text,
  sleep_wake text,
  muted boolean,
  broke boolean,
  sent_today integer,
  needed text[]
)
language plpgsql stable security definer set search_path = public as $$
begin
  return query
  select u.id,
         upper(u.country),
         public.zad_market_timezone(u.country),
         round(u.last_lat::numeric, 2),
         round(u.last_lon::numeric, 2),
         u.sleep_bed::text,
         u.sleep_wake::text,
         exists (select 1 from public.zad_memory m
                  where m.user_id = u.id and m.subject_kind = 'restock_alert' and m.suppress_until > now()),
         exists (select 1 from public.zad_broke_mode b
                  where b.user_id = u.id and b.ended_at is null and b.ends_at > now()),
         (select count(*)::int from public.zad_restock_alert_log l
           where l.user_id = u.id and l.sent_at > now() - interval '20 hours'),
         n.items
    from public.zad_users u
    cross join lateral (
      select coalesce(array_agg(x.name order by x.name), '{}') as items
        from (
          select distinct left(btrim(i.item_name), 60) as name
            from public.zad_inventory i
           where (i.user_id = u.id or i.family_id in (select m.family_id from public.family_members m where m.user_id = u.id))
             and i.item_name is not null and btrim(i.item_name) <> ''
             and i.quantity <= greatest(coalesce(i.low_stock_threshold, 0), 0)
             -- حاجة على فترات مش «ناقصة» لمجرد إنها خلصت؛ لو اتكتبت في القايمة بتتنبّه من الفرع التاني.
             and not public.zad_item_is_occasional(u.id, i.item_name)
          union
          select distinct left(btrim(s.item_name), 60)
            from public.zad_shopping_list s
           where (s.user_id = u.id or s.family_id in (select m.family_id from public.family_members m where m.user_id = u.id))
             and not coalesce(s.is_purchased, false) and btrim(s.item_name) <> ''
        ) x
       where not exists (select 1 from public.zad_restock_alert_log l
                          where l.user_id = u.id and l.item_key = lower(x.name)
                            and l.sent_at > now() - interval '3 days')
    ) n
   where u.country is not null
     and u.last_lat is not null and u.last_lon is not null
     and u.last_location_at > now() - interval '14 days'
     and cardinality(n.items) > 0
   order by u.id
   limit least(greatest(coalesce(p_limit, 500), 1), 2000);
end;
$$;
revoke all on function public.zad_restock_alert_candidates(integer) from public, anon, authenticated;
grant execute on function public.zad_restock_alert_candidates(integer) to service_role;

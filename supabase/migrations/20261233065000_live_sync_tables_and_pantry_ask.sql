-- عيبين ظهروا في لوج المحاكي 50361071719:
-- ١) التطبيق بيسمع كل جداوله على قناة Realtime واحدة (live_sync.dart)، وخمسة منها ماكانوش في supabase_realtime.
--    جدول واحد ناقص بيرجّع channelError للقناة كلها، فالتحديث الحي كان بيقف لكل الجداول. الـRLS بتاع كل جدول زي ما هو.
-- ٢) zad_pantry_learning: صنف ميعاد تنبؤه جه ومالوش معدل كان بيكتب رهان بـconfidence فاضي (23502) فالدالة كلها بتقع.
-- الرجوع: alter publication supabase_realtime drop table <الجدول>؛ ونسخة الدالة في 20261231910000.

do $$
declare
  t text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    raise notice 'supabase_realtime publication missing — nothing to do';
    return;
  end if;
  foreach t in array array['zad_home_state', 'zad_appointments', 'zad_household_members', 'zad_family_shares', 'zad_memory'] loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end
$$;

create or replace function public.zad_pantry_learning()
returns table (
  item_id uuid,
  item_name text,
  days_left numeric,
  confidence text,
  stagnant boolean,
  ask boolean
)
language plpgsql
volatile
security definer
set search_path = public
as $$
#variable_conflict use_column
declare
  v_me uuid := auth.uid();
  v_today date;
begin
  if v_me is null then
    raise exception 'not_authenticated';
  end if;

  select (now() at time zone coalesce(public.zad_market_timezone(u.country), 'Africa/Cairo'))::date
    into v_today
    from public.zad_users u where u.id = v_me;
  v_today := coalesce(v_today, (now() at time zone 'Africa/Cairo')::date);

  return query
  with home as (
    select v_me as uid
    union
    select m.user_id from public.family_members m
     where m.family_id in (select public.get_my_family_ids()) and m.user_id is not null
  ),
  judged as (
    select i.id, i.item_name, i.quantity, i.restock_mode, i.created_at, r.days_left, r.confidence,
           private.zad_product_canonical_for(v_me, i.item_name) as canon
      from private.zad_pantry_runout(v_me) r
      join public.zad_inventory i on i.id = r.item_id
  ),
  obs as (
    select o.item_name, o.observed_at,
           o.qty < lag(o.qty) over (partition by o.user_id, o.item_name order by o.observed_at, o.created_at, o.id) as dropped
      from public.zad_inventory_observations o
     where o.user_id in (select uid from home)
  ),
  activity as (
    select judged.id, max(obs.observed_at) as last_at, coalesce(bool_or(obs.dropped), false) as used
      from judged join obs on obs.item_name in (judged.canon, judged.item_name)
     group by judged.id
  ),
  out as (
    select j.id, j.item_name, j.days_left, j.confidence,
           (j.quantity > 0
             and coalesce(a.last_at, j.created_at, now()) < now() - interval '30 days'
             and not coalesce(a.used, false)) as stagnant,
           (j.quantity > 0
             and j.restock_mode is distinct from 'occasional'
             and (
               coalesce(j.days_left <= 2, false)
               -- ميعاد تنبؤ «هيخلص» المفتوح جه ومفيش قراية بعده: من غير السؤال ده التنبؤ بيتقفل unknown.
               or exists (
                 select 1 from public.zad_forecasts f
                  where f.user_id = v_me and f.kind = 'runs_out' and f.settled_at is null
                    and f.made_at + make_interval(days => f.predicted::int) <= now()
                    and public.zad_inventory_name_key(f.subject) = public.zad_inventory_name_key(j.item_name)
                    and not exists (
                      select 1 from public.zad_inventory_observations o
                       where o.user_id = v_me and o.source <> 'purchase'
                         and o.observed_at >= f.made_at + make_interval(days => f.predicted::int)
                         and public.zad_inventory_name_key(o.item_name) = public.zad_inventory_name_key(f.subject))
               )
             )
             and not exists (
               select 1 from public.zad_pantry_bets b
                where b.user_id in (select uid from home) and b.item_id = j.id
                  and ((b.answer = 'still_have' and b.answered_at > now() - interval '3 days')
                       or (b.asked_on = v_today and b.answer is not null))
             )) as ask
      from judged j
      left join activity a on a.id = j.id
  ),
  -- صنف من غير تنبؤ بيتسأل من غير رهان (إجابته بتتسجل 'unasked'). رهان للي هيتسأل فعلاً بس: الموبايل بيعرض أقرب اتنين (20261114200000).
  bets as (
    insert into public.zad_pantry_bets (user_id, item_id, item_name, asked_on, predicted_days_left, confidence)
    select v_me, o.id, o.item_name, v_today, o.days_left, o.confidence
      from out o where o.ask and o.confidence is not null
     order by o.days_left asc nulls last, o.item_name
     limit 2
    on conflict on constraint zad_pantry_bets_one_a_day do nothing
    returning 1
  )
  select o.id, o.item_name, o.days_left, o.confidence, o.stagnant, o.ask
    from out o
   order by o.ask desc, o.days_left asc nulls last, o.item_name;
end;
$$;

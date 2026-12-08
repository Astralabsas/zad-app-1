-- تعريف واحد لـ«فاضل كام يوم على ما الصنف يخلص» (خطة v2 بند ١.٥). كان التطبيق (zad_pantry_learning) والعقل
-- والبوت كل واحد بيحسبه بطريقته. الحساب نفسه من غير تغيير، اتنقل لدالة واحدة بمعامل المستخدم:
-- rate_override_per_day، وإلا المعدل المقاس (zad_consumption)، وإلا private.zad_pantry_prior_days، وبعدين سقف
-- العمر بعد الفتح. النطاق: أصناف المستخدم وأصناف عيلته. السيرفر بياخدها من zad_pantry_runout_for (service_role بس).

create or replace function private.zad_pantry_runout(p_user uuid)
returns table (item_id uuid, item_name text, days_left numeric, confidence text)
language sql
stable
security definer
set search_path = public
as $$
  with fam as (
    select f.family_id from public.family_members f where f.user_id = p_user
  ),
  home as (
    select p_user as uid
    union
    select m.user_id from public.family_members m
     where m.family_id in (select family_id from fam) and m.user_id is not null
  ),
  inv as (
    select i.id, i.item_name, i.quantity, i.rate_override_per_day,
           private.zad_pantry_opened_left(i.opened_at, i.opened_life_days) as opened_left,
           private.zad_product_canonical_for(p_user, i.item_name) as canon
      from public.zad_inventory i
     where i.user_id = p_user
        or (i.family_id is not null and i.family_id in (select family_id from fam))
     limit 400
  ),
  rate as (
    select inv.id,
           max(c.avg_daily_qty) filter (where c.avg_daily_qty > 0) as avg_daily_qty,
           bool_or(c.rate_known and c.avg_daily_qty > 0) as known
      from inv
      join public.zad_consumption c
        on c.user_id in (select uid from home) and c.item_name in (inv.canon, inv.item_name)
     group by inv.id
  ),
  prior as (
    select p.item_id, p.days_left from private.zad_pantry_prior_days(p_user) p
  ),
  rated as (
    select inv.id, inv.item_name, inv.opened_left,
           case when inv.rate_override_per_day > 0 then round((inv.quantity / inv.rate_override_per_day), 1)
                when r.avg_daily_qty > 0 then round((inv.quantity / r.avg_daily_qty::numeric), 1)
                else p.days_left end as by_rate,
           case when inv.rate_override_per_day > 0 then 'known'
                when r.avg_daily_qty > 0 then case when r.known then 'known' else 'approximate' end
                when p.days_left is not null then 'prior' end as rate_confidence
      from inv
      left join rate r on r.id = inv.id
      left join prior p on p.item_id = inv.id
  )
  select r.id, r.item_name,
         case when r.opened_left is not null and (r.by_rate is null or r.opened_left < r.by_rate) then r.opened_left
              else r.by_rate end,
         case when r.opened_left is not null and (r.by_rate is null or r.opened_left < r.by_rate) then 'opened'
              else r.rate_confidence end
    from rated r;
$$;

revoke all on function private.zad_pantry_runout(uuid) from public, anon, authenticated;

/** العقل والبوت (service_role بس): نفس الأيام اللي التطبيق بيعرضها للعميل ده. */
create or replace function public.zad_pantry_runout_for(p_user uuid)
returns table (item_id uuid, item_name text, days_left numeric, confidence text)
language sql
stable
security definer
set search_path = public
as $$
  select r.item_id, r.item_name, r.days_left, r.confidence from private.zad_pantry_runout(p_user) r;
$$;

revoke all on function public.zad_pantry_runout_for(uuid) from public, anon, authenticated;
grant execute on function public.zad_pantry_runout_for(uuid) to service_role;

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
  -- رهان للي هيتسأل فعلاً بس: الموبايل بيعرض أقرب اتنين (20261114200000).
  bets as (
    insert into public.zad_pantry_bets (user_id, item_id, item_name, asked_on, predicted_days_left, confidence)
    select v_me, o.id, o.item_name, v_today, o.days_left, o.confidence
      from out o where o.ask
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

-- «فاضل كام يوم» كان الكمية ÷ المعدل وبس، من غير الأيام اللي عدّت من آخر قراية: لبن فاضله ٣ أيام فضل ٣ أيام لحد
-- ما حد يحدّثه، فالمخزن ماكانش بيتنبأ ولا بينبّه (٢٠/١٢/٢٠٢٦: ١٦ صنف معدلهم متعلّم المفروض «قرّب يخلص»، واتقال على ٤).
-- دلوقتي الأيام الكاملة اللي عدّت من آخر قراية في البيت (أو من إضافة الصف) بتتخصم، زي التقدير العام
-- (zad_pantry_prior_days) اللي كان بيخصمها أصلاً. «لسه موجود» على سؤال «خلص؟» بيسجّل قراية فالعدّاد بيبدأ من جديد.
-- private.zad_pantry_runout بس (التطبيق والعقل والبوت)؛ zad_view_pantry في 20261233230000. الباقي حرفياً زي 20261231910000.
-- Rollback: re-apply private.zad_pantry_runout from 20261231910000.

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
           private.zad_product_canonical_for(p_user, i.item_name) as canon,
           i.created_at
      from public.zad_inventory i
     where i.user_id = p_user
        or (i.family_id is not null and i.family_id in (select family_id from fam))
     limit 400
  ),
  -- Days since anyone in the home last read this item: the shelf keeps emptying between readings.
  seen as (
    select inv.id,
           -- Whole days: the same minute's reading is not a day of use.
           greatest(0, floor(extract(epoch from now() - greatest(max(o.observed_at), inv.created_at)) / 86400))::numeric as passed
      from inv
      left join public.zad_inventory_observations o
        on o.user_id in (select uid from home) and o.item_name in (inv.canon, inv.item_name)
     group by inv.id, inv.created_at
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
           case when inv.rate_override_per_day > 0 then greatest(0, round(inv.quantity / inv.rate_override_per_day - s.passed, 1))
                when r.avg_daily_qty > 0 then greatest(0, round(inv.quantity / r.avg_daily_qty::numeric - s.passed, 1))
                else p.days_left end as by_rate,
           case when inv.rate_override_per_day > 0 then 'known'
                when r.avg_daily_qty > 0 then case when r.known then 'known' else 'approximate' end
                when p.days_left is not null then 'prior' end as rate_confidence
      from inv
      left join rate r on r.id = inv.id
      left join prior p on p.item_id = inv.id
      left join seen s on s.id = inv.id
  )
  select r.id, r.item_name,
         case when r.opened_left is not null and (r.by_rate is null or r.opened_left < r.by_rate) then r.opened_left
              else r.by_rate end,
         case when r.opened_left is not null and (r.by_rate is null or r.opened_left < r.by_rate) then 'opened'
              else r.rate_confidence end
    from rated r;
$$;

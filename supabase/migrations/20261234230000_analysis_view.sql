-- «تحليلات زاد»: one read for the whole analysis page. Every number on the page comes from the same day rows, so tapping a
-- day, a total and a finding can never disagree.
--   • points: money, home, health, family and what Zad did, for each day of the last 7 or 30 days in the account's zone, or
--     for each of the last 13 weeks: ninety thin bars cannot be read or touched on a phone.
--   • findings: only what the home's own records prove, each with the days it stands on. Below its minimum it is not returned.
--     An average is taken without the dearest day of each side: one fridge must not become «Mondays cost you four times more».
--   • locked: what is still missing for the next finding, with how much of it is there.
-- Invoker rights: the tables' own policies apply, and the caller's rows are asked for by id too. A minor gets no numbers.
-- A dose is «recorded» or not: a dose nobody recorded may have been taken.
-- No sugar here: that log is read by its own feature only (_schema/glucose_privacy_test.ts).
-- Rollback: supabase/sql/rollback/20261234230000_analysis_view.sql

create or replace function public.zad_view_analysis(p_days integer default 30)
returns jsonb language plpgsql stable set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_days int := case when coalesce(p_days, 30) <= 7 then 7 when coalesce(p_days, 30) <= 30 then 30 else 91 end;
  v_step int := case when coalesce(p_days, 30) <= 30 then 1 else 7 end;
  v_tz text;
  v_currency text;
  v_today date;
  v_from date;
  v_prev date;
  v_wide date;   -- at least eight weeks, for what repeats by weekday
  v_lo date;
  v_since timestamptz;
  v_until timestamptz;
  v_first date;  -- the first money record: a day before it is unknown, not zero
  v_known int;
  v_has_prev boolean;
  v_tx jsonb;
  v_all jsonb;
  v_points jsonb;
  v_totals jsonb;
  v_categories jsonb;
  v_heat jsonb;
  v_findings jsonb;
  v_locked jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if public.zad_i_am_minor() then return jsonb_build_object('ok', false, 'reason', 'minor_no_budget'); end if;

  v_tz := public.zad_account_timezone(v_me);
  select u.currency into v_currency from public.zad_users u where u.id = v_me;
  v_today := (now() at time zone v_tz)::date;
  v_from := v_today - v_days + 1;
  v_prev := v_from - v_days;
  v_wide := least(v_from, v_today - 55);
  v_lo := least(v_prev, v_wide);
  v_since := v_lo::timestamp at time zone v_tz;
  v_until := (v_today + 1)::timestamp at time zone v_tz;

  select (min(t.created_at) at time zone v_tz)::date into v_first from public.zad_transactions t where t.user_id = v_me;
  v_known := greatest(1, least(v_days, v_today - coalesce(v_first, v_today) + 1));
  v_has_prev := coalesce(v_first <= v_prev + v_days / 3, false);

  -- The same expenses the budget counts (20261234130000).
  select coalesce(jsonb_agg(jsonb_build_object(
           'd', (t.created_at at time zone v_tz)::date,
           'h', extract(hour from t.created_at at time zone v_tz)::int,
           'a', t.amount::numeric,
           'c', coalesce(nullif(btrim(t.category), ''), 'أخرى'),
           't', left(coalesce(
                  case when btrim(t.merchant_name) !~ '^[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)+$' then nullif(btrim(t.merchant_name), '') end,
                  nullif(btrim(t.title), ''), 'أخرى'), 40))), '[]'::jsonb)
    into v_tx
    from public.zad_transactions t
   where t.user_id = v_me and t.txn_kind = 'expense' and t.counts_toward_budget is not false and t.amount > 0
     and t.created_at >= v_since and t.created_at < v_until;

  with money as (
    select x.d, sum(x.a) as spent, count(*) as n from jsonb_to_recordset(v_tx) as x(d date, a numeric) group by x.d
  ), home as (
    select (p.created_at at time zone v_tz)::date as d, sum(jsonb_array_length(p.lines)) as items, count(*) as trips,
           count(*) filter (where jsonb_array_length(p.lines) <= 3) as small
      from public.zad_purchases p
     where p.user_id = v_me and p.created_at >= v_since and p.created_at < v_until
       and coalesce(p.source_type, '') <> 'pharmacy' and jsonb_typeof(p.lines) = 'array' and p.lines <> '[]'::jsonb
     group by 1
  ), doses as (
    select (o.scheduled_at at time zone v_tz)::date as d, count(*) as due, count(*) filter (where o.status = 'taken') as taken
      from public.zad_pharmacy_doses o
     where o.user_id = v_me and o.status in ('taken', 'missed') and o.scheduled_at >= v_since and o.scheduled_at < v_until
     group by 1
  ), visits as (
    select (a.starts_at at time zone v_tz)::date as d, jsonb_agg(left(a.title, 40) order by a.starts_at) as names
      from public.zad_appointments a
     where a.user_id = v_me and a.status <> 'cancelled' and a.starts_at >= v_since and a.starts_at < v_until
     group by 1
  ), tasks as (
    select (c.completed_at at time zone v_tz)::date as d, count(*) as n
      from public.family_chores c
     where c.is_completed and c.family_id in (select public.get_my_family_ids())
       and c.completed_at >= v_since and c.completed_at < v_until
     group by 1
  ), acts as (
    -- The rows zad_view_brain_week shows as Zad's week.
    select (g.created_at at time zone v_tz)::date as d, count(*) as n,
           left((array_agg(g.result_summary order by g.seq desc) filter (where g.result_summary is not null))[1], 90) as said
      from public.agent_actions g
     where g.user_id = v_me and g.status = 'applied' and g.created_at >= v_since and g.created_at < v_until
       and ((g.target_table is not null and g.target_id is not null)
            or g.tool_name in ('remember', 'link_memory', 'update_customer_profile', 'learn_skill', 'save_trusted_technician', 'set_sleep_window'))
     group by 1
  )
  select jsonb_agg(jsonb_build_object(
           'd', v_lo + i, 'spent', coalesce(m.spent, 0), 'n', coalesce(m.n, 0),
           'items', coalesce(h.items, 0), 'trips', coalesce(h.trips, 0), 'small', coalesce(h.small, 0),
           'due', coalesce(o.due, 0), 'taken', coalesce(o.taken, 0),
           'visits', coalesce(v.names, '[]'::jsonb), 'tasks', coalesce(k.n, 0), 'zad', coalesce(z.n, 0), 'zad_said', z.said) order by i)
    into v_all
    from generate_series(0, v_today - v_lo) i
    left join money m on m.d = v_lo + i
    left join home h on h.d = v_lo + i
    left join doses o on o.d = v_lo + i
    left join visits v on v.d = v_lo + i
    left join tasks k on k.d = v_lo + i
    left join acts z on z.d = v_lo + i;

  with d as (
    select (x.d - v_from) / v_step as b, x.* from jsonb_to_recordset(v_all) as x(d date, spent numeric, n int, items int, trips int, due int, taken int, visits jsonb, tasks int, zad int, zad_said text)
     where x.d >= v_from
  ), top_ranked as (
    select b, t, a, row_number() over (partition by b order by a desc, t) as r
      from (
        select (x.d - v_from) / v_step as b, x.t, sum(x.a) as a
          from jsonb_to_recordset(v_tx) as x(d date, a numeric, t text)
         where x.d >= v_from
         group by 1, 2
      ) s
  ), top_by_bucket as (
    select b, jsonb_agg(jsonb_build_object('t', t, 'a', public.zad_round_money(v_me, a)) order by r) as top
      from top_ranked
     where r <= 3
     group by b
  ), grouped as (
    select d.b, sum(d.spent) as spent, sum(d.n) as n, sum(d.items) as items, sum(d.trips) as trips,
           sum(d.due) as due, sum(d.taken) as taken, sum(d.tasks) as tasks, sum(d.zad) as zad,
           (select coalesce(jsonb_agg(v.name order by e.d, v.i), '[]'::jsonb) from d e, jsonb_array_elements(e.visits) with ordinality v(name, i) where e.b = d.b) as visits,
           (array_agg(d.zad_said order by d.d desc) filter (where d.zad_said is not null))[1] as zad_said
      from d group by d.b
  )
  select jsonb_agg(jsonb_build_object(
           'd', v_from + g.b * v_step, 'to', v_from + g.b * v_step + v_step - 1,
           'spent', public.zad_round_money(v_me, g.spent), 'n', g.n,
           'top', coalesce(tb.top, '[]'::jsonb),
           'items', g.items, 'trips', g.trips, 'due', g.due, 'taken', g.taken,
           'visits', g.visits, 'tasks', g.tasks, 'zad', g.zad, 'zad_said', g.zad_said) order by g.b)
    into v_points
    from grouped g
    left join top_by_bucket tb on tb.b = g.b;

  select jsonb_build_object(
           'spent', public.zad_round_money(v_me, t.spent), 'txns', t.n, 'spending_days', t.spending, 'avg_day', public.zad_round_money(v_me, t.spent / v_known),
           'change_pct', case when v_has_prev and p.n >= 3 and p.spent > 0 then round(100 * (t.spent - p.spent) / p.spent) end,
           'top_day', t.top_day, 'items', t.items, 'trips', t.trips, 'due', t.due, 'taken', t.taken, 'dose_pct', round(100.0 * t.taken / nullif(t.due, 0)),
           'visits', t.visits, 'tasks', t.tasks, 'zad', t.zad, 'zad_days', t.zad_days,
           'prev', case when v_has_prev then jsonb_build_object('spent', public.zad_round_money(v_me, p.spent), 'items', p.items, 'due', p.due, 'taken', p.taken,
                                                               'visits', p.visits, 'tasks', p.tasks, 'zad', p.zad) end)
    into v_totals
    from (select agg.*, (select jsonb_build_object('d', y.d, 'spent', public.zad_round_money(v_me, y.spent))
                           from jsonb_to_recordset(v_all) as y(d date, spent numeric)
                          where y.d >= v_from and y.spent > 0 order by y.spent desc, y.d desc limit 1) as top_day
            from (select sum(x.spent) as spent, sum(x.n) as n, count(*) filter (where x.n > 0) as spending, sum(x.items) as items,
                         sum(x.trips) as trips, sum(x.due) as due, sum(x.taken) as taken,
                         sum(jsonb_array_length(x.visits)) as visits, sum(x.tasks) as tasks, sum(x.zad) as zad,
                         count(*) filter (where x.zad > 0) as zad_days
                    from jsonb_to_recordset(v_all) as x(d date, spent numeric, n int, items int, trips int, due int, taken int, visits jsonb, tasks int, zad int)
                   where x.d >= v_from) agg) t
   cross join (select sum(x.spent) as spent, sum(x.n) as n, sum(x.items) as items, sum(x.due) as due, sum(x.taken) as taken,
                      sum(jsonb_array_length(x.visits)) as visits, sum(x.tasks) as tasks, sum(x.zad) as zad
                 from jsonb_to_recordset(v_all) as x(d date, spent numeric, n int, items int, due int, taken int, visits jsonb, tasks int, zad int)
                where x.d >= v_prev and x.d < v_from) p;

  -- Six categories by amount, the rest as one. A category of this period only: one that stopped is a finding, not a bar.
  with tx as (
    select x.d, x.a, x.t, x.d >= v_from as now_, x.c
      from jsonb_to_recordset(v_tx) as x(d date, a numeric, c text, t text) where x.d >= v_prev
  ), ranked as (
    select c, row_number() over (order by (c = 'أخرى'), sum(a) desc, c) as r from tx where now_ group by c
  ), folded as (
    select x.*, case when r.r <= 6 then x.c else 'أخرى' end as name from tx x left join ranked r on r.c = x.c
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'name', g.name, 'amount', public.zad_round_money(v_me, g.amount), 'prev', case when v_has_prev then public.zad_round_money(v_me, g.before) end,
           'share_pct', coalesce(round(100 * g.amount / nullif((v_totals ->> 'spent')::numeric, 0)), 0), 'places', g.places, 'days', g.on_days)
         order by g.amount desc, g.name), '[]'::jsonb)
    into v_categories
    from (
      select f.name, sum(f.a) filter (where f.now_) as amount, coalesce(sum(f.a) filter (where not f.now_), 0) as before,
             jsonb_agg(distinct f.d) filter (where f.now_) as on_days,
             (select jsonb_agg(jsonb_build_object('t', b.t, 'a', public.zad_round_money(v_me, b.a), 'n', b.n) order by b.a desc)
                from (select y.t, sum(y.a) as a, count(*) as n from folded y where y.name = f.name and y.now_ group by y.t order by 2 desc limit 3) b) as places
        from folded f group by f.name having bool_or(f.now_)
    ) g;

  -- When the money is written down. The level is by rank: one large bill must not turn every other hour the same colour.
  with cells as (
    select extract(isodow from x.d)::int as dow, case when x.h between 5 and 11 then 0 when x.h between 12 and 16 then 1 when x.h between 17 and 20 then 2 else 3 end as slot,
           x.a, x.c
      from jsonb_to_recordset(v_tx) as x(d date, h int, a numeric, c text) where x.d >= v_wide
  ), summed as (
    select dow, slot, sum(a) as amount, count(*) as n from cells group by dow, slot
  )
  select jsonb_build_object('from', v_wide, 'cells', coalesce(jsonb_agg(jsonb_build_object(
           'dow', s.dow, 'slot', s.slot, 'amount', public.zad_round_money(v_me, s.amount), 'n', s.n, 'level', ceil(4.0 * s.rank_ / s.of_)::int,
           'top', (select c.c from cells c where c.dow = s.dow and c.slot = s.slot group by c.c order by sum(c.a) desc, c.c limit 1)) order by s.dow, s.slot), '[]'::jsonb))
    into v_heat
    from (select summed.*, row_number() over (order by amount, dow, slot) as rank_, count(*) over () as of_ from summed) s;

  with d as (
    select x.*, jsonb_array_length(x.visits) as nvisits
      from jsonb_to_recordset(v_all) as x(d date, spent numeric, n int, items int, trips int, small int, due int, taken int, visits jsonb)
  ), p as (
    select * from d where d.d >= v_from
  ), sums as (
    select sum(spent) as spent, sum(n) as n, count(*) filter (where n > 0) as spending from p
  ), found as (
    -- One day that took far more than its share.
    select 'dear_day' as id, array['money'] as link, least(1, 1.5 * x.spent / s.spent) as strength,
           jsonb_build_object('date', x.d, 'amount', public.zad_round_money(v_me, x.spent), 'share_pct', round(100 * x.spent / s.spent), 'avg_day', v_totals -> 'avg_day',
                              'top', (select y.t from jsonb_to_recordset(v_tx) as y(d date, a numeric, t text) where y.d = x.d group by y.t order by sum(y.a) desc, y.t limit 1)) as facts, array[x.d] as days
      from sums s, lateral (select * from p where p.spent > 0 order by p.spent desc, p.d desc limit 1) x
     where s.n >= 5 and s.spending >= 4 and x.spent / s.spent >= greatest(0.15, 2.2 / s.spending)

    union all
    -- A weekday that keeps costing more, over the eight weeks: one week cannot show it, and may say the opposite.
    (select 'peak_weekday', array['money'], least(1, w.mean / w.other / 4),
           jsonb_build_object('dow', w.dow, 'avg', round(w.mean), 'other_avg', round(w.other), 'ratio', round(w.mean / w.other, 1),
                              'since', greatest(v_wide, v_first)),
           coalesce((select array_agg(p.d order by p.d) from p where extract(isodow from p.d) = w.dow and p.n > 0), array[]::date[])
      from (
        select q.dow, q.rest / nullif(q.dates - 1, 0) as mean,
               (sum(q.rest) over () - q.rest) / nullif(sum(q.dates - 1) over () - (q.dates - 1), 0) as other, q.spending, sum(q.spending) over () as all_spending
          from (select extract(isodow from d.d)::int as dow, sum(d.spent) - max(d.spent) as rest, count(*) as dates, count(*) filter (where d.n > 0) as spending
                  from d where d.d >= greatest(v_wide, coalesce(v_first, v_today)) group by 1) q
      ) w
     where v_days > 7 and v_today - v_first >= 21 and w.all_spending >= 8 and w.spending >= 3 and w.other > 0 and w.mean >= 1.5 * w.other
     order by w.mean / w.other desc, w.dow limit 1)

    union all
    -- The week after pay day against the rest of the same cycle.
    select 'payday_week', array['money'], least(1, c.mean / c.later / 4),
           jsonb_build_object('start', c.start_, 'avg', round(c.mean), 'later_avg', round(c.later), 'ratio', round(c.mean / c.later, 1)),
           coalesce((select array_agg(p.d order by p.d) from p where p.d >= c.start_ and p.d < c.start_ + 7 and p.n > 0), array[]::date[])
      from (select b.period_start as start_, (sum(d.spent) filter (where d.d < b.period_start + 7) - max(d.spent) filter (where d.d < b.period_start + 7)) / 6 as mean,
                   (sum(d.spent) filter (where d.d >= b.period_start + 7) - max(d.spent) filter (where d.d >= b.period_start + 7)) / nullif(count(*) filter (where d.d >= b.period_start + 7) - 1, 0) as later,
                   count(*) filter (where d.n > 0 and d.d < b.period_start + 7) as early, count(*) filter (where d.n > 0) as spending
              from public.zad_budget_period(now(), v_me) b join d on d.d >= b.period_start
             where b.period_start between v_lo and v_today - 13 and b.period_start + 6 >= v_from and b.period_start >= v_first group by b.period_start) c
     where v_days > 7 and c.early >= 3 and c.spending >= 6 and c.later > 0 and c.mean >= 1.5 * c.later

    union all
    -- Where the home keeps going back.
    (select 'top_place', array['money', 'house'], 0.2 + least(0.3, 0.05 * count(distinct x.d)),
            jsonb_build_object('place', x.t, 'times', count(distinct x.d), 'amount', round(sum(x.a)), 'avg', round(sum(x.a) / count(distinct x.d))), array_agg(distinct x.d)
       from jsonb_to_recordset(v_tx) as x(d date, a numeric, t text) where x.d >= v_from and x.t <> 'أخرى'
      group by x.t having count(distinct x.d) >= 3 order by count(distinct x.d) desc, sum(x.a) desc, x.t limit 1)

    union all
    -- The category that moved the total most, up or down.
    (select 'category_moved', array['money'], least(1, 1.5 * abs(c.now_ - c.before) / greatest(t.now_, t.before)),
            jsonb_build_object('category', c.c, 'now', public.zad_round_money(v_me, c.now_), 'prev', public.zad_round_money(v_me, c.before),
                               'change_pct', case when c.before > 0 then round(100 * (c.now_ - c.before) / c.before) end),
            coalesce(c.on_days, array[]::date[])
       from (select x.c, coalesce(sum(x.a) filter (where x.d >= v_from), 0) as now_, coalesce(sum(x.a) filter (where x.d < v_from), 0) as before,
                    array_agg(distinct x.d) filter (where x.d >= v_from) as on_days
               from jsonb_to_recordset(v_tx) as x(d date, a numeric, c text) where x.d >= v_prev and x.c <> 'أخرى' group by x.c) c,
            (select coalesce(sum(x.a) filter (where x.d >= v_from), 0) as now_, coalesce(sum(x.a) filter (where x.d < v_from), 0) as before,
                    count(*) filter (where x.d >= v_from) as n_now, count(*) filter (where x.d < v_from) as n_before
               from jsonb_to_recordset(v_tx) as x(d date, a numeric) where x.d >= v_prev) t
      where v_has_prev and t.n_now >= 3 and t.n_before >= 3
        and (v_days > 7 or (c.now_ > 0 and c.before > 0))  -- a monthly bill is not news every week
        and abs(c.now_ - c.before) >= 0.2 * greatest(c.before, 1) and abs(c.now_ - c.before) >= 0.08 * greatest(t.now_, t.before)
      order by abs(c.now_ - c.before) desc, c.c limit 1)

    union all
    -- The same name on two receipts at a higher unit price. Fresh food sold by the piece is left out: its weight is not on the receipt.
    (select 'price_rise', array['house', 'money'], 0.35 + least(0.4, r.now_ / r.was - 1),
            jsonb_build_object('item', r.item, 'unit', r.unit, 'was', public.zad_round_money(v_me, r.was), 'now', public.zad_round_money(v_me, r.now_),
                               'change_pct', round(100 * (r.now_ / r.was - 1)), 'was_date', r.was_d, 'now_date', r.now_d),
            case when r.was_d >= v_from then array[r.was_d, r.now_d] else array[r.now_d] end
       from (
         -- Quantity is part of the key because receipts mix unit prices and line totals.
         select l.item, l.unit, l.d as now_d, l.price as now_, lag(l.price) over w as was, lag(l.d) over w as was_d,
                row_number() over (partition by l.key_, l.unit, l.qty order by l.d desc) as latest
           from (
             select min(k.item) as item, k.key_, k.unit, k.qty, k.d, avg(k.price) as price
               from (
                 select left(btrim(e ->> 'name'), 60) as item, lower(regexp_replace(btrim(e ->> 'name'), '\s+', ' ', 'g')) as key_,
                        case when u.unit in ('كجم', 'كيلو', 'كغ', 'kg', 'جرام', 'جم', 'g') then 'kg' else 'pc' end as unit,
                        q.qty,
                        (b.created_at at time zone v_tz)::date as d,
                        pr.price / q.qty as price
                   from public.zad_purchases b
                  cross join lateral jsonb_array_elements(case when jsonb_typeof(b.lines) = 'array' then b.lines else '[]'::jsonb end) e
                  cross join lateral (select lower(btrim(coalesce(e ->> 'unit', ''))) as unit) u
                  cross join lateral (select case when jsonb_typeof(e -> 'price') = 'number' then (e ->> 'price')::numeric end as price) pr
                  cross join lateral (select case when jsonb_typeof(e -> 'quantity') = 'number' then (e ->> 'quantity')::numeric else 1 end
                                             * case when u.unit in ('جرام', 'جم', 'g') then 0.001 else 1 end as qty) q
                  where b.user_id = v_me and b.created_at >= v_since and b.created_at < v_until
                    and pr.price > 0 and q.qty > 0 and length(btrim(coalesce(e ->> 'name', ''))) > 1
                    and (u.unit in ('كجم', 'كيلو', 'كغ', 'kg', 'جرام', 'جم', 'g')
                         or (u.unit in ('قطعة', 'علبة', 'كيس', 'زجاجة', 'عبوة', 'ea') and coalesce(e ->> 'category', '') not in ('', 'الخضار', 'الفواكه', 'اللحوم')))
               ) k group by k.key_, k.unit, k.qty, k.d
           ) l window w as (partition by l.key_, l.unit, l.qty order by l.d)
       ) r
      where r.latest = 1 and r.now_d >= v_from and r.now_ >= 1.08 * r.was and r.now_ <= 2 * r.was
      order by r.now_ / r.was desc, r.item limit 1)

    union all
    -- Many trips for a few items each.
    select 'small_trips', array['house', 'money'], 0.4 + 0.3 * t.small / t.trips,
           jsonb_build_object('trips', t.trips, 'small', t.small, 'big', t.trips - t.small, 'items', t.items), t.on_days
      from (select sum(trips) as trips, sum(small) as small, sum(items) as items, array_agg(p.d order by p.d) filter (where p.small > 0) as on_days from p) t
     where t.trips >= 5 and t.small * 2 >= t.trips

    union all
    -- A day with an appointment against a day without.
    select 'visits_cost', array['family', 'money'], least(1, t.with_ / t.without / 4),
           jsonb_build_object('with', round(t.with_), 'without', round(t.without), 'ratio', round(t.with_ / t.without, 1), 'visit_days', t.nvisit), t.on_days
      from (select (sum(p.spent) filter (where p.nvisits > 0) - max(p.spent) filter (where p.nvisits > 0)) / nullif(count(*) filter (where p.nvisits > 0) - 1, 0) as with_,
                   (sum(p.spent) filter (where p.nvisits = 0) - max(p.spent) filter (where p.nvisits = 0)) / nullif(count(*) filter (where p.nvisits = 0) - 1, 0) as without,
                   count(*) filter (where p.nvisits > 0) as nvisit, count(*) filter (where p.nvisits > 0 and p.n > 0) as nspent, count(*) filter (where p.n > 0) as spending,
                   array_agg(p.d order by p.d) filter (where p.nvisits > 0) as on_days
              from p where p.d >= coalesce(v_first, v_today)) t
     where t.nvisit >= 3 and t.nspent >= 3 and t.spending >= 6 and t.without > 0 and t.with_ >= 1.4 * t.without

    union all
    -- Doses recorded on days out against days at home.
    select 'busy_doses', array['health', 'house'], 0.5 + (t.calm - t.busy) / 2,
           jsonb_build_object('busy_pct', round(100 * t.busy), 'calm_pct', round(100 * t.calm), 'busy_days', t.nbusy), t.on_days
      from (select sum(q.taken) filter (where q.out_)::numeric / nullif(sum(q.due) filter (where q.out_), 0) as busy,
                   sum(q.taken) filter (where not q.out_)::numeric / nullif(sum(q.due) filter (where not q.out_), 0) as calm,
                   count(*) filter (where q.out_) as nbusy, count(*) filter (where not q.out_) as ncalm,
                   array_agg(q.d order by q.d) filter (where q.out_ and q.taken < q.due) as on_days
              from (select p.*, (p.trips > 0 or p.nvisits > 0 or p.n >= 2) as out_ from p where p.due > 0) q) t
     where t.nbusy >= 4 and t.ncalm >= 4 and t.calm - t.busy >= 0.2

    union all
    -- Food thrown away.
    select 'waste', array['house', 'money'], 0.3 + least(0.2, 0.05 * t.n), jsonb_build_object('n', t.n, 'items', t.names), t.on_days
      from (select count(*) as n, (select jsonb_agg(y.item_name) from (select left(z.item_name, 40) as item_name from public.zad_waste_log z
                     where z.user_id = v_me and z.logged_at >= v_from::timestamp at time zone v_tz group by 1 order by count(*) desc, 1 limit 3) y) as names,
                   array_agg(distinct (w.logged_at at time zone v_tz)::date) as on_days
              from public.zad_waste_log w where w.user_id = v_me and w.logged_at >= v_from::timestamp at time zone v_tz and w.logged_at < v_until) t
     where t.n >= 2
  )
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'link', to_jsonb(f.link), 'facts', f.facts, 'days', to_jsonb(coalesce(f.days, array[]::date[])),
                                               'strength', round(f.strength::numeric, 2)) order by f.strength desc, f.id), '[]'::jsonb)
    into v_findings from found f;

  -- What the next finding still needs. The one closest to done first.
  select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'have', k.have, 'need', k.need) order by k.have::numeric / k.need desc, k.id), '[]'::jsonb)
    into v_locked
    from (
      select 'expenses' as id, (select count(distinct x.d) from jsonb_to_recordset(v_tx) as x(d date) where x.d >= v_wide) as have, 8 as need, true as asked
      union all
      select 'receipts', (select count(*) from public.zad_purchases b where b.user_id = v_me and b.created_at >= now() - interval '60 days'
                           and jsonb_path_exists(b.lines, '$[*].price ? (@ > 0)')), 3, true
      union all
      select 'doses', (select count(*) from jsonb_to_recordset(v_all) as x(d date, taken int) where x.d > v_today - 14 and x.taken > 0), 5,
             exists (select 1 from public.zad_pharmacy_items i where i.user_id = v_me and nullif(btrim(i.dose_times), '') is not null)
      union all
      -- Expenses with no category: how many have one, out of all.
      select 'labels', count(*) filter (where x.c <> 'أخرى'), count(*), count(*) filter (where x.c = 'أخرى') >= 3 and sum(x.a) filter (where x.c = 'أخرى') >= 0.25 * sum(x.a)
        from jsonb_to_recordset(v_tx) as x(d date, a numeric, c text) where x.d >= v_from
    ) k where k.asked and k.have < k.need;

  return jsonb_build_object(
    'ok', true, 'view', 'analysis',
    'period', jsonb_build_object('days', v_days, 'step', v_step, 'from', v_from, 'to', v_today, 'known_days', v_known, 'currency', v_currency,
                                 'last_expense', (select max(x.d) from jsonb_to_recordset(v_tx) as x(d date))),
    'points', v_points, 'totals', v_totals, 'categories', v_categories, 'heat', v_heat, 'findings', v_findings, 'locked', v_locked);
end $$;

revoke all on function public.zad_view_analysis(integer) from public, anon;
grant execute on function public.zad_view_analysis(integer) to authenticated;

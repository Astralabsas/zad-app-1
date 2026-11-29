-- P3.5 (شريحة لوحدها): نوعين توقع جداد في `zad_forecasts`: «شهر» (`month_spend`) و«فلوس جانبية» (`side_money`)، بنفس
-- أسلوب الأسبوع و«هيخلص»: نطاق low..high + range_basis، وقفل تلقائي بالفعلي، و`in_range`.
--
--   • شهر: المتوقع = مصروفات آخر ٩٠ يوم ÷ ٣ (is_expense، زي الأسبوع)؛ بيتفتح بس لو ≥ ١٠ مصاريف وأولها من ≥ ٨٥ يوم.
--     النافذة ٣٠ يوم. الفعلي = مصروفات النافذة. النطاق = p20..p80 من آخر ≤ ٦ شهور اتقفلت بدليل (≥ ٥ مصاريف والفعلي > ٠)
--     بشرط ≥ ٣ شهور، وبيتوسّع عشان يشمل المتوقع، وإلا من غير نطاق.
--   • فلوس جانبية: «جانبية» = دخل (`txn_kind = 'income'`) العميل قال عنه «لأ، ده مش لمصروف البيت» (`counts_toward_budget = false`)؛
--     null (لسه ماتسألش) مش جانبي. المتوقع = ٩٠ يوم ÷ ٣ بشرط ≥ ٢ حركة. الفعلي = الدخل ده في النافذة. نطاقه بنفس طريقة الشهر
--     (دليل = ≥ ١ حركة والفعلي > ٠). شهر من غير ولا حركة بيتقفل بـrecorded = 0 ومابيتحكمش عليه (صفر مسجّل ≠ صفر دخل).
--   • `zad_forecasts_tick` اتعادت تعريفها كاملة من آخر نسخة (20261128240000): الأسبوع و«هيخلص» كلامهم نفسه حرفياً، والجديد
--     بس بلوكات إضافية + مفاتيح جديدة في الرد (`settled_month`/`made_month`/`settled_side_money`/`made_side_money`).
--     الأنواع القديمة محمية بتست قبل/بعد (نفس تستات الدفتر بتتشغّل على السلسلتين في الـCI).
--   • الكتابة من الكرون بس (مش من الجداول ورا الباب)، والعميل بيقرا صفوفه. مفيش حاجة بتظهر للعميل هنا.
--   • الاسمي في `zad_forecast_range_coverage` = ٦٠٪ للثلاثة اللي نطاقهم p20..p80، و٥٠٪ لـ«هيخلص».

alter table public.zad_forecasts drop constraint if exists zad_forecasts_kind_check;
alter table public.zad_forecasts add constraint zad_forecasts_kind_check
  check (kind in ('weekly_spend', 'runs_out', 'month_spend', 'side_money'));

alter table public.zad_forecasts drop constraint if exists zad_forecasts_settled;
alter table public.zad_forecasts add constraint zad_forecasts_settled check (
  case when kind in ('weekly_spend', 'month_spend', 'side_money')
    then (settled_at is null) = (actual is null) and (actual is null) = (recorded is null) and subject is null
    else subject is not null and (settled_at is null) = (outcome is null) and (actual is null or outcome = 'out')
  end
);

/** نطاق نوع من تاريخ العميل: {n, p20, p80} من آخر ≤ ٦ توقعات اتقفلت بدليل (recorded ≥ p_min_recorded والفعلي > ٠). */
create or replace function public.zad_forecast_band(p_user uuid, p_kind text, p_min_recorded int)
returns jsonb
language sql
stable
set search_path to 'public'
as $fn$
  select jsonb_build_object('n', count(*), 'p20', percentile_cont(0.2) within group (order by actual),
                            'p80', percentile_cont(0.8) within group (order by actual))
    from (select actual from public.zad_forecasts
           where user_id = p_user and kind = p_kind and settled_at is not null and recorded >= p_min_recorded and actual > 0
           order by settled_at desc limit 6) w;
$fn$;
revoke all on function public.zad_forecast_band(uuid, text, int) from public, anon, authenticated;
grant execute on function public.zad_forecast_band(uuid, text, int) to service_role;

create or replace function public.zad_forecasts_tick(p_now timestamptz default now())
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $fn$
declare
  v_settled int;
  v_settled_out int;
  v_made int;
  v_made_out int;
  v_settled_month int;
  v_made_month int;
  v_settled_side int;
  v_made_side int;
begin
  -- ── صرف الأسبوع (20261026214500، من غير تغيير) ──
  with due as (
    select f.id,
           coalesce(sum(t.amount) filter (where t.id is not null), 0) as spent,
           count(t.id) as n
      from public.zad_forecasts f
      left join public.zad_transactions t
        on t.user_id = f.user_id and t.is_expense
       and t.created_at >= f.made_at and t.created_at < f.due_at
     where f.settled_at is null and f.due_at <= p_now and f.kind = 'weekly_spend'
     group by f.id
  )
  update public.zad_forecasts f
     set actual = round(due.spent::numeric, 2), recorded = due.n, settled_at = p_now
    from due where f.id = due.id;
  get diagnostics v_settled = row_count;

  -- ── شهر (20261129080000): الفعلي = مصروفات الـ٣٠ يوم، بنفس تعريف الأسبوع ──
  with due as (
    select f.id,
           coalesce(sum(t.amount) filter (where t.id is not null), 0) as spent,
           count(t.id) as n
      from public.zad_forecasts f
      left join public.zad_transactions t
        on t.user_id = f.user_id and t.is_expense
       and t.created_at >= f.made_at and t.created_at < f.due_at
     where f.settled_at is null and f.due_at <= p_now and f.kind = 'month_spend'
     group by f.id
  )
  update public.zad_forecasts f
     set actual = round(due.spent::numeric, 2), recorded = due.n, settled_at = p_now
    from due where f.id = due.id;
  get diagnostics v_settled_month = row_count;

  -- ── فلوس جانبية: الفعلي = دخل اتقال عنه «مش لمصروف البيت» (counts_toward_budget = false) في الـ٣٠ يوم ──
  with due as (
    select f.id,
           coalesce(sum(t.amount) filter (where t.id is not null), 0) as got,
           count(t.id) as n
      from public.zad_forecasts f
      left join public.zad_transactions t
        on t.user_id = f.user_id and t.txn_kind = 'income' and t.counts_toward_budget is false
       and t.created_at >= f.made_at and t.created_at < f.due_at
     where f.settled_at is null and f.due_at <= p_now and f.kind = 'side_money'
     group by f.id
  )
  update public.zad_forecasts f
     set actual = round(due.got::numeric, 2), recorded = due.n, settled_at = p_now
    from due where f.id = due.id;
  get diagnostics v_settled_side = row_count;

  -- ── «هيخلص»: الحكم من إجابات البيت بين التوقع والقفل ──
  with due as (
    select f.id,
           min(o.observed_at) filter (where o.qty = 0) as first_zero,
           bool_or(o.qty > 0 and o.source <> 'purchase'
                   and o.observed_at >= f.made_at + make_interval(days => f.predicted::int)) as had_after,
           bool_or(o.source = 'purchase') as bought,
           count(o.id) as n,
           f.made_at
      from public.zad_forecasts f
      left join public.zad_inventory_observations o
        on o.user_id = f.user_id
       and public.zad_inventory_name_key(o.item_name) = public.zad_inventory_name_key(f.subject)
       and o.observed_at > f.made_at and o.observed_at <= f.due_at
     where f.settled_at is null and f.due_at <= p_now and f.kind = 'runs_out'
     group by f.id
  )
  update public.zad_forecasts f
     set outcome = case when due.first_zero is not null then 'out'
                        when coalesce(due.had_after, false) then 'still_had'
                        when coalesce(due.bought, false) then 'restocked'
                        else 'unknown' end,
         actual = case when due.first_zero is not null
                       then round((extract(epoch from due.first_zero - due.made_at) / 86400)::numeric, 1) end,
         recorded = due.n,
         settled_at = p_now
    from due where f.id = due.id;
  get diagnostics v_settled_out = row_count;

  -- ── فتح توقع الأسبوع: نفس بوابة spend_forecast (ملف أقدم من ١٤ يوم أو متوسط صفر = مفيش أساس) ──
  insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, basis, low, high, range_basis)
  select b.user_id, 'weekly_spend', p_now, p_now + interval '7 days', b.avg_weekly_spending,
         jsonb_build_object('source', 'user_behavior_profile.avg_weekly_spending', 'profile_at', b.last_updated_at),
         case when (w.band ->> 'n')::int >= 4 then round(least((w.band ->> 'p20')::numeric, b.avg_weekly_spending), 2) end,
         case when (w.band ->> 'n')::int >= 4 then round(greatest((w.band ->> 'p80')::numeric, b.avg_weekly_spending), 2) end,
         case when (w.band ->> 'n')::int >= 4 then format('p20-p80 of %s settled weeks with evidence', w.band ->> 'n') end
    from public.user_behavior_profile b
   cross join lateral (select public.zad_forecast_band_weekly(b.user_id) as band) w
   where b.avg_weekly_spending > 0
     and b.last_updated_at > p_now - interval '14 days'
     and exists (select 1 from auth.users u where u.id = b.user_id)
     and not exists (
       select 1 from public.zad_forecasts f
        where f.user_id = b.user_id and f.kind = 'weekly_spend' and f.settled_at is null
     );
  get diagnostics v_made = row_count;

  -- ── فتح «هيخلص» من حالة بيت اتحسبت آخر يوم ──
  insert into public.zad_forecasts (user_id, kind, subject, made_at, due_at, predicted, basis, low, high, range_basis)
  select distinct on (h.user_id, public.zad_inventory_name_key(r.name))
         h.user_id, 'runs_out', left(r.name, 80), p_now,
         p_now + make_interval(days => greatest(r.days, 0) + 3), greatest(r.days, 0),
         jsonb_build_object('source', 'zad_home_state.pantry.running_out', 'approx', coalesce(r.approx, true),
                            'state_at', h.computed_at),
         case when sl.m is not null then greatest(0, greatest(r.days, 0) - sl.m) end,
         case when sl.m is not null then greatest(r.days, 0) + sl.m end,
         case when sl.m is not null then format('predicted +/- median miss (%s days) of %s judged run-outs', sl.m, sl.n) end
    from public.zad_home_state h
   cross join lateral (select * from public.zad_forecast_slack_runs_out(h.user_id)) sl
   cross join lateral jsonb_to_recordset(coalesce(h.state -> 'pantry' -> 'running_out', '[]'::jsonb))
         as r(name text, days int, approx boolean)
   where h.computed_at > p_now - interval '1 day'
     and char_length(trim(coalesce(r.name, ''))) between 1 and 80
     and r.days is not null and r.days between 0 and 7
     and exists (select 1 from auth.users u where u.id = h.user_id)
     and not exists (
       select 1 from public.zad_forecasts f
        where f.user_id = h.user_id and f.kind = 'runs_out'
          and public.zad_inventory_name_key(f.subject) = public.zad_inventory_name_key(r.name)
          and (f.settled_at is null or f.made_at > p_now - interval '7 days')
     )
   order by h.user_id, public.zad_inventory_name_key(r.name), r.days;
  get diagnostics v_made_out = row_count;

  -- ── فتح توقع الشهر: متوسط شهري من آخر ٩٠ يوم، بشرط ≥ ١٠ مصاريف وأول واحدة من ≥ ٨٥ يوم (ملف ٣ شهور تقريباً) ──
  insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, basis, low, high, range_basis)
  select m.user_id, 'month_spend', p_now, p_now + interval '30 days', m.avg_month,
         jsonb_build_object('source', 'zad_transactions.expenses_90d/3', 'txns', m.n, 'first_at', m.first_at),
         case when (w.band ->> 'n')::int >= 3 then round(least((w.band ->> 'p20')::numeric, m.avg_month), 2) end,
         case when (w.band ->> 'n')::int >= 3 then round(greatest((w.band ->> 'p80')::numeric, m.avg_month), 2) end,
         case when (w.band ->> 'n')::int >= 3 then format('p20-p80 of %s settled months with evidence', w.band ->> 'n') end
    from (select t.user_id, round((sum(t.amount) / 3)::numeric, 2) as avg_month, count(*) as n, min(t.created_at) as first_at
            from public.zad_transactions t
           where t.is_expense and t.created_at >= p_now - interval '90 days' and t.created_at < p_now
           group by t.user_id
          having count(*) >= 10 and sum(t.amount) > 0 and min(t.created_at) <= p_now - interval '85 days') m
   cross join lateral (select public.zad_forecast_band(m.user_id, 'month_spend', 5) as band) w
   where exists (select 1 from auth.users u where u.id = m.user_id)
     and not exists (
       select 1 from public.zad_forecasts f
        where f.user_id = m.user_id and f.kind = 'month_spend' and f.settled_at is null
     );
  get diagnostics v_made_month = row_count;

  -- ── فتح توقع الفلوس الجانبية: متوسط شهري من دخل «مش لمصروف البيت» آخر ٩٠ يوم، بشرط ≥ ٢ حركة ──
  insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, basis, low, high, range_basis)
  select m.user_id, 'side_money', p_now, p_now + interval '30 days', m.avg_month,
         jsonb_build_object('source', 'zad_transactions.income_not_for_budget_90d/3', 'txns', m.n),
         case when (w.band ->> 'n')::int >= 3 then round(least((w.band ->> 'p20')::numeric, m.avg_month), 2) end,
         case when (w.band ->> 'n')::int >= 3 then round(greatest((w.band ->> 'p80')::numeric, m.avg_month), 2) end,
         case when (w.band ->> 'n')::int >= 3 then format('p20-p80 of %s settled months with evidence', w.band ->> 'n') end
    from (select t.user_id, round((sum(t.amount) / 3)::numeric, 2) as avg_month, count(*) as n
            from public.zad_transactions t
           where t.txn_kind = 'income' and t.counts_toward_budget is false
             and t.created_at >= p_now - interval '90 days' and t.created_at < p_now
           group by t.user_id
          having count(*) >= 2 and sum(t.amount) > 0) m
   cross join lateral (select public.zad_forecast_band(m.user_id, 'side_money', 1) as band) w
   where exists (select 1 from auth.users u where u.id = m.user_id)
     and not exists (
       select 1 from public.zad_forecasts f
        where f.user_id = m.user_id and f.kind = 'side_money' and f.settled_at is null
     );
  get diagnostics v_made_side = row_count;

  -- النطاق اتغطّى؟ بس لو التوقع كان له نطاق، والحكم له دليل (أسبوع فيه ٣ مصاريف+ والفعلي > ٠، أو «هيخلص» خلص فعلاً).
  update public.zad_forecasts f
     set in_range = case
           when f.kind = 'weekly_spend' then case when f.recorded >= 3 and f.actual > 0 then f.actual between f.low and f.high end
           when f.kind = 'runs_out' then case when f.outcome = 'out' then f.actual between f.low and f.high end
           when f.kind = 'month_spend' then case when f.recorded >= 5 and f.actual > 0 then f.actual between f.low and f.high end
           when f.kind = 'side_money' then case when f.recorded >= 1 and f.actual > 0 then f.actual between f.low and f.high end
         end
   where f.settled_at = p_now and f.low is not null and f.in_range is null;

  return jsonb_build_object('settled', v_settled, 'made', v_made, 'settled_runs_out', v_settled_out, 'made_runs_out', v_made_out,
                            'settled_month', v_settled_month, 'made_month', v_made_month,
                            'settled_side_money', v_settled_side, 'made_side_money', v_made_side);
end
$fn$;

revoke all on function public.zad_forecasts_tick(timestamptz) from public, anon, authenticated;
grant execute on function public.zad_forecasts_tick(timestamptz) to service_role;

/** نفس تعريف 20261128240000، والاسمي ٦٠٪ لكل نوع نطاقه p20..p80. */
create or replace function public.zad_forecast_range_coverage(p_now timestamptz default now(), p_days int default 90)
returns jsonb
language sql
stable
security definer
set search_path to 'public'
as $fn$
  select coalesce(jsonb_object_agg(k.kind, jsonb_build_object(
           'judged', k.judged, 'covered', k.covered,
           'coverage_pct', round(100.0 * k.covered / nullif(k.judged, 0)),
           'nominal_pct', case when k.kind in ('weekly_spend', 'month_spend', 'side_money') then 60 else 50 end,
           'enough', k.judged >= 5)), '{}'::jsonb)
    from (select kind, count(*) filter (where in_range is not null) as judged, count(*) filter (where in_range) as covered
            from public.zad_forecasts
           where settled_at is not null and settled_at > p_now - make_interval(days => p_days) and settled_at <= p_now
           group by kind) k;
$fn$;
revoke all on function public.zad_forecast_range_coverage(timestamptz, int) from public, anon, authenticated;
grant execute on function public.zad_forecast_range_coverage(timestamptz, int) to service_role;

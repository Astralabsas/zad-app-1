-- P3.5: نوعين جداد في دفتر التوقعات، كل واحد بنطاق وقفل تلقائي بالفعلي (نفس قواعد الأمانة: من غير دليل كفاية مفيش نطاق، ومفيش حاجة بتتخترع).
--
--   • month_spend (صرف الدورة): المتوقع = متوسط الصرف الأسبوعي (user_behavior_profile، لازم طازة ≤ ١٤ يوم) × أيام الدورة ÷ ٧،
--     والدورة من zad_budget_period للعميل (نفس تعريف الميزانية). بيتقفل لما الدورة تخلص: الفعلي = مصروفات الدورة كلها
--     (من بدايتها مش من لحظة الفتح، فالتوقع والفعلي على نفس المدى). حكم له دليل = ≥ ١٠ مصاريف والفعلي > ٠.
--     النطاق = p20..p80 من آخر ≤ ٦ دورات اتقفلت بدليل، بشرط ≥ ٣، وإلا من غير نطاق.
--   • side_income (فلوس جانبية): دخل الأسبوع الجاي غير المرتب. «المرتب» = أكبر دخل (txn_kind=income) في كل شهر
--     ميلادي (UTC)، والباقي جانبي. الفتح بيحتاج ≥ ٢ دخل جانبي في آخر ٥٦ يوم، والمتوقع = مجموعهم ÷ ٨ أسابيع.
--     الفعلي = الدخل الجانبي في الأسبوع. recorded = كل حركات العميل في الأسبوع (نشاط التسجيل): أسبوع بأقل من ٣ حركات
--     مش دليل، لأن صفر جانبي ممكن يبقى صفر حقيقي أو تسجيل واقف. النطاق = p20..p80 من آخر ≤ ٨ أسابيع بدليل، بشرط ≥ ٤.
--     محدودية معروفة: لو المرتب لسه ماوصلش الشهر ده، أكبر دخل جانبي بيتحسب مرتب وقت القفل.
--   • zad_forecasts_tick: اتنسخت من تعريف 20261128240000 وزادت عليها الأنواع الجديدة بس. صرف الأسبوع و«هيخلص» زي ما هما.
--   • zad_forecast_range_coverage: الاسمي ٦٠ للأسبوع والشهر والجانبي (p20..p80)، و٥٠ لـ«هيخلص».

alter table public.zad_forecasts drop constraint if exists zad_forecasts_kind_check;
alter table public.zad_forecasts add constraint zad_forecasts_kind_check
  check (kind in ('weekly_spend', 'runs_out', 'month_spend', 'side_income'));

-- الأنواع الجديدة على شكل الأسبوع: الفعلي والتسجيل بيتقفلوا مع بعض ومن غير subject/outcome. «هيخلص» زي ما هو.
alter table public.zad_forecasts drop constraint if exists zad_forecasts_settled;
alter table public.zad_forecasts add constraint zad_forecasts_settled check (
  case when kind in ('weekly_spend', 'month_spend', 'side_income')
    then (settled_at is null) = (actual is null) and (actual is null) = (recorded is null) and subject is null
    else subject is not null and (settled_at is null) = (outcome is null) and (actual is null or outcome = 'out')
  end
);

/** الدخل الجانبي (غير المرتب) للعميل في [p_from, p_to): المجموع والعدد. المرتب = أكبر دخل في كل شهر UTC. */
create or replace function public.zad_side_income(p_user uuid, p_from timestamptz, p_to timestamptz)
returns table (total numeric, n int)
language sql
stable
set search_path to 'public'
as $fn$
  select coalesce(sum(x.amount), 0)::numeric, count(*)::int
    from (select t.amount, t.created_at,
                 row_number() over (partition by date_trunc('month', t.created_at at time zone 'UTC')
                                    order by t.amount desc, t.created_at, t.id) as rn
            from public.zad_transactions t
           where t.user_id = p_user and t.txn_kind = 'income' and coalesce(t.amount, 0) > 0
             and (t.created_at at time zone 'UTC') >= date_trunc('month', p_from at time zone 'UTC')
             and (t.created_at at time zone 'UTC') < date_trunc('month', (p_to - interval '1 microsecond') at time zone 'UTC') + interval '1 month') x
   where x.rn > 1 and x.created_at >= p_from and x.created_at < p_to;
$fn$;

/** نطاق الشهر/الجانبي من تاريخ العميل: {n, p20, p80}. n = عدد الفترات اللي بدليل (آخر ٦ دورات / ٨ أسابيع). */
create or replace function public.zad_forecast_band_ext(p_user uuid, p_kind text)
returns jsonb
language sql
stable
set search_path to 'public'
as $fn$
  select jsonb_build_object('n', count(*), 'p20', percentile_cont(0.2) within group (order by actual),
                            'p80', percentile_cont(0.8) within group (order by actual))
    from (select actual from public.zad_forecasts
           where user_id = p_user and kind = p_kind and settled_at is not null
             and ((p_kind = 'month_spend' and recorded >= 10 and actual > 0) or (p_kind = 'side_income' and recorded >= 3))
           order by settled_at desc limit (case p_kind when 'month_spend' then 6 else 8 end)) w;
$fn$;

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
  v_settled_side int;
  v_made_month int;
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

  -- ── صرف الدورة (جديد): الفعلي = مصروفات الدورة كلها من بدايتها ──
  with due as (
    select f.id,
           coalesce(sum(t.amount) filter (where t.id is not null), 0) as spent,
           count(t.id) as n
      from public.zad_forecasts f
      left join public.zad_transactions t
        on t.user_id = f.user_id and t.is_expense
       and t.created_at >= coalesce((f.basis ->> 'period_start')::timestamptz, f.made_at) and t.created_at < f.due_at
     where f.settled_at is null and f.due_at <= p_now and f.kind = 'month_spend'
     group by f.id
  )
  update public.zad_forecasts f
     set actual = round(due.spent::numeric, 2), recorded = due.n, settled_at = p_now
    from due where f.id = due.id;
  get diagnostics v_settled_month = row_count;

  -- ── الفلوس الجانبية (جديد): الفعلي = الدخل الجانبي في الأسبوع، recorded = كل حركات العميل فيه ──
  with due as (
    select f.id, s.total,
           (select count(*) from public.zad_transactions t
             where t.user_id = f.user_id and t.created_at >= f.made_at and t.created_at < f.due_at) as activity
      from public.zad_forecasts f
     cross join lateral public.zad_side_income(f.user_id, f.made_at, f.due_at) s
     where f.settled_at is null and f.due_at <= p_now and f.kind = 'side_income'
  )
  update public.zad_forecasts f
     set actual = round(due.total, 2), recorded = due.activity, settled_at = p_now
    from due where f.id = due.id;
  get diagnostics v_settled_side = row_count;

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

  -- ── فتح توقع الدورة (جديد): نفس بوابة الأسبوع (ملف طازة ومتوسط > ٠)، والدورة من zad_budget_period ──
  insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, basis, low, high, range_basis)
  select b.user_id, 'month_spend', p_now, p.ends_at,
         round(b.avg_weekly_spending * (p.period_end - p.period_start) / 7.0, 2),
         jsonb_build_object('source', 'user_behavior_profile.avg_weekly_spending x cycle days / 7',
                            'profile_at', b.last_updated_at, 'period_start', p.starts_at, 'period_end', p.ends_at),
         case when (w.band ->> 'n')::int >= 3
              then round(least((w.band ->> 'p20')::numeric, b.avg_weekly_spending * (p.period_end - p.period_start) / 7.0), 2) end,
         case when (w.band ->> 'n')::int >= 3
              then round(greatest((w.band ->> 'p80')::numeric, b.avg_weekly_spending * (p.period_end - p.period_start) / 7.0), 2) end,
         case when (w.band ->> 'n')::int >= 3 then format('p20-p80 of %s settled cycles with evidence', w.band ->> 'n') end
    from public.user_behavior_profile b
   cross join lateral public.zad_budget_period(p_now, b.user_id) p
   cross join lateral (select public.zad_forecast_band_ext(b.user_id, 'month_spend') as band) w
   where b.avg_weekly_spending > 0
     and b.last_updated_at > p_now - interval '14 days'
     and p.ends_at > p_now
     and exists (select 1 from auth.users u where u.id = b.user_id)
     and not exists (
       select 1 from public.zad_forecasts f
        where f.user_id = b.user_id and f.kind = 'month_spend' and f.settled_at is null
     );
  get diagnostics v_made_month = row_count;

  -- ── فتح الفلوس الجانبية (جديد): ≥ ٢ دخل جانبي في آخر ٥٦ يوم، والمتوقع مجموعهم ÷ ٨ أسابيع ──
  insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, basis, low, high, range_basis)
  select u.id, 'side_income', p_now, p_now + interval '7 days', round(s.total / 8.0, 2),
         jsonb_build_object('source', 'zad_transactions income minus monthly top income, last 56 days / 8', 'n', s.n),
         case when (w.band ->> 'n')::int >= 4 then round(least((w.band ->> 'p20')::numeric, s.total / 8.0), 2) end,
         case when (w.band ->> 'n')::int >= 4 then round(greatest((w.band ->> 'p80')::numeric, s.total / 8.0), 2) end,
         case when (w.band ->> 'n')::int >= 4 then format('p20-p80 of %s settled weeks with evidence', w.band ->> 'n') end
    from auth.users u
   cross join lateral public.zad_side_income(u.id, p_now - interval '56 days', p_now) s
   cross join lateral (select public.zad_forecast_band_ext(u.id, 'side_income') as band) w
   where s.n >= 2 and s.total > 0
     and not exists (
       select 1 from public.zad_forecasts f
        where f.user_id = u.id and f.kind = 'side_income' and f.settled_at is null
     );
  get diagnostics v_made_side = row_count;

  -- النطاق اتغطّى؟ بس لو التوقع كان له نطاق، والحكم له دليل (أسبوع فيه ٣ مصاريف+ والفعلي > ٠، أو «هيخلص» خلص فعلاً).
  update public.zad_forecasts f
     set in_range = case
           when f.kind = 'weekly_spend' then case when f.recorded >= 3 and f.actual > 0 then f.actual between f.low and f.high end
           when f.kind = 'runs_out' then case when f.outcome = 'out' then f.actual between f.low and f.high end
           when f.kind = 'month_spend' then case when f.recorded >= 10 and f.actual > 0 then f.actual between f.low and f.high end
           when f.kind = 'side_income' then case when f.recorded >= 3 then f.actual between f.low and f.high end
         end
   where f.settled_at = p_now and f.low is not null and f.in_range is null;

  return jsonb_build_object('settled', v_settled, 'made', v_made, 'settled_runs_out', v_settled_out, 'made_runs_out', v_made_out,
                            'settled_month', v_settled_month, 'made_month', v_made_month,
                            'settled_side', v_settled_side, 'made_side', v_made_side);
end
$fn$;

revoke all on function public.zad_forecasts_tick(timestamptz) from public, anon, authenticated;
grant execute on function public.zad_forecasts_tick(timestamptz) to service_role;
revoke all on function public.zad_side_income(uuid, timestamptz, timestamptz) from public, anon, authenticated;
revoke all on function public.zad_forecast_band_ext(uuid, text) from public, anon, authenticated;
grant execute on function public.zad_side_income(uuid, timestamptz, timestamptz), public.zad_forecast_band_ext(uuid, text) to service_role;

/** تغطية النطاق لكل نوع في آخر p_days يوم: كام حكم، كام وقع جوه النطاق، والنسبة مقابل الاسمي. */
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
           'nominal_pct', case when k.kind in ('weekly_spend', 'month_spend', 'side_income') then 60 else 50 end,
           'enough', k.judged >= 5)), '{}'::jsonb)
    from (select kind, count(*) filter (where in_range is not null) as judged, count(*) filter (where in_range) as covered
            from public.zad_forecasts
           where settled_at is not null and settled_at > p_now - make_interval(days => p_days) and settled_at <= p_now
           group by kind) k;
$fn$;
revoke all on function public.zad_forecast_range_coverage(timestamptz, int) from public, anon, authenticated;
grant execute on function public.zad_forecast_range_coverage(timestamptz, int) to service_role;

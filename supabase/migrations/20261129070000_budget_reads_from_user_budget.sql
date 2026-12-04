-- P2.5b م٢ (ب): دوال الـinvoker اللي كانت بتقرا أعمدة الميزانية من zad_users بصلاحية المستخدم بقت بتقراها من zad_user_budget.
-- ليه مش غلاف definer بفحص auth.uid(): دوال definer تانية (تريجر تنبيه الأهل، الكرون) بتنادي zad_budget_state لمستخدم تاني
-- وفي الجلسة JWT بتاع حد غيره، فالفحص كان هيعمّيها غلط. invoker على zad_user_budget بيدّي نفس نتيجة RLS بالظبط:
-- صاحب الحساب غير القاصر وولي الأمر لقاصره بيشوفوا الأرقام، والقاصر (وأي حد غريب) مالوش صف فبيبقى زي حساب من غير حد مؤكد
-- (monthly_limit فاضي)، وودوال الكرون/الدوال definer (owner) مابتتأثرش بالـRLS.
-- سلوك البالغ مابيتغيرش: المرايا (zad_user_budget_mirror) بتخلي الصف نسخة طبق الأصل من zad_users.
-- الأعمدة اللي مش ميزانية (country, currency) فاضلة من zad_users. الجسم هو آخر تعريف بتاع كل دالة، والتغيير الوحيد سطر القراية.
-- zad_period_bounds/zad_cycle_bounds دوال صافية (مابتقراش جداول)، وupdate_budget_on_transaction اتشالت (20260726033732).
-- يعتمد على 20261128260000_user_budget_split.sql.

create or replace function public.zad_budget_state_legacy(p_user uuid, p_tz text default null)
returns jsonb language plpgsql stable set search_path = public as $function$
declare
  v_user record;
  v_tz text;
  v_asof date;
  v_start date;
  v_end date;
  v_limit numeric;
  v_spent numeric;
  v_income numeric;
  v_income_allocated numeric;
  v_income_pending numeric;
  v_income_items jsonb;
  v_remaining numeric;
  v_committed numeric;
  v_obligations numeric;
  v_subscriptions numeric;
  v_next_due jsonb;
  v_items jsonb;
  v_by_category jsonb;
  v_available numeric;
  v_cash numeric;
  v_len int;
  v_elapsed int;
  v_left int;
  v_velocity numeric;
  v_daily numeric;
  v_threat text;
  v_unverified int;
begin
  select b.monthly_limit, b.limit_confirmed_at, b.cycle_start_day, b.cycle_anchor, u.currency, u.country
    into v_user
    from public.zad_users u
    left join public.zad_user_budget b on b.user_id = u.id
   where u.id = p_user;

  v_tz := coalesce(nullif(p_tz, ''), public.zad_market_timezone(v_user.country));
  begin
    v_asof := (now() at time zone v_tz)::date;
  exception when others then
    v_tz := 'UTC';
    v_asof := (now() at time zone 'UTC')::date;
  end;

  select cycle_start, cycle_end into v_start, v_end
  from public.zad_cycle_bounds(v_asof, v_user.cycle_start_day,
                               coalesce(v_user.cycle_anchor, 'day_of_month'), v_user.country);

  v_limit := case when coalesce(v_user.monthly_limit, 0) > 0 then v_user.monthly_limit else null end;

  -- `income` stays the honest total of money that came in — the customer is still shown
  -- what they earned. Only `income_allocated` is allowed to move the ceiling.
  select
    coalesce(sum(amount) filter (where txn_kind = 'expense'), 0),
    coalesce(sum(amount) filter (where txn_kind = 'income'), 0),
    coalesce(sum(amount) filter (where txn_kind = 'income' and counts_toward_budget is true), 0),
    coalesce(sum(amount) filter (where txn_kind = 'income' and counts_toward_budget is null), 0),
    count(*) filter (where txn_kind in ('expense','income') and coalesce(is_verified, false) = false)
  into v_spent, v_income, v_income_allocated, v_income_pending, v_unverified
  from public.zad_transactions
  where user_id = p_user
    and (created_at at time zone v_tz)::date >= v_start
    and (created_at at time zone v_tz)::date <  v_end;

  select coalesce(jsonb_agg(x order by x ->> 'created_at' desc), '[]'::jsonb) into v_income_items
  from (
    select jsonb_build_object(
      'id', id, 'title', title, 'amount', round(amount::numeric, 2),
      'created_at', created_at) as x
    from public.zad_transactions
    where user_id = p_user and txn_kind = 'income' and counts_toward_budget is null
      and (created_at at time zone v_tz)::date >= v_start
      and (created_at at time zone v_tz)::date <  v_end
    order by created_at desc
    limit 10
  ) i;

  v_remaining := case when v_limit is null then null else v_limit - v_spent + v_income_allocated end;

  select coalesce(sum(amount), 0) into v_obligations
  from public.zad_obligations
  where user_id = p_user and active and confirmed
    and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) is not null
    and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) <= v_end;

  select coalesce(sum(amount), 0) into v_subscriptions
  from public.zad_subscriptions
  where user_id = p_user and is_active
    and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) is not null
    and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) <= v_end;

  v_committed := v_obligations + v_subscriptions;
  v_available := case when v_remaining is null then null else v_remaining - v_committed end;

  select coalesce(jsonb_agg(x order by x->>'next_due'), '[]'::jsonb) into v_items from (
    select jsonb_build_object(
      'title', title, 'amount', round(amount::numeric, 2), 'kind', kind,
      'next_due', public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof)) as x
    from public.zad_obligations
    where user_id = p_user and active and confirmed
      and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) is not null
      and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) <= v_end
    union all
    select jsonb_build_object(
      'title', title, 'amount', round(amount::numeric, 2), 'kind', 'subscription',
      'next_due', public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof)) as x
    from public.zad_subscriptions
    where user_id = p_user and is_active
      and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) is not null
      and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) <= v_end
  ) s;

  v_next_due := v_items -> 0;

  select coalesce(jsonb_object_agg(cat, amt), '{}'::jsonb) into v_by_category from (
    select coalesce(nullif(category, ''), 'أخرى') as cat, round(sum(amount)::numeric, 2) as amt
    from public.zad_transactions
    where user_id = p_user and txn_kind = 'expense'
      and (created_at at time zone v_tz)::date >= v_start
      and (created_at at time zone v_tz)::date <  v_end
    group by 1
  ) c;

  v_cash := public.zad_cash_balance(p_user);

  v_len := greatest((v_end - v_start), 1);
  v_elapsed := greatest((v_asof - v_start) + 1, 1);
  v_left := greatest((v_end - v_asof), 0);

  v_velocity := case
    when v_limit is null then null
    when v_limit * v_elapsed / v_len <= 0 then 0
    else v_spent / (v_limit * v_elapsed / v_len)
  end;

  v_daily := case
    when v_remaining is null then null
    when v_left > 0 then v_remaining / v_left
    else v_remaining
  end;

  v_threat := case
    when v_remaining is null then 'UNKNOWN'
    when v_remaining < 0 then 'OVER'
    when v_velocity > 1.3 then 'DANGER'
    when v_velocity > 1.05 then 'WATCH'
    else 'SAFE'
  end;

  return jsonb_build_object(
    'user_id', p_user,
    'timezone', v_tz,
    'as_of', v_asof,
    'currency', v_user.currency,
    'country', v_user.country,
    'cycle_start', v_start,
    'cycle_end', v_end,
    'cycle_length_days', v_len,
    'days_elapsed', v_elapsed,
    'days_left', v_left,
    'monthly_limit', round(v_limit, 2),
    'limit_confirmed', v_user.limit_confirmed_at is not null,
    'spent', round(v_spent, 2),
    'income', round(v_income, 2),
    'income_allocated', round(v_income_allocated, 2),
    'income_pending', round(v_income_pending, 2),
    'income_awaiting_decision', v_income_items,
    'remaining', round(v_remaining, 2),
    'committed', round(v_committed, 2),
    'committed_obligations', round(v_obligations, 2),
    'committed_subscriptions', round(v_subscriptions, 2),
    'committed_items', v_items,
    'next_obligation_due', v_next_due,
    'by_category', v_by_category,
    'available', round(v_available, 2),
    'cash_on_hand', round(v_cash, 2),
    'daily_allowance_left', round(v_daily, 2),
    'velocity', round(v_velocity, 4),
    'threat', v_threat,
    'unverified_count', v_unverified,
    'computed_at', now()
  );
end;
$function$;

create or replace function public.zad_budget_state(p_user uuid, p_tz text default null)
 returns jsonb
 language plpgsql
 stable
 set search_path = public
as $function$
declare
  v_state jsonb;
  v_end date;
  v_items jsonb;
  v_committed numeric;
  v_obligations numeric;
  v_subscriptions numeric;
  v_available numeric;
  v_daily numeric;
  v_next jsonb;
  v_days_left int;
  v_opening numeric;
  v_has_opening boolean;
  v_income numeric;
  v_spent numeric;
  v_balance numeric;
  v_remaining numeric;
  v_velocity numeric;
  v_threat text;
  v_anchor timestamptz;
  v_tz text;
  v_unverified int;
  v_days_since numeric;
  v_by_category jsonb;
begin
  v_state := public.zad_budget_state_legacy(p_user, p_tz);
  v_end := (v_state ->> 'cycle_end')::date;
  v_days_left := coalesce((v_state ->> 'days_left')::int, 0);
  v_tz := coalesce(v_state ->> 'timezone', 'UTC');

  select coalesce(jsonb_agg(item order by item ->> 'next_due'), '[]'::jsonb)
    into v_items
  from jsonb_array_elements(coalesce(v_state -> 'committed_items', '[]'::jsonb)) item
  where (item ->> 'next_due')::date < v_end;

  -- مبلغ الكشف (20261010190000): ميعاد جاي قبل نهاية الدورة وتكلفته اللي العميل قالها.
  select coalesce(jsonb_agg(item order by item ->> 'next_due'), '[]'::jsonb)
    into v_items
  from (
    select item from jsonb_array_elements(v_items) item
    union all
    select jsonb_build_object(
             'title', a.title,
             'amount', a.expected_cost,
             'kind', 'appointment',
             'next_due', to_char((a.starts_at at time zone v_tz)::date, 'YYYY-MM-DD'),
             'appointment_id', a.id)
    from public.zad_appointments a
    where a.user_id = p_user
      and a.status = 'upcoming'
      and a.expected_cost > 0
      and a.starts_at >= now()
      and (a.starts_at at time zone v_tz)::date < v_end
  ) all_items;

  select coalesce(sum((item ->> 'amount')::numeric), 0),
         coalesce(sum((item ->> 'amount')::numeric) filter (where item ->> 'kind' <> 'subscription'), 0),
         coalesce(sum((item ->> 'amount')::numeric) filter (where item ->> 'kind' = 'subscription'), 0)
    into v_committed, v_obligations, v_subscriptions
  from jsonb_array_elements(v_items) item;

  v_has_opening := (v_state ->> 'monthly_limit') is not null;
  v_opening := coalesce((v_state ->> 'monthly_limit')::numeric, 0);

  select balance_anchored_at into v_anchor from public.zad_user_budget where user_id = p_user;

  v_by_category := v_state -> 'by_category';
  if v_anchor is null then
    v_income     := coalesce((v_state ->> 'income')::numeric, 0);
    v_spent      := coalesce((v_state ->> 'spent')::numeric, 0);
    v_unverified := coalesce((v_state ->> 'unverified_count')::int, 0);
  else
    select
      coalesce(sum(amount) filter (where txn_kind = 'income'), 0),
      coalesce(sum(amount) filter (where txn_kind = 'expense'), 0),
      count(*) filter (where txn_kind in ('expense','income') and coalesce(is_verified, false) = false)
    into v_income, v_spent, v_unverified
    from public.zad_transactions
    where user_id = p_user
      and created_at >= v_anchor;

    -- Same window as v_spent, so the categories add up to «spent».
    select coalesce(jsonb_object_agg(cat, total), '{}'::jsonb)
      into v_by_category
    from (
      select coalesce(nullif(btrim(category), ''), 'أخرى') as cat, round(sum(amount)::numeric, 2) as total
      from public.zad_transactions
      where user_id = p_user
        and created_at >= v_anchor
        and txn_kind = 'expense'
      group by 1
    ) c;
  end if;

  v_balance := v_opening + v_income - v_spent;

  v_remaining := case when v_has_opening then v_balance else null end;
  v_available := case when v_remaining is null then null else v_remaining - v_committed end;
  v_daily := case
    when v_available is null then null
    when v_days_left > 0 then v_available / v_days_left
    else v_available
  end;
  v_next := v_items -> 0;

  v_days_since := case
    when v_anchor is null then greatest(coalesce((v_state ->> 'days_elapsed')::int, 1), 1)
    else greatest(extract(epoch from (now() - v_anchor)) / 86400.0, 1)
  end;
  v_velocity := case
    when (v_opening + v_income) <= 0 then null
    else v_spent / ((v_opening + v_income)
                    * v_days_since
                    / greatest(coalesce((v_state ->> 'cycle_length_days')::int, 1), 1))
  end;

  v_threat := public.zad_budget_threat(
    v_has_opening, v_balance, v_spent, v_opening + v_income, v_days_since,
    coalesce((v_state ->> 'cycle_length_days')::int, 1));

  return v_state || jsonb_build_object(
    'committed', round(v_committed, 2),
    'committed_obligations', round(v_obligations, 2),
    'committed_subscriptions', round(v_subscriptions, 2),
    'committed_items', v_items,
    'next_obligation_due', v_next,
    'opening_balance', round(v_opening, 2),
    'balance_anchored_at', v_anchor,
    'spent', round(v_spent, 2),
    'income', round(v_income, 2),
    'unverified_count', v_unverified,
    'balance', round(v_balance, 2),
    'remaining', round(v_remaining, 2),
    'available', round(v_available, 2),
    'daily_allowance_left', round(v_daily, 2),
    'velocity', round(v_velocity, 4),
    'threat', v_threat,
    'by_category', coalesce(v_by_category, '{}'::jsonb)
  );
end;
$function$;

create or replace function public.zad_budget_period(
  p_at timestamptz default now(),
  p_user uuid default auth.uid()
) returns table (
  period_start      date,
  period_end        date,
  starts_at         timestamptz,
  ends_at           timestamptz,
  time_zone         text,
  cycle_start_day   int,
  cycle_anchor      text,
  is_calendar_month boolean
)
language sql stable set search_path = public as $$
  select b.period_start,
         b.period_end,
         b.period_start::timestamp at time zone tz.name,
         b.period_end::timestamp   at time zone tz.name,
         tz.name,
         ub.cycle_start_day,
         ub.cycle_anchor,
         ub.cycle_start_day is null
    from public.zad_users u
    join public.zad_user_budget ub on ub.user_id = u.id
   cross join lateral (select public.zad_market_timezone(u.country) as name) tz
   cross join lateral public.zad_period_bounds(
           (p_at at time zone tz.name)::date,
           ub.cycle_start_day, ub.cycle_anchor, u.country) b
   where u.id = p_user;
$$;

create or replace function public.zad_brain_self_review(p_user uuid)
returns jsonb language sql stable as $$
  with velocity_checks as (
    select i.id, extract(year from i.created_at)::int as yr, extract(month from i.created_at)::int as mo
    from public.zad_insights i
    where i.user_id = p_user and i.dedupe_key like 'velocity_%'
      and extract(day from i.created_at) <= 10
      and i.created_at < date_trunc('month', now())
      and i.created_at >= now() - interval '75 days'
  ),
  velocity_outcomes as (
    select v.id,
      case when coalesce((
        select sum(t.amount) from public.zad_transactions t
        where t.user_id = p_user and t.txn_kind = 'expense'
          and date_trunc('month', t.created_at) = make_date(v.yr, v.mo, 1)
      ), 0) <= coalesce((select monthly_limit from public.zad_user_budget where user_id = p_user), 0)
      then 'incorrect' else 'correct' end as verdict
    from velocity_checks v
  ),
  low_stock_checks as (
    select i.id, i.about_item, i.created_at
    from public.zad_insights i
    where i.user_id = p_user and i.dedupe_key like 'low_stock_%'
      and i.created_at >= now() - interval '30 days'
  ),
  low_stock_outcomes as (
    select l.id,
      case when exists (
        select 1 from public.zad_transactions t
        where t.user_id = p_user and t.txn_kind = 'expense'
          and t.created_at > l.created_at
          and t.title ilike '%' || l.about_item || '%'
      ) then 'correct' else 'incorrect' end as verdict
    from low_stock_checks l
  )
  select jsonb_build_object(
    'velocity_checked', (select count(*) from velocity_outcomes),
    'velocity_incorrect', (select count(*) from velocity_outcomes where verdict = 'incorrect'),
    'low_stock_checked', (select count(*) from low_stock_outcomes),
    'low_stock_incorrect', (select count(*) from low_stock_outcomes where verdict = 'incorrect')
  );
$$;

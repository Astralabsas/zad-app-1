-- What dose_size_test needs and this chain lacks, copied from the real schema.
set check_function_bodies = off;
CREATE OR REPLACE FUNCTION public.zad_is_minor_user(p_who uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select p_who is not null and (
    exists (select 1 from public.family_members where user_id = p_who and child_mode)
    or exists (select 1 from public.zad_household_members
                where linked_user_id = p_who and kind = 'child' and archived_at is null));
$function$;
alter table public.zad_pharmacy_items add column if not exists units_per_dose numeric;
alter table public.zad_pharmacy_items add column if not exists is_private boolean;
CREATE OR REPLACE FUNCTION public.zad_i_am_minor()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select public.zad_is_minor_user(auth.uid());
$function$;
alter table public.family_members add column if not exists child_mode boolean;
CREATE OR REPLACE FUNCTION public.zad_market_timezone(p_country text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select case upper(coalesce(p_country, ''))
    when 'SA' then 'Asia/Riyadh'      when 'EG' then 'Africa/Cairo'
    when 'AE' then 'Asia/Dubai'       when 'KW' then 'Asia/Kuwait'
    when 'QA' then 'Asia/Qatar'       when 'BH' then 'Asia/Bahrain'
    when 'OM' then 'Asia/Muscat'      when 'JO' then 'Asia/Amman'
    when 'LB' then 'Asia/Beirut'      when 'IQ' then 'Asia/Baghdad'
    when 'SY' then 'Asia/Damascus'    when 'YE' then 'Asia/Aden'
    when 'PS' then 'Asia/Gaza'        when 'LY' then 'Africa/Tripoli'
    when 'SD' then 'Africa/Khartoum'  when 'MA' then 'Africa/Casablanca'
    when 'TN' then 'Africa/Tunis'     when 'DZ' then 'Africa/Algiers'
    when 'TR' then 'Europe/Istanbul'
    when 'US' then 'America/New_York' when 'CA' then 'America/Toronto'
    when 'GB' then 'Europe/London'    when 'DE' then 'Europe/Berlin'
    when 'FR' then 'Europe/Paris'
    else 'Africa/Cairo'
  end;
$function$;
alter table public.zad_pharmacy_items add column if not exists has_invalid_dose_time boolean;
CREATE OR REPLACE FUNCTION public.zad_view_num(p_value numeric, p_source text)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select jsonb_build_object('value', p_value, 'source', p_source) $function$;
create table if not exists public.zad_consumption (user_id uuid, item_name text, avg_daily_qty double precision default 0, sample_count integer default 0, rate_known boolean default false, last_computed_at timestamp with time zone default now());
CREATE OR REPLACE FUNCTION public.zad_try_date(p_text text)
 RETURNS date
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  RETURN left(btrim(p_text), 10)::date;
EXCEPTION WHEN others THEN
  RETURN NULL;
END $function$;
create table if not exists public.zad_waste_log (id uuid default gen_random_uuid(), user_id uuid, item_name text, quantity numeric, unit text, logged_at timestamp with time zone default now());
create table if not exists public.zad_subscriptions (id uuid default gen_random_uuid(), user_id uuid, title text, amount double precision, renewal_date text, category text, created_at timestamp with time zone default now(), is_active boolean default true, billing_cycle text default 'MONTHLY'::text, due_day integer, auto_deduct boolean default false, type text default 'subscription'::text, provider text, source text default 'user'::text);
CREATE OR REPLACE FUNCTION public.zad_subscription_next_renewal(p_renewal_date text, p_due_day integer, p_billing_cycle text, p_asof date)
 RETURNS date
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
declare
  v_anchor date;
  v_day int;
  v_next date;
  v_guard int := 0;
begin
  if p_asof is null then return null; end if;

  -- 1. A real ISO date is the customer's most explicit statement of intent.
  if p_renewal_date is not null
     and substring(p_renewal_date from 1 for 10) ~ '^\d{4}-\d{2}-\d{2}$' then
    begin
      v_anchor := substring(p_renewal_date from 1 for 10)::date;
    exception when others then
      v_anchor := null;   -- '2026-02-31' parses by regex but not by date
    end;
  end if;

  -- 2. due_day is a real column that nothing was reading. '30 مارس' and '20' both mean a
  --    day of the month, and that is recoverable where a full date is not.
  if v_anchor is null then
    v_day := coalesce(p_due_day, (substring(coalesce(p_renewal_date, '') from '\d{1,2}'))::int);
    if v_day is null or v_day < 1 or v_day > 31 then return null; end if;
    v_anchor := make_date(
      extract(year from p_asof)::int, extract(month from p_asof)::int,
      least(v_day, extract(day from (date_trunc('month', p_asof) + interval '1 month - 1 day'))::int));
  else
    v_day := extract(day from v_anchor)::int;
  end if;

  -- 3. Step forward to the first occurrence that has not already happened. The guard is
  --    not defensive dressing: a weekly cycle anchored years back would otherwise loop
  --    thousands of times inside a function called on every budget read.
  v_next := v_anchor;
  while v_next < p_asof and v_guard < 600 loop
    v_guard := v_guard + 1;
    v_next := case upper(coalesce(p_billing_cycle, 'MONTHLY'))
      when 'YEARLY' then (v_next + interval '1 year')::date
      when 'ANNUAL' then (v_next + interval '1 year')::date
      when 'WEEKLY' then (v_next + interval '1 week')::date
      else make_date(
        extract(year from (v_next + interval '1 month'))::int,
        extract(month from (v_next + interval '1 month'))::int,
        least(v_day, extract(day from (date_trunc('month', v_next + interval '1 month')
                                       + interval '1 month - 1 day'))::int))
    end;
  end loop;
  if v_next < p_asof then return null; end if;
  return v_next;
end;
$function$;
create table if not exists public.zad_obligations (id uuid default gen_random_uuid(), user_id uuid, title text, amount numeric, kind text, due_day integer, due_date date, recurrence text default 'monthly'::text, auto_detected boolean default false, confirmed boolean default false, active boolean default true, created_at timestamp with time zone default now(), provider text, total_installments integer, remaining_installments integer);
CREATE OR REPLACE FUNCTION public.zad_obligation_next_due(p_recurrence text, p_due_day integer, p_due_date date, p_asof date)
 RETURNS date
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
declare
  v_step int;
  v_next date;
  v_day int;
begin
  if p_recurrence = 'once' then
    if p_due_date is null or p_due_date < p_asof then return null; end if;
    return p_due_date;
  end if;
  if p_due_day is null then return null; end if;

  v_step := case p_recurrence when 'quarterly' then 3 when 'yearly' then 12 else 1 end;
  v_day := least(p_due_day, extract(day from (date_trunc('month', p_asof) + interval '1 month - 1 day'))::int);
  v_next := make_date(extract(year from p_asof)::int, extract(month from p_asof)::int, v_day);
  while v_next < p_asof loop
    v_next := (v_next + (v_step || ' month')::interval)::date;
    v_next := make_date(
      extract(year from v_next)::int, extract(month from v_next)::int,
      least(p_due_day, extract(day from (date_trunc('month', v_next) + interval '1 month - 1 day'))::int));
  end loop;
  return v_next;
end;
$function$;
create table if not exists public.zad_maintenance_items (id uuid default gen_random_uuid(), user_id uuid, name text, category text default 'عام'::text, purchase_date text, warranty_expiry_date text, last_service_date text, service_interval_days integer, estimated_cost double precision default 0.0, notes text, created_at timestamp with time zone default now(), is_car boolean default false, car_id uuid, car_task text, odometer_km integer, odometer_date text, interval_km integer, last_service_km integer, due_date text);
alter table public.zad_shopping_list add column if not exists estimated_price double precision;
CREATE OR REPLACE FUNCTION public.zad_budget_state(p_user uuid, p_tz text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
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
      select coalesce(nullif(btrim(category), ''), 'أخرى') as cat, public.zad_round_money(p_user, sum(amount)::numeric) as total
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
    'committed', public.zad_round_money(p_user, v_committed),
    'committed_obligations', public.zad_round_money(p_user, v_obligations),
    'committed_subscriptions', public.zad_round_money(p_user, v_subscriptions),
    'committed_items', v_items,
    'next_obligation_due', v_next,
    'opening_balance', public.zad_round_money(p_user, v_opening),
    'balance_anchored_at', v_anchor,
    'spent', public.zad_round_money(p_user, v_spent),
    'income', public.zad_round_money(p_user, v_income),
    'unverified_count', v_unverified,
    'balance', public.zad_round_money(p_user, v_balance),
    'remaining', public.zad_round_money(p_user, v_remaining),
    'available', public.zad_round_money(p_user, v_available),
    'daily_allowance_left', public.zad_round_money(p_user, v_daily),
    'velocity', round(v_velocity, 4),
    'threat', v_threat,
    'by_category', coalesce(v_by_category, '{}'::jsonb)
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.zad_budget_state_legacy(p_user uuid, p_tz text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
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
  select b.monthly_limit, b.limit_confirmed_at, b.cycle_start_day, b.cycle_anchor, b.early_cycle_start, u.currency, u.country
    into v_user
    from public.zad_users u
    left join public.zad_user_budget b on b.user_id = u.id
   where u.id = p_user;

  v_tz := coalesce(nullif(p_tz, ''), public.zad_account_timezone(p_user));
  begin
    v_asof := (now() at time zone v_tz)::date;
  exception when others then
    v_tz := 'UTC';
    v_asof := (now() at time zone 'UTC')::date;
  end;

  select cycle_start, cycle_end into v_start, v_end
  from public.zad_cycle_bounds_early(v_asof, v_user.cycle_start_day,
                               coalesce(v_user.cycle_anchor, 'day_of_month'), v_user.country, v_user.early_cycle_start);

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
      'id', id, 'title', title, 'amount', round(amount::numeric, public.zad_money_decimals(v_user.currency)),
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
      'title', title, 'amount', round(amount::numeric, public.zad_money_decimals(v_user.currency)), 'kind', kind,
      'next_due', public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof)) as x
    from public.zad_obligations
    where user_id = p_user and active and confirmed
      and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) is not null
      and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) <= v_end
    union all
    select jsonb_build_object(
      'title', title, 'amount', round(amount::numeric, public.zad_money_decimals(v_user.currency)), 'kind', 'subscription',
      'next_due', public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof)) as x
    from public.zad_subscriptions
    where user_id = p_user and is_active
      and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) is not null
      and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) <= v_end
  ) s;

  v_next_due := v_items -> 0;

  select coalesce(jsonb_object_agg(cat, amt), '{}'::jsonb) into v_by_category from (
    select coalesce(nullif(category, ''), 'أخرى') as cat, round(sum(amount)::numeric, public.zad_money_decimals(v_user.currency)) as amt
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
    'monthly_limit', round(v_limit, public.zad_money_decimals(v_user.currency)),
    'limit_confirmed', v_user.limit_confirmed_at is not null,
    'spent', round(v_spent, public.zad_money_decimals(v_user.currency)),
    'income', round(v_income, public.zad_money_decimals(v_user.currency)),
    'income_allocated', round(v_income_allocated, public.zad_money_decimals(v_user.currency)),
    'income_pending', round(v_income_pending, public.zad_money_decimals(v_user.currency)),
    'income_awaiting_decision', v_income_items,
    'remaining', round(v_remaining, public.zad_money_decimals(v_user.currency)),
    'committed', round(v_committed, public.zad_money_decimals(v_user.currency)),
    'committed_obligations', round(v_obligations, public.zad_money_decimals(v_user.currency)),
    'committed_subscriptions', round(v_subscriptions, public.zad_money_decimals(v_user.currency)),
    'committed_items', v_items,
    'next_obligation_due', v_next_due,
    'by_category', v_by_category,
    'available', round(v_available, public.zad_money_decimals(v_user.currency)),
    'cash_on_hand', round(v_cash, public.zad_money_decimals(v_user.currency)),
    'daily_allowance_left', round(v_daily, public.zad_money_decimals(v_user.currency)),
    'velocity', round(v_velocity, 4),
    'threat', v_threat,
    'unverified_count', v_unverified,
    'computed_at', now()
  );
end;
$function$;
create table if not exists public.zad_user_budget (user_id uuid, budget double precision, monthly_limit numeric, emergency_fund_balance numeric default 0, cycle_anchor text, cycle_start_day integer, limit_confirmed_at timestamp with time zone, balance_anchored_at timestamp with time zone, travel_budget numeric, updated_at timestamp with time zone default now(), early_cycle_start date);
CREATE OR REPLACE FUNCTION public.zad_account_timezone(p_user uuid)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select coalesce(
    (select u.timezone from public.zad_users u where u.id = p_user),
    (select public.zad_market_timezone(u.country) from public.zad_users u where u.id = p_user),
    public.zad_market_timezone(null))
$function$;
alter table public.zad_users add column if not exists timezone text;
CREATE OR REPLACE FUNCTION public.zad_cycle_bounds_early(p_asof date, p_cycle_start_day integer, p_cycle_anchor text, p_country text, p_early date)
 RETURNS TABLE(cycle_start date, cycle_end date)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  with n as (
    select * from public.zad_cycle_bounds(p_asof, p_cycle_start_day, p_cycle_anchor, p_country)
  ), payday as (
    select b.cycle_end as d from public.zad_cycle_bounds(p_early, p_cycle_start_day, p_cycle_anchor, p_country) b
     where public.zad_cycle_early_ok(p_early, p_cycle_start_day, p_cycle_anchor, p_country)
  ), opened as (
    select p.d, b.cycle_end as closes from payday p
     cross join lateral public.zad_cycle_bounds(p.d, p_cycle_start_day, p_cycle_anchor, p_country) b
  )
  select case when o.d is not null and p_asof >= p_early and p_asof < o.closes then p_early else n.cycle_start end,
         case when o.d is null then n.cycle_end
              when p_asof >= p_early and p_asof < o.closes then o.closes
              when p_asof < p_early and n.cycle_end = o.d then p_early
              else n.cycle_end end
    from n left join opened o on true;
$function$;
CREATE OR REPLACE FUNCTION public.zad_cycle_bounds(p_asof date, p_cycle_start_day integer, p_cycle_anchor text, p_country text)
 RETURNS TABLE(cycle_start date, cycle_end date)
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select period_start, period_end
    from public.zad_period_bounds(
           p_asof, p_cycle_start_day, p_cycle_anchor, p_country);
$function$;
CREATE OR REPLACE FUNCTION public.zad_cycle_early_ok(p_early date, p_cycle_start_day integer, p_cycle_anchor text, p_country text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select p_early is not null and p_cycle_start_day is not null and exists (
    select 1 from public.zad_cycle_bounds(p_early, p_cycle_start_day, p_cycle_anchor, p_country) b
     where b.cycle_start < p_early and b.cycle_end - p_early between 1 and 15);
$function$;
CREATE OR REPLACE FUNCTION public.zad_period_bounds(p_on date, p_cycle_start_day integer, p_cycle_anchor text, p_country text)
 RETURNS TABLE(period_start date, period_end date)
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  with paydays as (
    select public.zad_period_payday(
             extract(year from p_on)::int, extract(month from p_on)::int + k,
             p_cycle_start_day, p_cycle_anchor, p_country) as day
      from generate_series(-1, 2) as k
     where p_cycle_start_day is not null
  )
  select date_trunc('month', p_on)::date,
         (date_trunc('month', p_on) + interval '1 month')::date
   where p_cycle_start_day is null
  union all
  select (select max(day) from paydays where day <= p_on),
         (select min(day) from paydays where day >  p_on)
   where p_cycle_start_day is not null;
$function$;
CREATE OR REPLACE FUNCTION public.zad_period_payday(p_year integer, p_month integer, p_day integer, p_anchor text, p_country text)
 RETURNS date
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
declare
  v_first date := (make_date(p_year, 1, 1) + make_interval(months => p_month - 1))::date;
  v_last  int  := extract(day from v_first + interval '1 month - 1 day')::int;
  v_date  date := v_first + (least(p_day, v_last) - 1);
begin
  if p_anchor = 'last_working_day' then
    while extract(dow from v_date)::int = any (public.zad_weekend_dows(p_country)) loop
      v_date := v_date - 1;
    end loop;
  end if;
  return v_date;
end;
$function$;
alter table public.zad_transactions add column if not exists is_verified boolean;
CREATE OR REPLACE FUNCTION public.zad_money_decimals(p_currency text)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case when upper(btrim(coalesce(p_currency, ''))) in ('KWD','BHD','OMR','JOD','TND','IQD','LYD') then 3 else 2 end
$function$;
CREATE OR REPLACE FUNCTION public.zad_cash_balance(p_user uuid)
 RETURNS numeric
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select round(coalesce(sum(
    case
      when txn_kind = 'transfer' and transfer_to = 'cash' then amount
      when txn_kind = 'expense'  and wallet = 'cash'      then -amount
      else 0
    end
  ), 0)::numeric, 2)
  from public.zad_transactions where user_id = p_user;
$function$;
create table if not exists public.zad_appointments (id uuid default gen_random_uuid(), user_id uuid, title text, kind text default 'personal'::text, starts_at timestamp with time zone, place_label text, remind_minutes_before integer default 30, recurrence text default 'once'::text, status text default 'upcoming'::text, source text default 'app'::text, notes text, created_at timestamp with time zone default now(), updated_at timestamp with time zone default now(), for_person text, expected_cost numeric, family_member_id uuid);
CREATE OR REPLACE FUNCTION public.zad_budget_threat(p_has_opening boolean, p_balance numeric, p_spent numeric, p_pool numeric, p_days_since numeric, p_cycle_days integer)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE PARALLEL SAFE
 SET search_path TO 'pg_catalog'
AS $function$
  select case
    when not coalesce(p_has_opening, false) then 'UNKNOWN'
    when p_balance < 0 then 'OVER'
    when coalesce(p_pool, 0) <= 0 then 'UNKNOWN'
    when coalesce(p_days_since, 0) < 7 then
      case when p_spent > p_pool * 0.5 then 'WATCH' else 'SAFE' end
    when p_spent / (p_pool * p_days_since / greatest(coalesce(p_cycle_days, 1), 1)) > 1.3 then 'DANGER'
    when p_spent / (p_pool * p_days_since / greatest(coalesce(p_cycle_days, 1), 1)) > 1.05 then 'WATCH'
    else 'SAFE'
  end;
$function$;
CREATE OR REPLACE FUNCTION public.zad_round_money(p_uid uuid, p_x numeric)
 RETURNS numeric
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select round(p_x, public.zad_money_decimals((select u.currency from public.zad_users u where u.id = p_uid)))
$function$;

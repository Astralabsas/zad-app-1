-- 1.8 Per-person language + timezone on the server.
-- zad_users.timezone (IANA, null = the market zone) and ui_language ('ar','en','tr', null = unknown).
-- Rollback: revert code; columns are nullable and unused by old code (drop them and zad_account_timezone;
-- re-apply 20261129070000 for zad_budget_state_legacy and 20261001170000 for zad_market_timezone).

create or replace function public.zad_valid_timezone(p_tz text)
returns boolean language sql stable set search_path = public, pg_catalog as $$
  select p_tz is not null and exists (select 1 from pg_catalog.pg_timezone_names n where n.name = p_tz)
$$;

alter table public.zad_users add column if not exists timezone text;
alter table public.zad_users add column if not exists ui_language text;
alter table public.zad_users drop constraint if exists zad_users_timezone_valid;
alter table public.zad_users add constraint zad_users_timezone_valid
  check (timezone is null or public.zad_valid_timezone(timezone)) not valid;
alter table public.zad_users drop constraint if exists zad_users_ui_language_check;
alter table public.zad_users add constraint zad_users_ui_language_check
  check (ui_language is null or ui_language in ('ar', 'en', 'tr'));

-- Body of 20261001170000 plus the markets outside the Arab world.
create or replace function public.zad_market_timezone(p_country text)
 returns text
 language sql
 immutable
 set search_path to 'public'
as $function$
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

-- The account's zone: the one the person chose, else their market's.
create or replace function public.zad_account_timezone(p_user uuid)
returns text language sql stable security definer set search_path = public as $$
  select coalesce(
    (select u.timezone from public.zad_users u where u.id = p_user),
    (select public.zad_market_timezone(u.country) from public.zad_users u where u.id = p_user),
    public.zad_market_timezone(null))
$$;
revoke all on function public.zad_account_timezone(uuid) from public, anon, authenticated;
grant execute on function public.zad_account_timezone(uuid) to service_role;

-- zad_budget_state_legacy: body of 20261129070000, only the v_tz line changed (zad_account_timezone).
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

  v_tz := coalesce(nullif(p_tz, ''), public.zad_account_timezone(p_user));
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

-- The app's way to set its own zone / language (a preference, not money: no intent kind). Own row only.
-- p_timezone: IANA name, or null to go back to the market zone; p_ui_language: 'ar' | 'en' | 'tr' or null (= leave alone).
create or replace function public.zad_set_my_locale(p_timezone text default null, p_ui_language text default null, p_clear_timezone boolean default false)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not_signed_in'; end if;
  if p_timezone is not null and not public.zad_valid_timezone(p_timezone) then raise exception 'bad_timezone'; end if;
  if p_ui_language is not null and p_ui_language not in ('ar', 'en', 'tr') then raise exception 'bad_language'; end if;
  update public.zad_users
     set timezone = case when p_clear_timezone then null else coalesce(p_timezone, timezone) end,
         ui_language = coalesce(p_ui_language, ui_language)
   where id = auth.uid();
end;
$$;
revoke all on function public.zad_set_my_locale(text, text, boolean) from public, anon;
grant execute on function public.zad_set_my_locale(text, text, boolean) to authenticated;

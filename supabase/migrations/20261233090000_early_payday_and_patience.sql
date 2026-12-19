-- قبض بدري، وتأكيدات بتستنى يوم، وتنبيهات ماتزنّش (بلاغ المالك ١٩/١٢: «مايعرفش إمتى بدأ الشهر حتى لو قبض بدري»).
--
-- ١. early_cycle_start: القبض نزل قبل ميعاده المرة دي ⇒ الدورة تبدأ من يومها وتنتهي عند القبض اللي بعد الجاي، ويوم القبض
--    المسجّل مابيتغيرش. القراية في مكان واحد (zad_cycle_bounds_early) والقارئين الاتنين بينادوه. الكتابة من الباب:
--    settings.cycle_start_set بـ{early_start}. القديم ({day}) زي ما هو وبيلغي البدري.
-- ٢. كارت الفاتورة والدوا على تليجرام كان بينتهي في ٣٠ دقيقة، والعميل كان بيصوّر نفس الفاتورة تاني وتتسجل مرتين ⇒ ٢٤ ساعة.
-- ٣. تنبيه قراية البنك مرة كل ٤ أيام، ودوا رصيده صفر مرة كل ٢١ يوم.
--
-- أجسام الدوال = آخر نسخة من كل واحدة، والمتغيّر بس السطور المتعلّقة بالتلاتة دول.
-- الرجوع: update zad_user_budget set early_cycle_start = null؛ وبعدها نفس الدوال من الملفات: 20261231998000،
-- 20261129070000، 20261128260000، 20261231992000، 20261025001500، 20261130140000، 20261107181900.

alter table public.zad_user_budget add column if not exists early_cycle_start date;
comment on column public.zad_user_budget.early_cycle_start is
  'The salary came before its usual day this once: the current cycle opened on this date. Ignored once that cycle ends.';

/** القبض في [p_early] سابق ميعاده بيوم لـ١٥ يوم (أكتر من كده ده مش بدري، ده يوم قبض تاني). */
create or replace function public.zad_cycle_early_ok(p_early date, p_cycle_start_day int, p_cycle_anchor text, p_country text)
returns boolean language sql immutable set search_path = public as $$
  select p_early is not null and p_cycle_start_day is not null and exists (
    select 1 from public.zad_cycle_bounds(p_early, p_cycle_start_day, p_cycle_anchor, p_country) b
     where b.cycle_start < p_early and b.cycle_end - p_early between 1 and 15);
$$;

/** zad_cycle_bounds ومعاها القبض البدري. من غيره، أو بعد ما دورته تخلص = نفس النتيجة القديمة بالظبط. */
-- shortcut: آخر قبض بدري بس هو المحفوظ، فسؤال عن دورة أقدم بيتحسب باليوم العادي؛ لو احتجنا التاريخ يبقى جدول.
create or replace function public.zad_cycle_bounds_early(
  p_asof date, p_cycle_start_day int, p_cycle_anchor text, p_country text, p_early date
) returns table (cycle_start date, cycle_end date)
language sql stable set search_path = public as $$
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
$$;

revoke all on function public.zad_cycle_early_ok(date, int, text, text) from public, anon;
grant execute on function public.zad_cycle_early_ok(date, int, text, text) to authenticated, service_role;
revoke all on function public.zad_cycle_bounds_early(date, int, text, text, date) from public, anon;
grant execute on function public.zad_cycle_bounds_early(date, int, text, text, date) to authenticated, service_role;

create or replace function public.zad_user_budget_mirror()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  insert into public.zad_user_budget as b (user_id, budget, monthly_limit, emergency_fund_balance, cycle_anchor, cycle_start_day,
                                           limit_confirmed_at, balance_anchored_at, travel_budget)
  values (new.id, new.budget, new.monthly_limit, coalesce(new.emergency_fund_balance, 0), new.cycle_anchor, new.cycle_start_day,
          new.limit_confirmed_at, new.balance_anchored_at, new.travel_budget)
  on conflict (user_id) do update set
    budget = excluded.budget, monthly_limit = excluded.monthly_limit, emergency_fund_balance = excluded.emergency_fund_balance,
    -- يوم دورة جديد بيلغي القبض البدري اللي كان محسوب على اليوم القديم.
    early_cycle_start = case when b.cycle_start_day is distinct from excluded.cycle_start_day then null else b.early_cycle_start end,
    cycle_anchor = excluded.cycle_anchor, cycle_start_day = excluded.cycle_start_day, limit_confirmed_at = excluded.limit_confirmed_at,
    balance_anchored_at = excluded.balance_anchored_at, travel_budget = excluded.travel_budget, updated_at = now();
  return new;
end $$;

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
  select b.cycle_start,
         b.cycle_end,
         b.cycle_start::timestamp at time zone tz.name,
         b.cycle_end::timestamp   at time zone tz.name,
         tz.name,
         ub.cycle_start_day,
         ub.cycle_anchor,
         ub.cycle_start_day is null
    from public.zad_users u
    join public.zad_user_budget ub on ub.user_id = u.id
   cross join lateral (select public.zad_market_timezone(u.country) as name) tz
   cross join lateral public.zad_cycle_bounds_early(
           (p_at at time zone tz.name)::date,
           ub.cycle_start_day, ub.cycle_anchor, u.country, ub.early_cycle_start) b
   where u.id = p_user;
$$;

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

create or replace function public.zad_intent_settings(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_row public.zad_users%rowtype;
  v_before jsonb;
  v_day int;
  v_amount numeric;
  v_bed time;
  v_wake time;
  v_flag text;
  v_on boolean;
  v_kind text;
  v_bound int;
  v_rows int;
  v_early date;
  v_today date;
  c_hhmm constant text := '^([01][0-9]|2[0-3]):[0-5][0-9]$';
begin
  if p_kind not in ('settings.cycle_start_set', 'settings.market_set', 'settings.emergency_fund_set', 'settings.sleep_set',
                    'settings.sleep_cleared', 'settings.app_flag_set',
                    'settings.notification_switch_set', 'settings.telegram_unlinked') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  select * into v_row from public.zad_users where id = p_uid for update;
  if v_row.id is null then
    return jsonb_build_object('ok', false, 'reason', 'user_not_found');
  end if;

  if p_kind = 'settings.cycle_start_set' and v_payload ? 'early_start' then
    -- قبض بدري المرة دي: الدورة الجديدة بتبدأ من التاريخ ده، ويوم القبض نفسه مابيتغيرش.
    begin
      v_early := (v_payload ->> 'early_start')::date;
    exception when others then
      v_early := null;
    end;
    v_today := (now() at time zone public.zad_account_timezone(p_uid))::date;
    if v_early is null or v_early > v_today or v_early < v_today - 10 then
      return jsonb_build_object('ok', false, 'reason', 'early_start_invalid');
    elsif not public.zad_cycle_early_ok(v_early, v_row.cycle_start_day, coalesce(v_row.cycle_anchor, 'day_of_month'), v_row.country) then
      return jsonb_build_object('ok', false, 'reason', 'not_before_payday');
    end if;
    select jsonb_build_object('early_cycle_start', b.early_cycle_start) into v_before
      from public.zad_user_budget b where b.user_id = p_uid for update;
    insert into public.zad_user_budget (user_id, early_cycle_start, cycle_start_day, cycle_anchor)
    values (p_uid, v_early, v_row.cycle_start_day, v_row.cycle_anchor)
    on conflict (user_id) do update set early_cycle_start = excluded.early_cycle_start, updated_at = now();
    v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
      'after', jsonb_build_object('early_cycle_start', v_early, 'cycle_start_day', v_row.cycle_start_day));

  elsif p_kind = 'settings.cycle_start_set' then
    begin
      v_day := (v_payload ->> 'day')::numeric::int;
      if (v_payload ->> 'day')::numeric <> v_day then v_day := null; end if;
    exception when others then
      v_day := null;
    end;
    if jsonb_typeof(v_payload -> 'day') = 'null' then
      v_day := null; -- day صريح = null: يرجّع لشهر التقويم
    elsif v_day is null or v_day not between 1 and 31 then
      return jsonb_build_object('ok', false, 'reason', 'cycle_day_invalid');
    end if;
    v_before := jsonb_build_object('cycle_start_day', v_row.cycle_start_day);
    update public.zad_users set cycle_start_day = v_day where id = p_uid;
    update public.zad_user_budget set early_cycle_start = null where user_id = p_uid and early_cycle_start is not null;
    v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
      'after', jsonb_build_object('cycle_start_day', v_day));

  elsif p_kind = 'settings.market_set' then
    if coalesce(v_payload ->> 'currency', '') !~ '^[A-Z]{3}$' then
      return jsonb_build_object('ok', false, 'reason', 'currency_invalid');
    elsif coalesce(v_payload ->> 'country', '') !~ '^[A-Z]{2}$' then
      return jsonb_build_object('ok', false, 'reason', 'country_invalid');
    end if;
    v_before := jsonb_build_object('currency', v_row.currency, 'country', v_row.country);
    update public.zad_users set currency = v_payload ->> 'currency', country = v_payload ->> 'country' where id = p_uid;
    v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
      'after', jsonb_build_object('currency', v_payload ->> 'currency', 'country', v_payload ->> 'country'));

  elsif p_kind = 'settings.emergency_fund_set' then
    begin
      v_amount := public.zad_round_money(p_uid, (v_payload ->> 'balance')::numeric);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount < 0 then
      return jsonb_build_object('ok', false, 'reason', 'balance_invalid');
    elsif v_amount > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    v_before := jsonb_build_object('emergency_fund_balance', v_row.emergency_fund_balance);
    update public.zad_users set emergency_fund_balance = v_amount where id = p_uid;
    v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
      'after', jsonb_build_object('emergency_fund_balance', v_amount));

  elsif p_kind = 'settings.sleep_set' then
    if coalesce(v_payload ->> 'bed', '') !~ c_hhmm or coalesce(v_payload ->> 'wake', '') !~ c_hhmm then
      return jsonb_build_object('ok', false, 'reason', 'sleep_time_invalid');
    end if;
    v_bed := (v_payload ->> 'bed')::time;
    v_wake := (v_payload ->> 'wake')::time;
    if not (v_bed >= time '20:00' or v_bed <= time '03:00') then
      return jsonb_build_object('ok', false, 'reason', 'sleep_bed_out_of_range');
    elsif v_wake not between time '04:00' and time '12:00' then
      return jsonb_build_object('ok', false, 'reason', 'sleep_wake_out_of_range');
    end if;
    v_before := jsonb_build_object('sleep_bed', v_row.sleep_bed, 'sleep_wake', v_row.sleep_wake,
      'sleep_nights', v_row.sleep_nights, 'sleep_source', v_row.sleep_source);
    update public.zad_users
       set sleep_bed = v_bed, sleep_wake = v_wake, sleep_nights = null, sleep_source = 'manual', sleep_updated_at = now()
     where id = p_uid;
    v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
      'after', jsonb_build_object('sleep_bed', v_bed, 'sleep_wake', v_wake, 'sleep_source', 'manual'));

  elsif p_kind = 'settings.sleep_cleared' then
    v_before := jsonb_build_object('sleep_bed', v_row.sleep_bed, 'sleep_wake', v_row.sleep_wake,
      'sleep_nights', v_row.sleep_nights, 'sleep_source', v_row.sleep_source);
    update public.zad_users
       set sleep_bed = null, sleep_wake = null, sleep_nights = null, sleep_source = null, sleep_updated_at = now()
     where id = p_uid;
    v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
      'after', jsonb_build_object('sleep_bed', null, 'sleep_wake', null, 'sleep_source', null));

  elsif p_kind = 'settings.notification_switch_set' then
    v_kind := v_payload ->> 'kind';
    if v_kind is null or v_kind not in ('appointment', 'trip', 'document_due') then
      return jsonb_build_object('ok', false, 'reason', 'notification_kind_invalid');
    elsif jsonb_typeof(v_payload -> 'enabled') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    v_on := (v_payload ->> 'enabled')::boolean;
    select jsonb_build_object('enabled', s.enabled, 'enabled_at', s.enabled_at) into v_before
      from public.zad_notification_switches s where s.user_id = p_uid and s.kind = v_kind for update;
    insert into public.zad_notification_switches (user_id, kind, enabled, enabled_at)
    values (p_uid, v_kind, v_on, case when v_on then now() end)
    on conflict (user_id, kind) do update set enabled = excluded.enabled, enabled_at = excluded.enabled_at;
    v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
      'after', jsonb_build_object('kind', v_kind, 'enabled', v_on));

  elsif p_kind = 'settings.telegram_unlinked' then
    select count(*), count(*) filter (where bound_at is not null) into v_rows, v_bound
      from public.telegram_bindings where user_id = p_uid;
    delete from public.telegram_bindings where user_id = p_uid;
    v_payload := v_payload || jsonb_build_object('row_id', p_uid,
      'before', jsonb_build_object('rows', v_rows, 'bound', v_bound), 'after', null);

  else
    v_flag := v_payload ->> 'setting';
    if v_flag not in ('pet_calls', 'food_pattern') then
      return jsonb_build_object('ok', false, 'reason', 'setting_unknown');
    elsif jsonb_typeof(v_payload -> 'on') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    v_on := (v_payload ->> 'on')::boolean;
    if v_flag = 'pet_calls' then
      v_before := jsonb_build_object('pet_calls_enabled', v_row.pet_calls_enabled);
      update public.zad_users set pet_calls_enabled = v_on where id = p_uid;
      v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
        'after', jsonb_build_object('pet_calls_enabled', v_on));
    else
      v_before := jsonb_build_object('food_pattern_enabled', v_row.food_pattern_enabled);
      update public.zad_users set food_pattern_enabled = v_on where id = p_uid;
      v_payload := v_payload || jsonb_build_object('row_id', p_uid, 'before', v_before,
        'after', jsonb_build_object('food_pattern_enabled', v_on));
    end if;
  end if;
  return jsonb_build_object('ok', true, 'row_id', p_uid, 'payload', v_payload);
end;
$fn$;

create or replace function public.zad_salary_cycle_service(p_user uuid, p_moment uuid, p_yes boolean)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_day int;
  v_answer text;
  v_user public.zad_users%rowtype;
  v_paid date;
  v_early boolean := false;
begin
  select (m.facts ->> 'day')::int, m.facts ->> 'answer' into v_day, v_answer
    from public.zad_voice_moments m
   where m.id = p_moment and m.user_id = p_user and m.moment = 'salary_cycle';
  if v_day is null then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if v_answer is not null then
    return jsonb_build_object('ok', true, 'already', true, 'answer', v_answer, 'day', v_day);
  end if;
  update public.zad_voice_moments
     set facts = facts || jsonb_build_object('answer', case when p_yes then 'yes' else 'no' end)
   where id = p_moment;
  if p_yes then
    select * into v_user from public.zad_users where id = p_user;
    -- المرتب نزل كام يوم بدري: الشهر ده بس بيبدأ بدري، ويوم القبض المسجّل بيفضل للشهر الجاي.
    select (t.created_at at time zone public.zad_account_timezone(p_user))::date into v_paid
      from public.zad_voice_moments m join public.zad_transactions t on t.id = (m.facts ->> 'txn_id')::uuid
     where m.id = p_moment;
    v_early := coalesce(public.zad_cycle_early_ok(v_paid, v_user.cycle_start_day,
                 coalesce(v_user.cycle_anchor, 'day_of_month'), v_user.country), false);
    if v_early then
      update public.zad_user_budget set early_cycle_start = v_paid, updated_at = now() where user_id = p_user;
    else
      update public.zad_users set cycle_start_day = v_day, cycle_anchor = 'day_of_month' where id = p_user;
    end if;
  end if;
  return jsonb_build_object('ok', true, 'answer', case when p_yes then 'yes' else 'no' end, 'day', v_day, 'early', v_early);
end;
$function$;

create or replace function public.zad_pharmacy_shortage_candidates(p_limit integer default 500)
returns table (
  user_id uuid,
  tz text,
  sleep_bed text,
  sleep_wake text,
  sent_today integer,
  lat numeric,
  lon numeric,
  items jsonb
)
language plpgsql stable security definer set search_path = public as $$
begin
  return query
  select u.id,
         case when u.country is null then 'UTC' else public.zad_market_timezone(u.country) end,
         u.sleep_bed::text,
         u.sleep_wake::text,
         (select count(*)::int from public.app_notifications n
           where n.user_id = u.id and n.dedupe_key like 'pharmacy\_short:%' and n.created_at > now() - interval '20 hours'),
         case when u.last_lat is not null and u.last_lon is not null and u.last_location_at > now() - interval '14 days'
              then round(u.last_lat::numeric, 3) end,
         case when u.last_lat is not null and u.last_lon is not null and u.last_location_at > now() - interval '14 days'
              then round(u.last_lon::numeric, 3) end,
         m.items
    from public.zad_users u
    cross join lateral (
      select jsonb_agg(jsonb_build_object(
               'id', i.id, 'name', left(btrim(i.name), 80), 'remaining_quantity', i.remaining_quantity,
               'daily_dose_count', i.daily_dose_count, 'units_per_dose', i.units_per_dose) order by i.name) as items
        from public.zad_pharmacy_items i
       where i.user_id = u.id
         and i.remaining_quantity is not null
         and i.daily_dose_count > 0
         and i.remaining_quantity <= i.daily_dose_count * coalesce(nullif(i.units_per_dose, 0), 1) * 5
         and not exists (select 1 from public.app_notifications n
                          where n.user_id = u.id and n.dedupe_key like 'pharmacy\_short:' || i.id::text || ':%'
                            -- الرصيد صفر: اتقال مرة إنه خلص، مايتعادش كل ٣ أيام طول ما الرقم واقف.
                            and n.created_at > now() - case when i.remaining_quantity <= 0 then interval '21 days' else interval '3 days' end)
    ) m
   where m.items is not null
   order by u.id
   limit least(greatest(coalesce(p_limit, 500), 1), 2000);
end;
$$;

create or replace function public.zad_bank_off_tells()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.user_id is null or new.name not in ('bank.off', 'bank.stalled') then
    return new;
  end if;
  -- نفس التنبيه كان بيتبعت كل يوم (١٣، ١٤، ١٥، ١٨ ديسمبر): مرة كل ٤ أيام، والبانر الأصفر فاضل في التطبيق.
  if exists (select 1 from public.agent_tasks t where t.user_id = new.user_id and t.kind = 'listener_gap_alert'
              and t.created_at > now() - interval '4 days') then
    return new;
  end if;
  begin
    insert into public.agent_tasks (user_id, kind, task_description, scheduled_for)
    values (
      new.user_id,
      'listener_gap_alert',
      case new.name
        when 'bank.off' then
          $t$[مهم: قراءة رسايل البنك وقفت] صلاحية «الوصول للإشعارات» بتاعة زاد اتشالت من الموبايل، فمصاريفك ورصيدك مش بيتحدّثوا لوحدهم.

الحل في دقيقة: افتح زاد ← البانر الأصفر فوق في الرئيسية ← فعّل زاد في الصفحة اللي هتفتح.
على شاومي: كمان الإعدادات ← التطبيقات ← زاد ← التشغيل التلقائي ✅ وتوفير البطارية «بلا قيود».$t$
        else
          $t$[مهم: قراءة رسايل البنك وقفت] زاد ماسمعش ولا إشعار من موبايلك من أكتر من ١٢ ساعة — الغالب إن الموبايل قفل زاد في الخلفية عشان البطارية، فأي دفعة دلوقتي مش هتتسجل.

الحل: افتح زاد ← البانر الأصفر فوق في الرئيسية ← اطفي زاد وشغّله تاني في الصفحة اللي هتفتح.
على شاومي: الإعدادات ← التطبيقات ← زاد ← التشغيل التلقائي ✅ وتوفير البطارية «بلا قيود»، وثبّت زاد في التطبيقات الأخيرة 🔒.$t$
      end,
      now()
    );
  exception when unique_violation then
    null; -- اتبعتت النهارده خلاص
  when others then
    raise warning 'zad_bank_off_tells: %', sqlerrm;
  end;
  return new;
end;
$$;

alter table public.telegram_pending_writes alter column expires_at set default now() + interval '24 hours';
alter table public.telegram_pending_pharmacy alter column expires_at set default now() + interval '24 hours';

-- «Spent this cycle» is one figure. zad_budget_state() replaced the sum since pay day with the sum since the balance
-- was set, and every screen still called it the cycle. The old fields keep their meaning (app 1.4.0 reads them, and
-- `available` is built on them); the cycle's own sums come back as cycle_spent, cycle_income, cycle_by_category.
-- Rollback: supabase/sql/rollback/20261234130000_one_spent_figure.sql
-- Body of 20261231992000, only the three last keys are new.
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
    'by_category', coalesce(v_by_category, '{}'::jsonb),
    -- What the lines above overwrote: the same sums from pay day, not from the day the balance was set.
    'cycle_spent', v_state -> 'spent',
    'cycle_income', v_state -> 'income',
    'cycle_by_category', v_state -> 'by_category'
  );
end;
$function$;

-- Body of 20260912230000, only v_spend and v_limit changed.
CREATE OR REPLACE FUNCTION public._agent_spending_ahead_for_user(p_user uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_state jsonb;
  v_spend numeric;
  v_limit numeric;
  v_elapsed int;
  v_days int;
  v_pace numeric;      -- pace مقبول اليوم: limit * (elapsed/days)
  v_threshold numeric;
begin
  if coalesce(nullif(trim(p_user::text), ''), '') is null then
    return;
  end if;

  -- نفس مصدر Arithmetic الرسمي اللي بيقراه app/zad-brain/Telegram — ما فيش حساب
  -- مكرّر هنا، زي ما realtime_push مبيحسبش حاجة. اللي بيحسب هو zad_budget_state.
  select public.zad_budget_state(p_user) into v_state;
  if v_state is null then
    return;
  end if;

  v_spend   := coalesce((v_state ->> 'cycle_spent')::numeric, 0);
  -- The balance can be older or newer than the cycle, so this cycle's money is what is left plus what it spent.
  v_limit   := case
    when v_state ->> 'balance_anchored_at' is null then coalesce((v_state ->> 'monthly_limit')::numeric, 0)
    else coalesce((v_state ->> 'remaining')::numeric, 0) + v_spend
  end;
  v_elapsed := coalesce((v_state ->> 'days_elapsed')::int, 0);
  v_days    := coalesce((v_state ->> 'days_left')::int, 0) + v_elapsed;

  if v_days <= 0 or v_elapsed < 7 then
    return; -- لسه بداية الدورة، الوتيرة مش واضحة كفاية للحكم عليها
  end if;
  if coalesce((v_state ->> 'limit_confirmed')::boolean, false) is not true then
    return;
  end if;
  if v_limit <= 0 then
    return;
  end if;

  -- pace أعلى من المتوقع النهاردة = هنعدي السقف لو الوضع استمر. هامش ٨٪ فوق الوتيرة
  -- الزمنية، مش نسبة من السقف نفسه — عشان مايتساويش مع عتبات الـtriggers (75/90/100).
  v_pace      := v_limit * (v_elapsed::numeric / v_days);
  v_threshold := v_pace * 1.08;

  if v_spend <= v_threshold then
    return; -- لسه شغالين عادي في الوتيرة
  end if;

  insert into public.agent_tasks (user_id, kind, task_description, scheduled_for)
  values (
    p_user,
    'spending_ahead',
    format($t$[تنبيه استباقي] وضع الصرف أسرع من الميزانية الشهرية — صرفت %s من %s بعد %s يوم
الوتيرة دي لو استمرت هتتجاوز السقف قبل نهاية الدورة. اقترح تقليل شوية الأيام الجاية$t$,
      round(v_spend, 2), round(v_limit, 2), v_elapsed),
    now()
  )
  on conflict (user_id, kind, ((created_at at time zone 'UTC')::date))
    where kind in ('spending_ahead','med_followup','bill_reminder')
  do nothing;
exception
  when unique_violation then
    -- سبق ووجدنا نفس التنبيه لنفس اليوم بالفعل، مش لازم نكرره
    return;
  when others then
    raise;
end;
$function$;

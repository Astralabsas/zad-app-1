-- An obligation paid early was subtracted twice from «المتاح»: once in spent, once in committed until its due day passed.
-- zad_intent_money_core (body of 20261231992000): money.logged and money.updated accept linked_obligation_id (own rows only).
-- zad_budget_state_legacy (body of 20261233090000): the two obligation queries skip one paid this cycle.
-- Rollback: re-apply those two bodies. No data change.

create or replace function public.zad_intent_money_core(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_row public.zad_transactions%rowtype;
  v_reason text;
  v_key text;
  v_kind text;
  v_at timestamptz;
  v_row_id uuid;
  v_before jsonb := '{}'::jsonb;
  v_buy jsonb;
  v_amount numeric;
  v_category text;
  v_cap public.zad_category_budgets%rowtype;
  v_new_id uuid;
begin
  if p_kind not in ('money.logged', 'money.updated', 'money.deleted', 'money.purchase', 'money.limit_set',
                    'money.category_budget_set') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind in ('money.updated', 'money.deleted') then
    begin
      select * into v_row from public.zad_transactions
       where id = (v_payload ->> 'item_id')::uuid and user_id = p_uid for update;
    exception when others then
      v_row := null;
    end;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'money.logged' then
    v_reason := public.zad_intent_money_fields(v_payload, true);
    if v_reason is null and nullif(v_payload ->> 'created_at', '') is not null then
      v_at := (v_payload ->> 'created_at')::timestamptz;
      if v_at > now() + interval '5 minutes' or v_at < now() - interval '1 year' then
        v_reason := 'date_invalid';
      end if;
    end if;
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    v_kind := v_payload ->> 'txn_kind';
    -- P1.6b: العميل (الـOutbox) بيختار id الصف. لو الصف ده بتاعي موجود فالنية اتطبقت قبل كده بمفتاح تاني: رجّعه من غير
    -- كتابة. لو بتاع حد تاني أو id مش UUID: item_not_found (من غير ما نقول إنه موجود).
    if nullif(v_payload ->> 'item_id', '') is not null then
      begin
        v_new_id := (v_payload ->> 'item_id')::uuid;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'item_not_found');
      end;
      select * into v_row from public.zad_transactions where id = v_new_id;
      if v_row.id is not null then
        if v_row.user_id <> p_uid then
          return jsonb_build_object('ok', false, 'reason', 'item_not_found');
        end if;
        return jsonb_build_object('ok', true, 'row_id', v_row.id,
          'payload', v_payload || jsonb_build_object('row_id', v_row.id, 'after', to_jsonb(v_row), 'replayed', true));
      end if;
    end if;
    insert into public.zad_transactions (id, user_id, amount, title, category, is_expense, txn_kind, wallet, transfer_to,
                                         source_type, merchant_name, for_person, counts_toward_budget, currency, created_at, linked_obligation_id)
    values (coalesce(v_new_id, gen_random_uuid()), p_uid, public.zad_round_money(p_uid, (v_payload ->> 'amount')::numeric), btrim(v_payload ->> 'title'),
            nullif(btrim(coalesce(v_payload ->> 'category', '')), ''),
            -- العمودين مع بعض دايماً (التطبيق بيقرا is_expense والسيرفر txn_kind). التحويل مصروف من ناحية المحفظة.
            v_kind <> 'income', v_kind, coalesce(nullif(v_payload ->> 'wallet', ''), 'card'),
            case when v_kind = 'transfer' then v_payload ->> 'transfer_to' end,
            nullif(v_payload ->> 'source_type', ''), nullif(btrim(coalesce(v_payload ->> 'merchant_name', '')), ''),
            case when v_kind = 'expense' then nullif(btrim(coalesce(v_payload ->> 'for_person', '')), '') end,
            coalesce((v_payload ->> 'counts_toward_budget')::boolean, true),
            case when coalesce(v_payload ->> 'currency', '') ~ '^[A-Z]{3}$' then v_payload ->> 'currency' end,
            coalesce(v_at, now()),
            (select o.id from public.zad_obligations o where o.user_id = p_uid and o.id::text = v_payload ->> 'linked_obligation_id'))
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'after',
      (select to_jsonb(t) from public.zad_transactions t where t.id = v_row_id));
  elsif p_kind = 'money.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('amount', 'title', 'category', 'txn_kind', 'for_person', 'merchant_name', 'counts_toward_budget', 'linked_obligation_id') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
      v_before := v_before || jsonb_build_object(v_key, to_jsonb(v_row) -> v_key);
    end loop;
    v_reason := public.zad_intent_money_fields(v_patch, false);
    -- تحويل محتاج «رايح فين»، والتعديل مايقدرش يقوله: من وإلى تحويل بيتسجل معاملة جديدة.
    if v_reason is null and (v_patch ->> 'txn_kind' = 'transfer' or (v_row.txn_kind = 'transfer' and v_patch ? 'txn_kind')) then
      v_reason := 'transfer_change_unsupported';
    end if;
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    update public.zad_transactions
       set amount = case when v_patch ? 'amount' then public.zad_round_money(p_uid, (v_patch ->> 'amount')::numeric) else amount end,
           title = case when v_patch ? 'title' then btrim(v_patch ->> 'title') else title end,
           category = case when v_patch ? 'category' then nullif(btrim(coalesce(v_patch ->> 'category', '')), '') else category end,
           txn_kind = coalesce(v_patch ->> 'txn_kind', txn_kind),
           is_expense = case when v_patch ? 'txn_kind' then (v_patch ->> 'txn_kind') <> 'income' else is_expense end,
           for_person = case when v_patch ? 'for_person' then nullif(btrim(coalesce(v_patch ->> 'for_person', '')), '') else for_person end,
           merchant_name = case when v_patch ? 'merchant_name' then nullif(btrim(coalesce(v_patch ->> 'merchant_name', '')), '') else merchant_name end,
           counts_toward_budget = case when v_patch ? 'counts_toward_budget' then (v_patch ->> 'counts_toward_budget')::boolean else counts_toward_budget end,
           linked_obligation_id = coalesce((select o.id from public.zad_obligations o
             where o.user_id = p_uid and o.id::text = v_patch ->> 'linked_obligation_id'), linked_obligation_id)
     where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before, 'after',
      (select to_jsonb(t) from public.zad_transactions t where t.id = v_row_id));
  elsif p_kind = 'money.deleted' then
    delete from public.zad_transactions where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  elsif p_kind = 'money.limit_set' then
    -- رصيد الدورة (الاسم تاريخي: monthly_limit). limit_confirmed_at بيتكتب لأنه فعل العميل بتأكيده.
    begin
      v_amount := public.zad_round_money(p_uid, (v_payload ->> 'amount')::numeric);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    select jsonb_build_object('monthly_limit', u.monthly_limit, 'limit_confirmed_at', u.limit_confirmed_at, 'balance_anchored_at', u.balance_anchored_at)
      into v_before from public.zad_users u where u.id = p_uid for update;
    update public.zad_users set monthly_limit = v_amount, limit_confirmed_at = now(), balance_anchored_at = now() where id = p_uid;
    v_row_id := p_uid;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before,
      'after', jsonb_build_object('monthly_limit', v_amount));
  elsif p_kind = 'money.category_budget_set' then
    -- سقف فئة واحدة؛ صفر بيشيله.
    v_category := btrim(coalesce(v_payload ->> 'category', ''));
    begin
      v_amount := public.zad_round_money(p_uid, (v_payload ->> 'amount')::numeric);
    exception when others then
      v_amount := null;
    end;
    if length(v_category) not between 2 and 40 then
      return jsonb_build_object('ok', false, 'reason', 'category_invalid');
    elsif v_amount is null or v_amount < 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    select * into v_cap from public.zad_category_budgets where user_id = p_uid and category = v_category for update;
    if v_amount = 0 then
      if v_cap.id is null then
        return jsonb_build_object('ok', false, 'reason', 'no_category_budget');
      end if;
      delete from public.zad_category_budgets where id = v_cap.id;
      v_row_id := v_cap.id;
      v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_cap), 'after', null);
    else
      insert into public.zad_category_budgets (user_id, category, amount, updated_at)
      values (p_uid, v_category, v_amount, now())
      on conflict (user_id, category) do update set amount = excluded.amount, updated_at = excluded.updated_at
      returning id into v_row_id;
      v_payload := v_payload || jsonb_build_object('row_id', v_row_id,
        'before', case when v_cap.id is null then null else to_jsonb(v_cap) end,
        'after', (select to_jsonb(c) from public.zad_category_budgets c where c.id = v_row_id));
    end if;
  else
    if jsonb_typeof(v_payload -> 'purchase') <> 'object' then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    v_reason := public.zad_intent_money_fields(
      (v_payload -> 'purchase') || jsonb_build_object('txn_kind', 'expense'), true);
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    v_buy := public.zad_record_purchase_service(p_uid, v_payload -> 'purchase');
    if (v_buy ->> 'ok')::boolean is not true or nullif(v_buy ->> 'transaction_id', '') is null then
      return jsonb_build_object('ok', false,
        'reason', 'purchase_' || coalesce(v_buy ->> 'status', v_buy ->> 'reason', 'refused'), 'detail', v_buy);
    end if;
    v_row_id := (v_buy ->> 'transaction_id')::uuid;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'after', v_buy);
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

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
  from public.zad_obligations o
  where user_id = p_user and active and confirmed
    and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) is not null
    and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) <= v_end
    -- shortcut: a payment made before v_start for a due date inside the cycle is not matched.
    and not exists (select 1 from public.zad_transactions t where t.user_id = p_user and t.linked_obligation_id = o.id
      and t.txn_kind = 'expense' and (t.created_at at time zone v_tz)::date >= v_start);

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
    from public.zad_obligations o
    where user_id = p_user and active and confirmed
      and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) is not null
      and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) <= v_end
      and not exists (select 1 from public.zad_transactions t where t.user_id = p_user and t.linked_obligation_id = o.id
        and t.txn_kind = 'expense' and (t.created_at at time zone v_tz)::date >= v_start)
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

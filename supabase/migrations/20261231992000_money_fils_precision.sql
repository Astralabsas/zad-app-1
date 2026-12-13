-- 1.7 Fils precision: 350.125 KWD stays 350.125. Currencies with 3 minor digits (KWD BHD OMR JOD TND IQD LYD) keep 3
-- decimals; the rest keep 2. Rollback: re-apply the previous bodies (revert this file) — the widened columns are harmless.
-- Edge/Flutter use the same map (_shared/money.ts, core/money/money.dart).

create or replace function public.zad_money_decimals(p_currency text)
returns int language sql immutable as $$
  select case when upper(btrim(coalesce(p_currency, ''))) in ('KWD','BHD','OMR','JOD','TND','IQD','LYD') then 3 else 2 end
$$;

-- Rounds [p_x] by the user's currency (zad_users.currency); unknown user/currency = 2 decimals, as before.
create or replace function public.zad_round_money(p_uid uuid, p_x numeric)
returns numeric language sql stable set search_path = public as $$
  select round(p_x, public.zad_money_decimals((select u.currency from public.zad_users u where u.id = p_uid)))
$$;
revoke all on function public.zad_round_money(uuid, numeric) from public, anon;
grant execute on function public.zad_round_money(uuid, numeric) to authenticated, service_role;

alter table public.zad_category_budgets alter column amount type numeric(14, 3);
alter table public.zad_transaction_proposals alter column amount type numeric(14, 3);
alter table public.zad_place_visits alter column spent_total type numeric(14, 3);

-- zad_intent_money_core: body of 20261129020000_settings_buttons_door.sql, only round(x, 2) changed.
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
                                         source_type, merchant_name, for_person, counts_toward_budget, currency, created_at)
    values (coalesce(v_new_id, gen_random_uuid()), p_uid, public.zad_round_money(p_uid, (v_payload ->> 'amount')::numeric), btrim(v_payload ->> 'title'),
            nullif(btrim(coalesce(v_payload ->> 'category', '')), ''),
            -- العمودين مع بعض دايماً (التطبيق بيقرا is_expense والسيرفر txn_kind). التحويل مصروف من ناحية المحفظة.
            v_kind <> 'income', v_kind, coalesce(nullif(v_payload ->> 'wallet', ''), 'card'),
            case when v_kind = 'transfer' then v_payload ->> 'transfer_to' end,
            nullif(v_payload ->> 'source_type', ''), nullif(btrim(coalesce(v_payload ->> 'merchant_name', '')), ''),
            case when v_kind = 'expense' then nullif(btrim(coalesce(v_payload ->> 'for_person', '')), '') end,
            coalesce((v_payload ->> 'counts_toward_budget')::boolean, true),
            case when coalesce(v_payload ->> 'currency', '') ~ '^[A-Z]{3}$' then v_payload ->> 'currency' end,
            coalesce(v_at, now()))
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'after',
      (select to_jsonb(t) from public.zad_transactions t where t.id = v_row_id));
  elsif p_kind = 'money.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('amount', 'title', 'category', 'txn_kind', 'for_person', 'merchant_name', 'counts_toward_budget') then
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
           counts_toward_budget = case when v_patch ? 'counts_toward_budget' then (v_patch ->> 'counts_toward_budget')::boolean else counts_toward_budget end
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

-- zad_intent_money: body of 20261130100000_receipt_bank_twin_rpc.sql, only round(x, 2) changed.
create or replace function public.zad_intent_money(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_res jsonb;
  v_twin public.zad_transactions%rowtype;
  v_twin_id uuid;
  v_amount numeric;
  v_wallet text;
  v_fields jsonb;
  v_reason text;
  v_before numeric;
  v_link public.zad_transactions%rowtype;
  v_link_id uuid;
  v_after jsonb;
begin
  -- E22: ربط بسجل البنك من غير صف تاني، أو إعادة تصنيفه سحب كاش.
  if p_kind = 'money.reclassified_cash_withdrawal'
     or (p_kind = 'money.logged' and nullif(p_payload ->> 'links_to', '') is not null) then
    begin
      v_link_id := (case when p_kind = 'money.logged' then p_payload ->> 'links_to' else p_payload ->> 'item_id' end)::uuid;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end;
    select * into v_link from public.zad_transactions
     where id = v_link_id and user_id = p_uid and source_type = 'notification_listener' for update;
    if v_link.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
    if p_kind = 'money.reclassified_cash_withdrawal' and v_link.txn_kind = 'transfer' and v_link.transfer_to = 'cash' then
      return jsonb_build_object('ok', true, 'row_id', v_link.id,
        'payload', p_payload || jsonb_build_object('row_id', v_link.id, 'after', to_jsonb(v_link), 'replayed', true));
    end if;
    if v_link.txn_kind not in ('expense', 'transfer') then
      return jsonb_build_object('ok', false, 'reason', 'not_a_payment');
    end if;
    if exists (select 1 from public.zad_purchases p where p.transaction_id = v_link.id) then
      return jsonb_build_object('ok', false, 'reason', 'already_linked');
    end if;
    if p_kind = 'money.reclassified_cash_withdrawal' then
      update public.zad_transactions
         set txn_kind = 'transfer', transfer_to = 'cash', is_expense = true, category = 'تحويلات',
             wallet = case when wallet in ('card', 'bank') then wallet else 'card' end
       where id = v_link.id;
    else
      update public.zad_transactions
         set title = coalesce(nullif(btrim(coalesce(p_payload ->> 'title', '')), ''), title),
             category = coalesce(nullif(btrim(coalesce(p_payload ->> 'category', '')), ''), category),
             merchant_name = coalesce(nullif(btrim(coalesce(p_payload ->> 'merchant_name', '')), ''), merchant_name),
             txn_kind = 'expense', transfer_to = null, is_expense = true
       where id = v_link.id;
    end if;
    select to_jsonb(t) into v_after from public.zad_transactions t where t.id = v_link.id;
    return jsonb_build_object('ok', true, 'row_id', v_link.id,
      'payload', p_payload || jsonb_build_object('row_id', v_link.id, 'before', to_jsonb(v_link), 'after', v_after));
  end if;

  if p_kind not in ('money.cash_withdrawn', 'money.cash_spent') then
    if p_kind = 'money.purchase' and jsonb_typeof(p_payload -> 'purchase') = 'object'
       and p_payload -> 'purchase' ->> 'wallet' = 'cash'
       and coalesce(p_payload -> 'purchase' ->> 'confirm_cash', '') <> 'true' then
      begin
        v_amount := public.zad_round_money(p_uid, (p_payload -> 'purchase' ->> 'amount')::numeric);
      exception when others then
        v_amount := null;
      end;
      if v_amount is not null and v_amount > 0 then
        v_twin_id := private.zad_bank_twin(p_uid, v_amount, p_occurred);
        if v_twin_id is not null then
          select * into v_twin from public.zad_transactions where id = v_twin_id;
          return jsonb_build_object('ok', false, 'reason', 'cash_spend_matches_bank_notice',
            'detail', jsonb_build_object('twin_id', v_twin.id, 'title', v_twin.title, 'amount', v_twin.amount, 'created_at', v_twin.created_at));
        end if;
      end if;
    end if;
    return public.zad_intent_money_core(p_uid, p_kind, p_payload, p_occurred);
  end if;

  v_before := public.zad_cash_balance(p_uid);

  if p_kind = 'money.cash_withdrawn' then
    v_wallet := coalesce(nullif(p_payload ->> 'from_wallet', ''), 'card');
    if v_wallet not in ('card', 'bank') then
      return jsonb_build_object('ok', false, 'reason', 'wallet_unknown');
    end if;
    v_fields := jsonb_build_object('amount', p_payload -> 'amount',
      'title', coalesce(nullif(btrim(coalesce(p_payload ->> 'title', '')), ''), 'سحب كاش'),
      'category', coalesce(nullif(p_payload ->> 'category', ''), 'تحويلات'),
      'txn_kind', 'transfer', 'transfer_to', 'cash', 'wallet', v_wallet,
      'source_type', p_payload -> 'source_type', 'merchant_name', p_payload -> 'merchant_name');
    v_reason := public.zad_intent_money_fields(v_fields, true);
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    v_amount := public.zad_round_money(p_uid, (v_fields ->> 'amount')::numeric);
    if coalesce(p_payload ->> 'allow_duplicate', '') <> 'true' then
      select * into v_twin from public.zad_transactions
       where user_id = p_uid and txn_kind = 'transfer' and transfer_to = 'cash'
         and abs(amount - v_amount) < 0.005
         and created_at between p_occurred - interval '6 hours' and p_occurred + interval '6 hours'
       order by abs(extract(epoch from created_at - p_occurred)) limit 1;
      if found then
        return jsonb_build_object('ok', false, 'reason', 'cash_withdrawal_duplicate_suspected',
          'detail', jsonb_build_object('twin_id', v_twin.id, 'title', v_twin.title, 'amount', v_twin.amount, 'created_at', v_twin.created_at));
      end if;
    end if;
  else
    v_fields := jsonb_build_object('amount', p_payload -> 'amount', 'title', p_payload -> 'title',
      'category', p_payload -> 'category', 'merchant_name', p_payload -> 'merchant_name',
      'for_person', p_payload -> 'for_person', 'source_type', p_payload -> 'source_type',
      'txn_kind', 'expense', 'wallet', 'cash');
    v_reason := public.zad_intent_money_fields(v_fields, true);
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    v_amount := public.zad_round_money(p_uid, (v_fields ->> 'amount')::numeric);
    if coalesce(p_payload ->> 'confirm_cash', '') <> 'true' then
      v_twin_id := private.zad_bank_twin(p_uid, v_amount, p_occurred);
      if v_twin_id is not null then
        select * into v_twin from public.zad_transactions where id = v_twin_id;
        return jsonb_build_object('ok', false, 'reason', 'cash_spend_matches_bank_notice',
          'detail', jsonb_build_object('twin_id', v_twin.id, 'title', v_twin.title, 'amount', v_twin.amount, 'created_at', v_twin.created_at));
      end if;
    end if;
  end if;

  v_res := public.zad_intent_money_core(p_uid, 'money.logged',
    (select jsonb_object_agg(k, v) from jsonb_each(v_fields) e(k, v) where v <> 'null'::jsonb), p_occurred);
  if (v_res ->> 'ok')::boolean is not true then
    return v_res;
  end if;
  return jsonb_set(v_res, '{payload}', (v_res -> 'payload') || jsonb_build_object(
    'cash_before', v_before, 'cash_after', public.zad_cash_balance(p_uid)));
end;
$fn$;

-- zad_intent_debt: body of 20261122050000_commit_intent_debt.sql, only round(x, 2) changed.
create or replace function public.zad_intent_debt(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_row public.zad_debts%rowtype;
  v_key text;
  v_name text;
  v_balance numeric;
  v_min numeric;
  v_rate numeric;
  v_day int;
  v_row_id uuid;
begin
  if p_kind not in ('debt.added', 'debt.updated', 'debt.deleted') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind in ('debt.updated', 'debt.deleted') then
    begin
      select * into v_row from public.zad_debts
       where id = (v_payload ->> 'item_id')::uuid and user_id = p_uid for update;
    exception when others then
      v_row := null;
    end;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'debt.added' then
    v_name := btrim(coalesce(v_payload ->> 'name', ''));
    if length(v_name) not between 2 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'debt_name_invalid');
    end if;
    begin
      v_balance := public.zad_round_money(p_uid, (v_payload ->> 'remaining_balance')::numeric);
    exception when others then
      v_balance := null;
    end;
    if v_balance is null or v_balance <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_balance > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    begin
      v_min := public.zad_round_money(p_uid, coalesce(nullif(v_payload ->> 'minimum_payment', ''), '0')::numeric);
    exception when others then
      v_min := null;
    end;
    if v_min is null or v_min < 0 then
      return jsonb_build_object('ok', false, 'reason', 'minimum_invalid');
    elsif v_min > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    begin
      v_rate := coalesce(nullif(v_payload ->> 'interest_rate', '')::numeric, 0);
    exception when others then
      v_rate := null;
    end;
    if v_rate is null or v_rate < 0 or v_rate > 1000 then
      return jsonb_build_object('ok', false, 'reason', 'interest_invalid');
    end if;
    if nullif(v_payload ->> 'due_day', '') is not null then
      begin
        v_day := (v_payload ->> 'due_day')::int;
      exception when others then
        v_day := null;
      end;
      if v_day is null or v_day not between 1 and 31 then
        return jsonb_build_object('ok', false, 'reason', 'due_day_invalid');
      end if;
    end if;
    insert into public.zad_debts (user_id, name, principal_amount, remaining_balance, minimum_payment, interest_rate, due_day, is_active)
    values (p_uid, v_name, v_balance, v_balance, v_min, v_rate, v_day, true)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(d) from public.zad_debts d where d.id = v_row_id));
  elsif p_kind = 'debt.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('remaining_balance', 'minimum_payment', 'is_active') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
    end loop;
    if v_patch ? 'remaining_balance' then
      begin
        v_balance := public.zad_round_money(p_uid, (v_patch ->> 'remaining_balance')::numeric);
      exception when others then
        v_balance := null;
      end;
      if v_balance is null or v_balance < 0 then
        return jsonb_build_object('ok', false, 'reason', 'balance_negative');
      elsif v_balance > 100000000 then
        return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
      end if;
    end if;
    if v_patch ? 'minimum_payment' then
      begin
        v_min := public.zad_round_money(p_uid, (v_patch ->> 'minimum_payment')::numeric);
      exception when others then
        v_min := null;
      end;
      if v_min is null or v_min < 0 then
        return jsonb_build_object('ok', false, 'reason', 'minimum_invalid');
      elsif v_min > 100000000 then
        return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
      end if;
    end if;
    if v_patch ? 'is_active' and jsonb_typeof(v_patch -> 'is_active') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'is_active_invalid');
    end if;
    update public.zad_debts
       set remaining_balance = case when v_patch ? 'remaining_balance' then v_balance else remaining_balance end,
           minimum_payment = case when v_patch ? 'minimum_payment' then v_min else minimum_payment end,
           is_active = case when v_patch ? 'is_active' then (v_patch ->> 'is_active')::boolean else is_active end
     where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row),
      'after', (select to_jsonb(d) from public.zad_debts d where d.id = v_row_id));
  else
    delete from public.zad_debts where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

-- zad_intent_obligation: body of 20261129010000_debts_obligations_subscriptions_door.sql, only round(x, 2) changed.
create or replace function public.zad_intent_obligation(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_row public.zad_obligations%rowtype;
  v_key text;
  v_title text;
  v_amount numeric;
  v_kind text;
  v_recurrence text;
  v_day int;
  v_date text;
  v_provider text;
  v_total int;
  v_row_id uuid;
  v_new_id uuid;
begin
  if p_kind not in ('obligation.added', 'obligation.updated', 'obligation.deactivated', 'obligation.deleted') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind in ('obligation.updated', 'obligation.deactivated', 'obligation.deleted') then
    begin
      select * into v_row from public.zad_obligations
       where id = (v_payload ->> 'item_id')::uuid and user_id = p_uid for update;
    exception when others then
      v_row := null;
    end;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'obligation.added' then
    -- العميل (الـOutbox) بيختار id الصف. لو الصف ده بتاعي موجود فالنية اتطبقت قبل كده بمفتاح تاني: رجّعه من غير كتابة.
    -- لو بتاع حد تاني أو id مش UUID: item_not_found (من غير ما نقول إنه موجود).
    if nullif(v_payload ->> 'item_id', '') is not null then
      begin
        v_new_id := (v_payload ->> 'item_id')::uuid;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'item_not_found');
      end;
      select * into v_row from public.zad_obligations where id = v_new_id;
      if v_row.id is not null then
        if v_row.user_id <> p_uid then
          return jsonb_build_object('ok', false, 'reason', 'item_not_found');
        end if;
        return jsonb_build_object('ok', true, 'row_id', v_row.id,
          'payload', v_payload || jsonb_build_object('row_id', v_row.id, 'after', to_jsonb(v_row), 'replayed', true));
      end if;
    end if;
    v_title := btrim(coalesce(v_payload ->> 'title', ''));
    if length(v_title) not between 2 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'obligation_title_invalid');
    end if;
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
    v_kind := v_payload ->> 'kind';
    if v_kind is null or v_kind not in ('rent', 'installment', 'debt', 'tuition', 'utility', 'other') then
      return jsonb_build_object('ok', false, 'reason', 'obligation_kind_invalid');
    end if;
    v_recurrence := coalesce(nullif(v_payload ->> 'recurrence', ''), 'monthly');
    if v_recurrence not in ('monthly', 'quarterly', 'yearly', 'once') then
      return jsonb_build_object('ok', false, 'reason', 'recurrence_invalid');
    end if;
    if nullif(v_payload ->> 'due_day', '') is not null then
      begin
        v_day := (v_payload ->> 'due_day')::int;
      exception when others then
        v_day := null;
      end;
      if v_day is null or v_day not between 1 and 31 then
        return jsonb_build_object('ok', false, 'reason', 'due_day_invalid');
      end if;
    end if;
    v_date := nullif(v_payload ->> 'due_date', '');
    if v_date is not null then
      begin
        if v_date !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'bad'; end if;
        perform v_date::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'due_date_invalid');
      end;
    end if;
    v_provider := nullif(btrim(coalesce(v_payload ->> 'provider', '')), '');
    if v_provider is not null and v_provider not in ('تابي', 'تمارة', 'فاليو') then
      v_provider := null;
    end if;
    -- عدد الأقساط له معنى مع مزوّد تقسيط بس، وهو اللي المتبقي منه بيبدأ.
    if v_provider is not null and nullif(v_payload ->> 'total_installments', '') is not null then
      begin
        v_total := round((v_payload ->> 'total_installments')::numeric)::int;
      exception when others then
        v_total := null;
      end;
      if v_total is null or v_total <= 0 or v_total > 600 then
        return jsonb_build_object('ok', false, 'reason', 'installments_invalid');
      end if;
    end if;
    insert into public.zad_obligations (id, user_id, title, amount, kind, recurrence, due_day, due_date, auto_detected, confirmed,
                                        active, provider, total_installments, remaining_installments)
    values (coalesce(v_new_id, gen_random_uuid()), p_uid, v_title, v_amount, v_kind, v_recurrence, v_day, v_date::date,
            coalesce((v_payload ->> 'auto_detected')::boolean, false), coalesce((v_payload ->> 'confirmed')::boolean, true), true,
            v_provider, v_total, v_total)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(o) from public.zad_obligations o where o.id = v_row_id));
  elsif p_kind = 'obligation.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('title', 'amount', 'kind', 'recurrence', 'due_day', 'due_date', 'confirmed', 'active') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
    end loop;
    if v_patch ? 'title' and length(btrim(coalesce(v_patch ->> 'title', ''))) not between 2 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'obligation_title_invalid');
    end if;
    if v_patch ? 'amount' then
      begin
        v_amount := public.zad_round_money(p_uid, (v_patch ->> 'amount')::numeric);
      exception when others then
        v_amount := null;
      end;
      if v_amount is null or v_amount <= 0 then
        return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
      elsif v_amount > 100000000 then
        return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
      end if;
    end if;
    if v_patch ? 'kind' and coalesce(v_patch ->> 'kind', '') not in ('rent', 'installment', 'debt', 'tuition', 'utility', 'other') then
      return jsonb_build_object('ok', false, 'reason', 'obligation_kind_invalid');
    end if;
    if v_patch ? 'recurrence' and coalesce(v_patch ->> 'recurrence', '') not in ('monthly', 'quarterly', 'yearly', 'once') then
      return jsonb_build_object('ok', false, 'reason', 'recurrence_invalid');
    end if;
    if v_patch ? 'due_day' and nullif(v_patch ->> 'due_day', '') is not null then
      begin
        v_day := (v_patch ->> 'due_day')::int;
      exception when others then
        v_day := null;
      end;
      if v_day is null or v_day not between 1 and 31 then
        return jsonb_build_object('ok', false, 'reason', 'due_day_invalid');
      end if;
    end if;
    if v_patch ? 'due_date' and nullif(v_patch ->> 'due_date', '') is not null then
      begin
        if v_patch ->> 'due_date' !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'bad'; end if;
        perform (v_patch ->> 'due_date')::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'due_date_invalid');
      end;
    end if;
    if v_patch ? 'confirmed' and jsonb_typeof(v_patch -> 'confirmed') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'confirmed_invalid');
    end if;
    if v_patch ? 'active' and jsonb_typeof(v_patch -> 'active') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'active_invalid');
    end if;
    update public.zad_obligations
       set title = case when v_patch ? 'title' then btrim(v_patch ->> 'title') else title end,
           amount = case when v_patch ? 'amount' then v_amount else amount end,
           kind = case when v_patch ? 'kind' then v_patch ->> 'kind' else kind end,
           recurrence = case when v_patch ? 'recurrence' then v_patch ->> 'recurrence' else recurrence end,
           due_day = case when v_patch ? 'due_day' then nullif(v_patch ->> 'due_day', '')::int else due_day end,
           due_date = case when v_patch ? 'due_date' then nullif(v_patch ->> 'due_date', '')::date else due_date end,
           confirmed = case when v_patch ? 'confirmed' then (v_patch ->> 'confirmed')::boolean else confirmed end,
           active = case when v_patch ? 'active' then (v_patch ->> 'active')::boolean else active end
     where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row),
      'after', (select to_jsonb(o) from public.zad_obligations o where o.id = v_row_id));
  elsif p_kind = 'obligation.deleted' then
    delete from public.zad_obligations where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  else
    if not v_row.active then
      return jsonb_build_object('ok', false, 'reason', 'already_inactive');
    end if;
    update public.zad_obligations set active = false where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row),
      'after', (select to_jsonb(o) from public.zad_obligations o where o.id = v_row_id));
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

-- zad_intent_subscription: body of 20261129010000_debts_obligations_subscriptions_door.sql, only round(x, 2) changed.
create or replace function public.zad_intent_subscription(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_row public.zad_subscriptions%rowtype;
  v_key text;
  v_title text;
  v_amount numeric;
  v_cycle text;
  v_date text;
  v_row_id uuid;
  v_new_id uuid;
  v_day int;
  v_type text;
begin
  if p_kind not in ('subscription.added', 'subscription.updated', 'subscription.deleted') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind in ('subscription.updated', 'subscription.deleted') then
    begin
      select * into v_row from public.zad_subscriptions
       where id = (v_payload ->> 'item_id')::uuid and user_id = p_uid for update;
    exception when others then
      v_row := null;
    end;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'subscription.added' then
    if nullif(v_payload ->> 'item_id', '') is not null then
      begin
        v_new_id := (v_payload ->> 'item_id')::uuid;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'item_not_found');
      end;
      select * into v_row from public.zad_subscriptions where id = v_new_id;
      if v_row.id is not null then
        if v_row.user_id <> p_uid then
          return jsonb_build_object('ok', false, 'reason', 'item_not_found');
        end if;
        return jsonb_build_object('ok', true, 'row_id', v_row.id,
          'payload', v_payload || jsonb_build_object('row_id', v_row.id, 'after', to_jsonb(v_row), 'replayed', true));
      end if;
    end if;
    v_title := btrim(coalesce(v_payload ->> 'title', ''));
    if length(v_title) not between 2 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'subscription_title_invalid');
    end if;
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
    v_date := nullif(v_payload ->> 'renewal_date', '');
    if v_date is not null then
      begin
        if v_date !~ '^\d{4}-\d{2}-\d{2}' then raise exception 'bad'; end if;
        v_date := substring(v_date from 1 for 10);
        perform v_date::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'renewal_date_invalid');
      end;
    end if;
    v_cycle := coalesce(nullif(v_payload ->> 'billing_cycle', ''), 'MONTHLY');
    if v_cycle not in ('MONTHLY', 'YEARLY', 'WEEKLY') then
      return jsonb_build_object('ok', false, 'reason', 'billing_cycle_invalid');
    end if;
    if nullif(v_payload ->> 'due_day', '') is not null then
      begin
        v_day := (v_payload ->> 'due_day')::int;
      exception when others then
        v_day := null;
      end;
      if v_day is null or v_day not between 1 and 31 then
        return jsonb_build_object('ok', false, 'reason', 'due_day_invalid');
      end if;
    end if;
    v_type := coalesce(nullif(v_payload ->> 'type', ''), 'subscription');
    if v_type !~ '^[a-z_]{2,30}$' then
      return jsonb_build_object('ok', false, 'reason', 'subscription_type_invalid');
    end if;
    insert into public.zad_subscriptions (id, user_id, title, amount, renewal_date, category, billing_cycle, is_active, due_day,
                                          type, provider, auto_deduct)
    values (coalesce(v_new_id, gen_random_uuid()), p_uid, v_title, v_amount, v_date,
            nullif(btrim(coalesce(v_payload ->> 'category', '')), ''), v_cycle, true, v_day, v_type,
            nullif(btrim(coalesce(v_payload ->> 'provider', '')), ''),
            coalesce((v_payload ->> 'auto_deduct')::boolean, false))
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(s) from public.zad_subscriptions s where s.id = v_row_id));
  elsif p_kind = 'subscription.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('title', 'amount', 'renewal_date', 'due_day', 'is_active', 'category', 'billing_cycle', 'type',
                       'provider', 'auto_deduct') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
    end loop;
    if v_patch ? 'title' and length(btrim(coalesce(v_patch ->> 'title', ''))) not between 2 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'subscription_title_invalid');
    end if;
    if v_patch ? 'amount' then
      begin
        v_amount := public.zad_round_money(p_uid, (v_patch ->> 'amount')::numeric);
      exception when others then
        v_amount := null;
      end;
      if v_amount is null or v_amount <= 0 then
        return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
      elsif v_amount > 100000000 then
        return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
      end if;
    end if;
    if v_patch ? 'renewal_date' and nullif(v_patch ->> 'renewal_date', '') is not null then
      begin
        if v_patch ->> 'renewal_date' !~ '^\d{4}-\d{2}-\d{2}' then raise exception 'bad'; end if;
        perform substring(v_patch ->> 'renewal_date' from 1 for 10)::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'renewal_date_invalid');
      end;
    end if;
    if v_patch ? 'due_day' and nullif(v_patch ->> 'due_day', '') is not null then
      begin
        v_day := (v_patch ->> 'due_day')::int;
      exception when others then
        v_day := null;
      end;
      if v_day is null or v_day not between 1 and 31 then
        return jsonb_build_object('ok', false, 'reason', 'due_day_invalid');
      end if;
    end if;
    if v_patch ? 'billing_cycle' and coalesce(v_patch ->> 'billing_cycle', '') not in ('MONTHLY', 'YEARLY', 'WEEKLY') then
      return jsonb_build_object('ok', false, 'reason', 'billing_cycle_invalid');
    end if;
    if v_patch ? 'type' and coalesce(v_patch ->> 'type', '') !~ '^[a-z_]{2,30}$' then
      return jsonb_build_object('ok', false, 'reason', 'subscription_type_invalid');
    end if;
    if v_patch ? 'is_active' and jsonb_typeof(v_patch -> 'is_active') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'is_active_invalid');
    end if;
    if v_patch ? 'auto_deduct' and jsonb_typeof(v_patch -> 'auto_deduct') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'auto_deduct_invalid');
    end if;
    update public.zad_subscriptions
       set title = case when v_patch ? 'title' then btrim(v_patch ->> 'title') else title end,
           amount = case when v_patch ? 'amount' then v_amount else amount end,
           renewal_date = case when v_patch ? 'renewal_date' then substring(nullif(v_patch ->> 'renewal_date', '') from 1 for 10) else renewal_date end,
           due_day = case when v_patch ? 'due_day' then nullif(v_patch ->> 'due_day', '')::int else due_day end,
           category = case when v_patch ? 'category' then nullif(btrim(coalesce(v_patch ->> 'category', '')), '') else category end,
           billing_cycle = case when v_patch ? 'billing_cycle' then v_patch ->> 'billing_cycle' else billing_cycle end,
           type = case when v_patch ? 'type' then v_patch ->> 'type' else type end,
           provider = case when v_patch ? 'provider' then nullif(btrim(coalesce(v_patch ->> 'provider', '')), '') else provider end,
           auto_deduct = case when v_patch ? 'auto_deduct' then (v_patch ->> 'auto_deduct')::boolean else auto_deduct end,
           is_active = case when v_patch ? 'is_active' then (v_patch ->> 'is_active')::boolean else is_active end
     where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row),
      'after', (select to_jsonb(s) from public.zad_subscriptions s where s.id = v_row_id));
  else
    delete from public.zad_subscriptions where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

-- zad_intent_settings: body of 20261129060000_telegram_notifications_door.sql, only round(x, 2) changed.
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

  if p_kind = 'settings.cycle_start_set' then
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

-- zad_intent_appointment: body of 20261203000000_child_appointment_went.sql, only round(x, 2) changed.
create or replace function public.zad_intent_appointment(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_src jsonb;
  v_row public.zad_appointments%rowtype;
  v_row_id uuid;
  v_new_id uuid;
  v_before jsonb := '{}'::jsonb;
  v_key text;
  v_reason text;
  v_member uuid;
  v_occ timestamptz;
  v_ref timestamptz;
  v_guardian boolean := false;
begin
  if p_kind not in ('appointment.added', 'appointment.updated', 'appointment.deleted', 'appointment.occurrence_confirmed') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind in ('appointment.updated', 'appointment.deleted', 'appointment.occurrence_confirmed') then
    begin
      select * into v_row from public.zad_appointments
       where id = (v_payload ->> 'item_id')::uuid and user_id = p_uid for update;
    exception when others then
      v_row := null;
    end;
    -- E29-3: مسؤول القاصر أو بديله يأكد مرة من ميعاده الطبي بس (صف تأكيد، من غير أي كتابة على الميعاد).
    if v_row.id is null and p_kind = 'appointment.occurrence_confirmed' then
      begin
        select a.* into v_row from public.zad_appointments a
         where a.id = (v_payload ->> 'item_id')::uuid and a.kind = 'medical' and a.recurrence <> 'hourly'
           and p_uid = any (public.zad_child_adults(a.user_id)) for update;
      exception when others then
        v_row := null;
      end;
      v_guardian := v_row.id is not null;
    end if;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'appointment.occurrence_confirmed' then
    -- «رحت المرة دي»: صف تأكيد بس. صف الميعاد مابيتلمسش، فالسلسلة عمرها ما تتقفل من هنا.
    if v_row.recurrence = 'once' and not v_guardian then
      return jsonb_build_object('ok', false, 'reason', 'not_recurring');
    end if;
    -- المسؤول: مرة محددة ووقتها جه؛ والمرة الواحدة اللي اتقفلت «done» لسه ينفع تتأكد.
    if v_guardian and nullif(v_payload ->> 'occurrence_at', '') is null then
      return jsonb_build_object('ok', false, 'reason', 'occurrence_unknown');
    end if;
    if v_row.status <> 'upcoming' and not (v_guardian and v_row.status = 'done') then
      return jsonb_build_object('ok', false, 'reason', 'appt_not_upcoming');
    end if;
    if nullif(v_payload ->> 'occurrence_at', '') is not null then
      begin
        v_occ := (v_payload ->> 'occurrence_at')::timestamptz;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'occurrence_unknown');
      end;
      -- المرة لازم تكون الحالية، أو واحدة اتبعتلها تذكير (الصف ممكن يكون اتنقل للي بعدها).
      if v_occ <> v_row.starts_at and not exists (
        select 1 from public.zad_voice_moments r
         where r.user_id = v_row.user_id and r.moment = 'appointment_soon' and r.facts ->> 'appointment_id' = v_row.id::text
           and (r.facts ->> 'starts_at')::timestamptz = v_occ) then
        return jsonb_build_object('ok', false, 'reason', 'occurrence_unknown');
      end if;
    else
      -- زرار «تم» في التطبيق: آخر مرة اتبعتلها تذكير وعدّى ميعادها من ١٢ ساعة بالكتير، وإلا المرة المعروضة في الصف.
      v_ref := least(coalesce(p_occurred, now()), now());
      select max((r.facts ->> 'starts_at')::timestamptz) into v_occ from public.zad_voice_moments r
       where r.user_id = p_uid and r.moment = 'appointment_soon' and r.facts ->> 'appointment_id' = v_row.id::text
         and (r.facts ->> 'starts_at')::timestamptz <= v_ref
         and (r.facts ->> 'starts_at')::timestamptz > v_ref - interval '12 hours';
      v_occ := coalesce(v_occ, v_row.starts_at);
    end if;
    if v_guardian and v_occ > now() then
      return jsonb_build_object('ok', false, 'reason', 'occurrence_unknown');
    end if;
    insert into public.zad_appointment_confirmations (appointment_id, occurrence_at, user_id)
    values (v_row.id, v_occ, p_uid)
    on conflict (appointment_id, occurrence_at) do nothing;
    return jsonb_build_object('ok', true, 'row_id', v_row.id,
      'payload', v_payload || jsonb_build_object('row_id', v_row.id, 'occurrence_at', v_occ));
  end if;

  -- الفرد المربوط بالميعاد لازم يكون من عيلة صاحبه.
  v_src := case p_kind when 'appointment.added' then v_payload when 'appointment.updated' then v_payload -> 'patch' end;
  if nullif(v_src ->> 'family_member_id', '') is not null then
    begin
      v_member := (v_src ->> 'family_member_id')::uuid;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'member_not_in_family');
    end;
    if not public.zad_appointment_member_ok(p_uid, v_member) then
      return jsonb_build_object('ok', false, 'reason', 'member_not_in_family');
    end if;
  end if;

  if p_kind = 'appointment.added' then
    -- العميل (الـOutbox) بيختار id الصف. لو الصف ده بتاعي موجود فالنية اتطبقت قبل كده بمفتاح تاني: رجّعه من غير كتابة.
    -- لو بتاع حد تاني أو id مش UUID: item_not_found (من غير ما نقول إنه موجود).
    if nullif(v_payload ->> 'item_id', '') is not null then
      begin
        v_new_id := (v_payload ->> 'item_id')::uuid;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'item_not_found');
      end;
      select * into v_row from public.zad_appointments where id = v_new_id;
      if v_row.id is not null then
        if v_row.user_id <> p_uid then
          return jsonb_build_object('ok', false, 'reason', 'item_not_found');
        end if;
        return jsonb_build_object('ok', true, 'row_id', v_row.id,
          'payload', v_payload || jsonb_build_object('row_id', v_row.id, 'after', to_jsonb(v_row), 'replayed', true));
      end if;
    end if;
    v_src := jsonb_build_object('kind', 'personal', 'remind_minutes_before', 0, 'recurrence', 'once', 'source', 'chat') || v_payload;
    v_reason := public.zad_intent_appointment_fields(v_src, true);
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    insert into public.zad_appointments (id, user_id, title, kind, starts_at, place_label, remind_minutes_before, recurrence, source,
                                         for_person, expected_cost, family_member_id)
    values (coalesce(v_new_id, gen_random_uuid()), p_uid, btrim(v_src ->> 'title'), v_src ->> 'kind', (v_src ->> 'starts_at')::timestamptz,
            nullif(v_src ->> 'place_label', ''), (v_src ->> 'remind_minutes_before')::numeric::int, v_src ->> 'recurrence',
            v_src ->> 'source', nullif(btrim(coalesce(v_src ->> 'for_person', '')), ''),
            public.zad_round_money(p_uid, (v_src ->> 'expected_cost')::numeric), v_member)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(a) from public.zad_appointments a where a.id = v_row_id));
  elsif p_kind = 'appointment.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('status', 'starts_at', 'title', 'place_label', 'recurrence', 'remind_minutes_before', 'expected_cost', 'family_member_id') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
      v_before := v_before || jsonb_build_object(v_key, to_jsonb(v_row) -> v_key);
    end loop;
    v_reason := public.zad_intent_appointment_fields(v_patch, false);
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    update public.zad_appointments
       set status = case when v_patch ? 'status' then v_patch ->> 'status' else status end,
           starts_at = case when v_patch ? 'starts_at' then (v_patch ->> 'starts_at')::timestamptz else starts_at end,
           title = case when v_patch ? 'title' then btrim(v_patch ->> 'title') else title end,
           place_label = case when v_patch ? 'place_label' then nullif(v_patch ->> 'place_label', '') else place_label end,
           recurrence = case when v_patch ? 'recurrence' then v_patch ->> 'recurrence' else recurrence end,
           remind_minutes_before = case when v_patch ? 'remind_minutes_before'
                                        then (v_patch ->> 'remind_minutes_before')::numeric::int else remind_minutes_before end,
           expected_cost = case when v_patch ? 'expected_cost' then public.zad_round_money(p_uid, (v_patch ->> 'expected_cost')::numeric) else expected_cost end,
           family_member_id = case when v_patch ? 'family_member_id' then v_member else family_member_id end,
           updated_at = now()
     where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before,
      'after', (select to_jsonb(a) from public.zad_appointments a where a.id = v_row_id));
  else
    delete from public.zad_appointments where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

-- zad_budget_state: body of 20261129070000_budget_reads_from_user_budget.sql, only round(x, 2) changed.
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

-- zad_bank_twin_service: body of 20261102080000_bank_twin_bank_named.sql, only round(x, 2) changed.
create or replace function public.zad_bank_twin_service(p_user uuid, p_amount numeric)
returns uuid
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select t.id
    from public.zad_transactions t
   where t.id = private.zad_bank_twin(p_user, public.zad_round_money(p_user, p_amount), now())
     and (nullif(btrim(coalesce(t.merchant_name, '')), '') is null
          or t.merchant_name ~ '^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+$'
          or lower(btrim(t.merchant_name)) = lower(btrim(coalesce(t.bank_name, '')))
          or lower(btrim(t.merchant_name)) = lower(btrim(coalesce(t.title, ''))));
$$;

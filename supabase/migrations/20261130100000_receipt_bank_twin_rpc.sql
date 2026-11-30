-- E22: فاتورة اتصوّرت ودفعتها قناة البنك اتسجلت قبل كده = مايتخصمش مرتين.
--
-- المالك صوّر فاتورة، وإشعار البنك/إنستاباي كان سجّل الدفع وخصمه، وحفظ الفاتورة خصم تاني. وكان قايل للتطبيق إنه
-- معاه كاش. القاعدة كانت منسوخة في Dart (bank_twin.dart) وفي بوت تليجرام (receiptBankMatch.ts)، وبتتجاهل التحويل
-- وسحب الكاش، وبترجّع «مفيش مقابل» لو الفاتورة كاش. دلوقتي السيرفر هو اللي بيقرر:
--
--   zad_receipt_bank_candidates(total, spent_at, paid_with)   قراية للمستخدم الحالي (auth.uid())
--   zad_receipt_bank_candidates_service(user, total, ...)     نفس القراية لبوت تليجرام (service_role بس)
--       status = حالة الاقتراح (awaiting_confirmation|needs_classification) أو null للصف المسجل.
--       المرشحين: مصروف/تحويل من قناة البنك (source_type = notification_listener) لسه مش مربوط بشرا، أو اقتراح
--       مفتوح، جوه ±٢٤ ساعة و±٢٪ من إجمالي الفاتورة (أو ٠٫٠١). الأقرب في الوقت أولاً، وعند التساوي الأقرب مبلغاً.
--       كل مرشح: id وkind (transaction|proposal) وtxn_kind وtransfer_to وamount وmerchant وat وsuggested:
--         link                 نفس الدفعة: اربطها من غير خصم تاني (الافتراضي لدفع كارت أو إنستاباي)
--         treat_as_withdrawal  سجل البنك سحب كاش: الفاتورة بتتخصم من محفظة الكاش
--         separate             عملية تانية: سجّل الاتنين
--       paid_with مابيفلترش (وده كان العطل): الفاتورة «كاش» ممكن تكون نفس دفعة البنك، والمستخدم هو اللي يقرر.
--
-- وفي الباب الوحيد (zad_intent_money، فوق نسخة 20261128210000 بالحرف):
--   money.logged + links_to {links_to, title?, category?, merchant_name?}   مفيش صف مصروف تاني: سجل البنك نفسه
--       بياخد الاسم والفئة والمحل، والتحويل (دفع إنستاباي لمحل) بيتحوّل مصروف. بنود الفاتورة بتتعلق بيه بعدها
--       بـ merge_with في باب الشرا.
--   money.reclassified_cash_withdrawal {item_id}   سجل البنك ده سحب كاش (تحويل لمحفظة الكاش) مش مصروف، فالفاتورة
--       الكاش بتتخصم من الكاش. التكرار بنفس الحالة = replayed من غير كتابة.
-- وzad_commit_my_intent بيقبل النوع الجديد (money.logged كان فيه أصلاً).

create schema if not exists private;

create or replace function private.zad_receipt_bank_candidates_impl(p_user uuid, p_total numeric, p_spent_at timestamptz)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_tol numeric;
  v_out jsonb;
begin
  if p_user is null or p_total is null or p_total <= 0 or p_spent_at is null then
    return '[]'::jsonb;
  end if;
  v_tol := greatest(p_total * 0.02, 0.01) + 0.000000001;

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', x.id, 'kind', x.kind, 'txn_kind', x.txn_kind, 'transfer_to', x.transfer_to,
           'amount', x.amount, 'merchant', x.merchant, 'at', x.occurred_at, 'status', x.status,
           'suggested', case
             when x.kind = 'transaction' and x.txn_kind = 'transfer' and x.transfer_to = 'cash' then 'treat_as_withdrawal'
             when x.kind = 'proposal' and x.transfer_to = 'cash' then 'separate'
             else 'link' end)
         order by x.gap, x.diff), '[]'::jsonb)
    into v_out
    from (
      select c.*, abs(extract(epoch from c.occurred_at - p_spent_at)) as gap, abs(c.amount - p_total) as diff
        from (
          select 'transaction'::text as kind, t.id, t.txn_kind, t.transfer_to, t.amount,
                 coalesce(nullif(btrim(t.merchant_name), ''), t.title) as merchant, t.created_at as occurred_at, null::text as status
            from public.zad_transactions t
           where t.user_id = p_user
             and t.source_type = 'notification_listener'
             and t.is_expense
             and t.txn_kind in ('expense', 'transfer')
             and not exists (select 1 from public.zad_purchases p where p.transaction_id = t.id)
          union all
          select 'proposal'::text, q.id, coalesce(q.txn_kind, 'expense'), q.transfer_to, q.amount,
                 coalesce(nullif(btrim(q.merchant_name), ''), q.title), q.created_at, q.status
            from public.zad_transaction_proposals q
           where q.user_id = p_user
             and q.status in ('awaiting_confirmation', 'needs_classification')
             and coalesce(q.txn_kind, 'expense') <> 'income'
        ) c
       where abs(c.amount - p_total) <= v_tol
         and abs(extract(epoch from c.occurred_at - p_spent_at)) <= 86400
       order by abs(extract(epoch from c.occurred_at - p_spent_at)), abs(c.amount - p_total)
       limit 3
    ) x;
  return v_out;
end;
$fn$;

revoke all on function private.zad_receipt_bank_candidates_impl(uuid, numeric, timestamptz) from public, anon, authenticated;

create or replace function public.zad_receipt_bank_candidates(p_total numeric, p_spent_at timestamptz, p_paid_with text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
begin
  if auth.uid() is null then
    return '[]'::jsonb;
  end if;
  -- p_paid_with مقصود مايفلترش: الفاتورة اللي المستخدم قال عليها «كاش» ممكن تكون نفس دفعة البنك.
  return private.zad_receipt_bank_candidates_impl(auth.uid(), p_total, p_spent_at);
end;
$fn$;

revoke all on function public.zad_receipt_bank_candidates(numeric, timestamptz, text) from public, anon;
grant execute on function public.zad_receipt_bank_candidates(numeric, timestamptz, text) to authenticated, service_role;

create or replace function public.zad_receipt_bank_candidates_service(p_user uuid, p_total numeric, p_spent_at timestamptz, p_paid_with text default null)
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select private.zad_receipt_bank_candidates_impl(p_user, p_total, p_spent_at);
$$;

revoke all on function public.zad_receipt_bank_candidates_service(uuid, numeric, timestamptz, text) from public, anon, authenticated;
grant execute on function public.zad_receipt_bank_candidates_service(uuid, numeric, timestamptz, text) to service_role;

-- الباب: links_to وreclassified_cash_withdrawal فوق zad_intent_money بتاع P3.12.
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
        v_amount := round((p_payload -> 'purchase' ->> 'amount')::numeric, 2);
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
    v_amount := round((v_fields ->> 'amount')::numeric, 2);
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
    v_amount := round((v_fields ->> 'amount')::numeric, 2);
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

revoke all on function public.zad_intent_money(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- غلاف الموبايل: نفس قايمة 20261129060000 + النوع الجديد.
create or replace function public.zad_commit_my_intent(
  p_kind text,
  p_client_event_id text,
  p_payload jsonb,
  p_occurred_at timestamptz default null,
  p_trace_id text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $w$
declare
  v_uid uuid := auth.uid();
  v_intent jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;
  if p_kind is null or p_kind not in ('inventory.added', 'inventory.consumed', 'inventory.quantity_set',
                                      'inventory.rate_corrected',
                                      'money.logged', 'money.updated', 'money.deleted', 'money.limit_set',
                                      'money.category_budget_set', 'money.reclassified_cash_withdrawal',
                                      'settings.emergency_fund_set',
                                      'debt.added', 'debt.updated', 'debt.deleted',
                                      'obligation.added', 'obligation.updated', 'obligation.deleted',
                                      'subscription.added', 'subscription.updated', 'subscription.deleted',
                                      'settings.cycle_start_set', 'settings.market_set', 'settings.app_flag_set',
                                      'maintenance.added', 'maintenance.updated', 'maintenance.deleted',
                                      'document.saved', 'document.deleted',
                                      'appointment.added', 'appointment.updated', 'appointment.deleted',
                                      'family.chore_added', 'family.chore_pref_set', 'family.goal_added',
                                      'family.spend_limits_set', 'family.fund_added', 'family.fund_contributed',
                                      'family.challenge_added',
                                      'settings.notification_switch_set', 'settings.telegram_unlinked') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  if p_occurred_at is not null and p_occurred_at > now() + interval '1 hour' then
    return jsonb_build_object('ok', false, 'reason', 'bad_shape');
  end if;

  v_intent := jsonb_build_object(
    'kind', p_kind,
    'client_event_id', p_client_event_id,
    'source', 'manual',
    'payload', p_payload);
  if p_occurred_at is not null then
    v_intent := v_intent || jsonb_build_object('occurred_at', p_occurred_at);
  end if;
  if nullif(btrim(coalesce(p_trace_id, '')), '') is not null then
    v_intent := v_intent || jsonb_build_object('trace_id', btrim(p_trace_id));
  end if;
  return public.zad_commit_intent(v_intent);
end;
$w$;

revoke all on function public.zad_commit_my_intent(text, text, jsonb, timestamptz, text) from public, anon;
grant execute on function public.zad_commit_my_intent(text, text, jsonb, timestamptz, text) to authenticated, service_role;

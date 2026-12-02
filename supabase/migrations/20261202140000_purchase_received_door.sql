-- E13 «إتمام الطلبات» (قرار المالك النهائي: مفيش جدول طلبات جديد). «الطلب وصل واتدفع» = تأكيد بشري (source=manual)
-- بيتسجّل عن طريق باب الشرا الموجود money.purchase (20261019180000): بيقفل الفلوس (المصروف بينزّل الرصيد المتاح)، وبيحدّث
-- المخزون والدوا، وبيشطب سطر قايمة التسوق، وبيتعاد من غير تكرار (id المصروف = purchase.id).
--
--   * نوع جديد رفيع في مجال purchase: purchase.received {purchase:{id (uuid، إجباري)، amount، title، lines…}} — مفتاح التكرار
--     المتفق عليه من العميل 'purchase.received:' || purchase.id. بيعدّي على zad_intent_money('money.purchase') بنفس الـpurchase
--     بالحرف، فكل حراسه (التكرار، تطابق البنك، العناوين المتخمَّنة) شغالة.
--   * manual بس: أي source غير manual (model/cron/bank/receipt) بيترفض بـmanual_only ويتسجّل في zad_guard_events. الفلوس مابتتنفّذش
--     بالسكوت. money.purchase نفسه ماتغيّرش (إيصال الكاميرا والنموذج لسه شغالين زي ما هما).
--   * الباب لازم يعدّي source لدالة المجال: zad_commit_intent = نسخة 20261202120000 بالحرف، والفرق الوحيد إن purchase بياخد _source
--     في الـpayload زي learned. zad_intent_purchase القديمة اتسمّت zad_intent_purchase_core من غير تغيير (purchase.rated).
--   * zad_commit_my_intent = نسخة 20261202120000 + 'purchase.received' (الموبايل = manual دايماً).

alter function public.zad_intent_purchase(uuid, text, jsonb, timestamptz) rename to zad_intent_purchase_core;

create or replace function public.zad_intent_purchase(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_purchase jsonb;
  v_res jsonb;
begin
  if p_kind <> 'purchase.received' then
    return public.zad_intent_purchase_core(p_uid, p_kind, p_payload - '_source', p_occurred);
  end if;

  if coalesce(p_payload ->> '_source', '') <> 'manual' then
    return jsonb_build_object('ok', false, 'reason', 'manual_only');
  end if;

  v_purchase := p_payload -> 'purchase';
  if jsonb_typeof(v_purchase) is distinct from 'object' then
    return jsonb_build_object('ok', false, 'reason', 'bad_payload');
  end if;
  begin
    perform (v_purchase ->> 'id')::uuid;
  exception when others then
    return jsonb_build_object('ok', false, 'reason', 'purchase_id_required');
  end;
  if (v_purchase ->> 'id') is null then
    return jsonb_build_object('ok', false, 'reason', 'purchase_id_required');
  end if;

  v_res := public.zad_intent_money(p_uid, 'money.purchase', jsonb_build_object('purchase', v_purchase), p_occurred);
  if (v_res ->> 'ok')::boolean is not true then
    return v_res;
  end if;
  return jsonb_set(v_res, '{payload}', (v_res -> 'payload') || jsonb_build_object('received', true));
end;
$fn$;
revoke all on function public.zad_intent_purchase(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;
revoke all on function public.zad_intent_purchase_core(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- ── الباب: نسخة 20261202120000 + purchase بياخد _source ─────────────────────────────────────────────────
create or replace function public.zad_commit_intent(p_intent jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_claims jsonb := coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb;
  v_uid uuid := auth.uid();
  v_kind text := p_intent ->> 'kind';
  v_cid text := p_intent ->> 'client_event_id';
  v_source text := coalesce(p_intent ->> 'source', 'model');
  v_payload jsonb := coalesce(p_intent -> 'payload', '{}'::jsonb);
  v_conf numeric;
  v_occurred timestamptz;
  v_member uuid;
  v_existing public.zad_events%rowtype;
  v_reason text;
  v_res jsonb;
  v_event_id uuid;
  v_trace text := nullif(btrim(coalesce(p_intent ->> 'trace_id', '')), '');
begin
  -- trace_id اختياري: لو شكله غلط بنتجاهله (التتبّع مايوقّفش كتابة).
  if v_trace is not null and length(v_trace) not between 8 and 64 then
    v_trace := null;
  end if;

  -- مين: JWT العميل لو موجود، وإلا (السيرفر) user_id اللي في النية. JWT عميل من غير sub = مرفوض.
  if v_uid is null then
    if v_claims ->> 'role' in ('authenticated', 'anon') then
      return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
    end if;
    begin
      v_uid := (p_intent ->> 'user_id')::uuid;
    exception when others then
      v_uid := null;
    end;
  end if;
  if v_uid is null or not exists (select 1 from auth.users where id = v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;

  -- الشكل: النوع (بادئة مجال معروف — النوع نفسه بتراجعه دالة المجال)، مفتاح التكرار، المصدر، الثقة، الوقت، الفرد.
  if v_kind is null or split_part(v_kind, '.', 1) not in ('inventory', 'shopping', 'pharmacy', 'money', 'subscription', 'debt',
                                                           'obligation', 'maintenance', 'document', 'appointment', 'settings', 'goal', 'trait', 'profile', 'family', 'purchase', 'learned') then
    v_reason := 'unknown_kind';
  elsif v_cid is null or length(v_cid) not between 1 and 100 then
    v_reason := 'bad_client_event_id';
  elsif v_source not in ('manual', 'receipt', 'bank', 'model', 'cron') then
    v_reason := 'bad_source';
  elsif jsonb_typeof(v_payload) <> 'object' then
    v_reason := 'bad_payload';
  end if;
  if v_reason is null then
    begin
      v_conf := (p_intent ->> 'confidence')::numeric;
      v_occurred := coalesce((p_intent ->> 'occurred_at')::timestamptz, now());
    exception when others then
      v_reason := 'bad_shape';
    end;
  end if;
  if v_reason is null and v_conf is not null and v_conf not between 0 and 1 then
    v_reason := 'bad_confidence';
  end if;
  if v_reason is null then
    if p_intent ? 'member_id' then
      begin
        v_member := (p_intent ->> 'member_id')::uuid;
      exception when others then
        v_member := null;
      end;
      if v_member is null or not exists (
        select 1 from public.zad_household_members where id = v_member and user_id = v_uid and archived_at is null
      ) then
        v_reason := 'member_not_in_household';
      end if;
    else
      v_member := public.zad_self_member(v_uid);
    end if;
  end if;
  if v_reason is not null then
    insert into public.zad_guard_events (user_id, kind, reason, source, intent)
    values (v_uid, coalesce(v_kind, '?'), v_reason, v_source, p_intent);
    return jsonb_build_object('ok', false, 'reason', v_reason);
  end if;

  -- تكرار: نفس النتيجة.
  select * into v_existing from public.zad_events where user_id = v_uid and client_event_id = v_cid;
  if found then
    return jsonb_build_object('ok', true, 'duplicate', true, 'event_id', v_existing.id, 'kind', v_existing.kind,
      'row_id', v_existing.payload ->> 'row_id');
  end if;

  -- القيود والكتابة في دالة المجال، والحدث معاها. لو نفس المفتاح اتكتب في نفس اللحظة من طلب تاني: الكتابة بتترجع
  -- ونرجّع نتيجته.
  begin
    -- if/elsif مش case: case بيحضّر كل النداءات مرة واحدة ويقع لو دالة مجال لسه مش موجودة.
    if split_part(v_kind, '.', 1) = 'inventory' then
      v_res := public.zad_intent_inventory(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'shopping' then
      v_res := public.zad_intent_shopping(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'pharmacy' then
      v_res := public.zad_intent_pharmacy(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'money' then
      v_res := public.zad_intent_money(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'subscription' then
      v_res := public.zad_intent_subscription(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'debt' then
      v_res := public.zad_intent_debt(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'obligation' then
      v_res := public.zad_intent_obligation(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'maintenance' then
      v_res := public.zad_intent_maintenance(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'document' then
      v_res := public.zad_intent_document(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'appointment' then
      v_res := public.zad_intent_appointment(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'settings' then
      v_res := public.zad_intent_settings(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'goal' then
      v_res := public.zad_intent_goal(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'trait' then
      v_res := public.zad_intent_trait(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'profile' then
      v_res := public.zad_intent_profile(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'family' then
      v_res := public.zad_intent_family(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'purchase' then
      v_res := public.zad_intent_purchase(v_uid, v_kind, v_payload || jsonb_build_object('_source', v_source), v_occurred);
    elsif split_part(v_kind, '.', 1) = 'learned' then
      v_res := public.zad_intent_learned(v_uid, v_kind, v_payload || jsonb_build_object('_source', v_source), v_occurred);
    end if;
    if (v_res ->> 'ok')::boolean is not true then
      v_reason := coalesce(v_res ->> 'reason', 'refused');
    else
      v_payload := v_res -> 'payload';
      insert into public.zad_events (user_id, member_id, client_event_id, kind, payload, occurred_at, source, confidence, trace_id)
      values (v_uid, v_member, v_cid, v_kind, v_payload, v_occurred, v_source, v_conf, v_trace)
      returning id into v_event_id;
    end if;
  exception when unique_violation then
    select * into v_existing from public.zad_events where user_id = v_uid and client_event_id = v_cid;
    if not found then
      raise;
    end if;
    return jsonb_build_object('ok', true, 'duplicate', true, 'event_id', v_existing.id, 'kind', v_existing.kind,
      'row_id', v_existing.payload ->> 'row_id');
  end;

  if v_reason is not null then
    insert into public.zad_guard_events (user_id, kind, reason, source, intent)
    values (v_uid, v_kind, v_reason, v_source, p_intent);
    return jsonb_build_object('ok', false, 'reason', v_reason, 'detail', v_res -> 'detail');
  end if;

  return jsonb_build_object('ok', true, 'duplicate', false, 'event_id', v_event_id, 'kind', v_kind,
    'row_id', v_res -> 'row_id', 'before', v_payload -> 'before', 'after', v_payload -> 'after', 'payload', v_payload);
end;
$fn$;


-- ── غلاف الموبايل: نسخة 20261202120000 + purchase.received ──────────────────────────────────────────────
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
                                      'settings.notification_switch_set', 'settings.telegram_unlinked',
                                      'trait.set', 'trait.end',
                                      'learned.confirm', 'learned.reject', 'learned.forget', 'learned.share_set',
                                      'purchase.received') then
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

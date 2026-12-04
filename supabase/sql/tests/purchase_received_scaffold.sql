-- 20261202140000 (purchase.received) فوق سلسلة household_privacy_learned (بعد 20261202120000). بيستبدل zad_intent_money البديل
-- بواحد بيفهم money.purchase بشكل الحقيقي المهم هنا: id المصروف = purchase.id (تكرار نفس الـid = نفس الصف، من غير كتابة تانية)،
-- وبيرفض amount غير موجب. الباب الحقيقي (zad_record_purchase_service) متغطي في purchase_door_test. Never against live.
\set ON_ERROR_STOP on

create or replace function public.zad_intent_money(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb language plpgsql set search_path = public as $fn$
declare v public.zad_transactions%rowtype; v_id uuid; v_p jsonb := p_payload -> 'purchase';
begin
  if p_kind <> 'money.purchase' then return jsonb_build_object('ok', false, 'reason', 'unknown_kind'); end if;
  if coalesce((v_p ->> 'amount')::numeric, 0) <= 0 then return jsonb_build_object('ok', false, 'reason', 'amount_invalid'); end if;
  v_id := (v_p ->> 'id')::uuid;
  select * into v from public.zad_transactions where id = v_id and user_id = p_uid;
  if found then
    return jsonb_build_object('ok', true, 'row_id', v.id, 'payload', p_payload || jsonb_build_object('row_id', v.id, 'after', jsonb_build_object('ok', true, 'replayed', true)));
  end if;
  insert into public.zad_transactions (id, user_id, amount, title) values (v_id, p_uid, (v_p ->> 'amount')::numeric, v_p ->> 'title') returning * into v;
  return jsonb_build_object('ok', true, 'row_id', v.id, 'payload', p_payload || jsonb_build_object('row_id', v.id, 'after', jsonb_build_object('ok', true, 'status', 'recorded')));
end $fn$;

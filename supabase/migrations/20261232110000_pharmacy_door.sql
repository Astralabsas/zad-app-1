-- خطة ٣.١هـ: كتابات التطبيق على الصيدلية تعدّي من الباب (البوت والتطبيق على طريق واحد). الصحة خاصة: مفيش توسيع لمين يقرا أو يكتب.
--
--   pharmacy.item_saved         {id, name, dosage?, category?, unit?, dose_times?, daily_dose_count?, units_per_dose?, expiry_date?,
--                                active_ingredient?, price?, is_recurring?, family_member_id?, for_person?, user_id?}
--                               id من العميل (uuid). موجود: يتعدّل (الأعمدة اللي في الـpayload بس، زي upsert PostgREST)؛ مش موجود: صف جديد.
--                               الصف دايماً بتاع العميل نفسه: policy الجدول (user_own_pharmacy_items) بتقول user_id = auth.uid()،
--                               فـuser_id تاني في الـpayload، أو id لصف حد تاني = مرفوض (member_not_granted / item_not_found).
--   pharmacy.quantity_confirmed {item_id, quantity, at?}   «عدّيت العلبة»: remaining_quantity = العدد، dose_carry = 0، qty_confirmed_at.
--                               نفس الشرط (الصف بتاع العميل نفسه).
--   pharmacy.dose_snoozed       موجود من 20261122120000 (item_id, scheduled_at, minutes)، واتضاف بس لقايمة غلاف الموبايل.
--
-- القاصر: zad_intent_pharmacy_can_write بتمنعه من الباب كله (20261128190000)، فالنوعين الجداد بيمروا عليها قبل أي كتابة.
-- الاستثناء: القاصر يأجّل جرعة دواه هو (pharmacy.dose_snoozed على صفه بس)؛ البالغ بيفضل على المسار القديم.
-- الأنواع القديمة (pharmacy.added/updated/...) زي ما هي. تريجر العميل (20261232050000) سايبه: الاتنين يشتغلوا.
-- Dispatch: تعديل نصي على آخر تعريف لـzad_intent_pharmacy وعلى غلاف الموبايل (الاتنين بيرفعوا لو المرساة مش موجودة).

create or replace function public.zad_intent_pharmacy_client(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_id uuid;
  v_row public.zad_pharmacy_items%rowtype;
  v_name text;
  v_count int;
  v_upd numeric;
  v_price double precision;
  v_recurring boolean;
  v_fm uuid;
  v_qty int;
  v_at timestamptz;
  v_user uuid;
  v_min int;
begin
  -- القاصر ممنوع من الباب كله، والصف بتاع العميل نفسه بس (RLS الجدول).
  -- الاستثناء الوحيد: القاصر يأجّل جرعة دواه هو (وقت بس، وRLS بتسمح بيه النهارده).
  if p_kind <> 'pharmacy.dose_snoozed' and not public.zad_intent_pharmacy_can_write(p_uid, p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'member_not_granted');
  end if;

  begin
    v_id := (p_payload ->> case when p_kind = 'pharmacy.item_saved' then 'id' else 'item_id' end)::uuid;
  exception when others then
    v_id := null;
  end;
  if v_id is null then
    return jsonb_build_object('ok', false, 'reason', 'item_id_invalid');
  end if;

  select * into v_row from public.zad_pharmacy_items where id = v_id for update;
  if v_row.id is not null and v_row.user_id is distinct from p_uid then
    return jsonb_build_object('ok', false, 'reason', 'item_not_found');
  end if;

  if p_kind = 'pharmacy.dose_snoozed' then
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
    begin
      v_at := (p_payload ->> 'scheduled_at')::timestamptz;
      v_min := (p_payload ->> 'minutes')::numeric::int;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'dose_slot_invalid');
    end;
    if v_at is null then
      return jsonb_build_object('ok', false, 'reason', 'dose_slot_invalid');
    end if;
    if v_min is null or v_min not between 5 and 240 then
      return jsonb_build_object('ok', false, 'reason', 'snooze_minutes_invalid');
    end if;
    insert into public.zad_dose_snoozes (user_id, item_id, scheduled_at, snooze_until)
    values (p_uid, v_id, v_at, now() + make_interval(mins => v_min))
    on conflict (user_id, item_id, scheduled_at) do update set snooze_until = excluded.snooze_until;
    return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', p_payload || jsonb_build_object('row_id', v_id));
  end if;

  if p_kind = 'pharmacy.quantity_confirmed' then
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
    begin
      v_qty := (p_payload ->> 'quantity')::numeric::int;
      v_at := coalesce(nullif(p_payload ->> 'at', '')::timestamptz, p_occurred);
    exception when others then
      v_qty := null;
    end;
    if v_qty is null or v_qty not between 0 and 10000 then
      return jsonb_build_object('ok', false, 'reason', 'qty_invalid');
    end if;
    update public.zad_pharmacy_items set remaining_quantity = v_qty, dose_carry = 0, qty_confirmed_at = v_at where id = v_id;
    return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', p_payload || jsonb_build_object('row_id', v_id,
      'before', v_row.remaining_quantity, 'after', v_qty));
  end if;

  -- pharmacy.item_saved
  begin
    v_user := nullif(p_payload ->> 'user_id', '')::uuid;
  exception when others then
    v_user := null;
    return jsonb_build_object('ok', false, 'reason', 'member_not_granted');
  end;
  if v_user is not null and v_user <> p_uid then
    return jsonb_build_object('ok', false, 'reason', 'member_not_granted');
  end if;
  v_name := btrim(coalesce(p_payload ->> 'name', ''));
  if length(v_name) < 1 or length(v_name) > 120 then
    return jsonb_build_object('ok', false, 'reason', 'name_invalid');
  end if;
  begin
    v_count := nullif(p_payload ->> 'daily_dose_count', '')::numeric::int;
    v_upd := nullif(p_payload ->> 'units_per_dose', '')::numeric;
    v_price := nullif(p_payload ->> 'price', '')::double precision;
    v_recurring := nullif(p_payload ->> 'is_recurring', '')::boolean;
    v_fm := nullif(p_payload ->> 'family_member_id', '')::uuid;
  exception when others then
    return jsonb_build_object('ok', false, 'reason', 'bad_shape');
  end;

  begin
    if v_row.id is not null then
      -- الأعمدة اللي اتبعتت بس. الإلزامية (category, unit, daily_dose_count, price, is_recurring) null مايمسحهاش.
      update public.zad_pharmacy_items set
        name = v_name,
        dosage = case when p_payload ? 'dosage' then nullif(btrim(p_payload ->> 'dosage'), '') else dosage end,
        category = coalesce(nullif(btrim(p_payload ->> 'category'), ''), category),
        unit = coalesce(nullif(btrim(p_payload ->> 'unit'), ''), unit),
        dose_times = case when p_payload ? 'dose_times' then nullif(btrim(p_payload ->> 'dose_times'), '') else dose_times end,
        daily_dose_count = coalesce(v_count, daily_dose_count),
        units_per_dose = case when p_payload ? 'units_per_dose' then v_upd else units_per_dose end,
        expiry_date = case when p_payload ? 'expiry_date' then nullif(p_payload ->> 'expiry_date', '') else expiry_date end,
        active_ingredient = case when p_payload ? 'active_ingredient' then nullif(btrim(p_payload ->> 'active_ingredient'), '')
                                 else active_ingredient end,
        price = coalesce(v_price, price),
        is_recurring = coalesce(v_recurring, is_recurring),
        family_member_id = case when p_payload ? 'family_member_id' then v_fm else family_member_id end,
        for_person = case when p_payload ? 'for_person' then left(nullif(btrim(p_payload ->> 'for_person'), ''), 60) else for_person end
       where id = v_id;
    else
      insert into public.zad_pharmacy_items (id, user_id, name, dosage, category, unit, dose_times, daily_dose_count, units_per_dose,
                                             expiry_date, active_ingredient, price, is_recurring, family_member_id, for_person)
      values (v_id, p_uid, v_name, nullif(btrim(p_payload ->> 'dosage'), ''),
              coalesce(nullif(btrim(p_payload ->> 'category'), ''), 'عام'), coalesce(nullif(btrim(p_payload ->> 'unit'), ''), 'قرص'),
              nullif(btrim(p_payload ->> 'dose_times'), ''), coalesce(v_count, 1), v_upd, nullif(p_payload ->> 'expiry_date', ''),
              nullif(btrim(p_payload ->> 'active_ingredient'), ''), coalesce(v_price, 0), coalesce(v_recurring, false), v_fm,
              left(nullif(btrim(p_payload ->> 'for_person'), ''), 60));
    end if;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'reason', 'item_duplicate');
  when foreign_key_violation then
    return jsonb_build_object('ok', false, 'reason', 'member_not_found');
  end;
  return jsonb_build_object('ok', true, 'row_id', v_id,
    'payload', jsonb_build_object('row_id', v_id, 'name', v_name, 'created', v_row.id is null));
end;
$fn$;
revoke all on function public.zad_intent_pharmacy_client(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

do $patch$
declare
  v_def text;
  v_new text;
  v_anchor constant text := 'if p_kind not in (''pharmacy.added'',';
begin
  v_def := pg_get_functiondef('public.zad_intent_pharmacy(uuid, text, jsonb, timestamptz)'::regprocedure);
  if position('zad_intent_pharmacy_client' in v_def) = 0 then
    if position(v_anchor in v_def) = 0 then
      raise exception 'zad_intent_pharmacy: anchor not found';
    end if;
    execute replace(v_def, v_anchor,
      'if p_kind in (''pharmacy.item_saved'', ''pharmacy.quantity_confirmed'')' || chr(10) ||
      '       or (p_kind = ''pharmacy.dose_snoozed'' and public.zad_is_minor_user(p_uid)) then' || chr(10) ||
      '    return public.zad_intent_pharmacy_client(p_uid, p_kind, p_payload, p_occurred);' || chr(10) ||
      '  end if;' || chr(10) || '  ' || v_anchor);
  end if;

  -- غلاف الموبايل (مش موجود في سلسلة تست الباب لوحده).
  if to_regprocedure('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)') is not null then
    v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
    if position('pharmacy.item_saved' in v_def) = 0 then
      v_new := replace(v_def, 'p_kind not in (',
        'p_kind not in (''pharmacy.item_saved'', ''pharmacy.quantity_confirmed'', ''pharmacy.dose_snoozed'', ');
      if position('pharmacy.item_saved' in v_new) = 0 then
        raise exception 'zad_commit_my_intent: anchor not found for the pharmacy kinds';
      end if;
      execute v_new;
    end if;
  end if;
end $patch$;

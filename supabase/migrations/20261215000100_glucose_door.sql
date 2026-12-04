-- بند ٥٠: كتابة السكر والأنسولين من الباب الوحيد (zad_commit_intent ⇒ zad_intent_health).
--   * الدفتر (zad_events) بياخد معرف الصف بس: ولا قراية ولا جرعة ولا حالة صحية بتتكتب فيه.
--   * قراية التصوير مرفوضة من غير confirmed=true. جرعة مكررة مرفوضة من غير confirm_duplicate=true.
--   * زاد مابيحسبش وحدات: كل رقم أنسولين جاي من إيد المريض.
--   * الطفل: ولي الأمر المسؤول هو اللي يفعّل ويحط الحدود ويختار مين يشوف (for_user).

create or replace function public.zad_intent_health(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $fn$
declare
  p jsonb := p_payload;
  v_owner uuid := p_uid;
  v_id uuid;
  v_set public.zad_glucose_settings%rowtype;
  v_value numeric;
  v_unit text;
  v_at timestamptz;
  v_on boolean;
  v_viewer uuid;
  v_kind text;
  v_regimen public.zad_insulin_regimens%rowtype;
  v_last timestamptz;
  v_times text[];
  v_high numeric;
  v_low numeric;
  v_cond text;
begin
  v_id := nullif(p ->> 'item_id', '')::uuid;
  v_on := coalesce((p ->> 'on')::boolean, true);

  -- إعدادات صاحب الحساب أو طفله.
  if p_kind in ('health.glucose_enabled', 'health.glucose_settings_set', 'health.viewer_set') then
    v_owner := coalesce(nullif(p ->> 'for_user', '')::uuid, p_uid);
    if v_owner = p_uid then
      if not public.zad_urgent_is_adult(p_uid) then
        return jsonb_build_object('ok', false, 'reason', 'guardian_required');
      end if;
    elsif p_uid <> all (public.zad_child_adults(v_owner)) then
      return jsonb_build_object('ok', false, 'reason', 'not_allowed');
    end if;
  end if;

  if p_kind = 'health.glucose_enabled' then
    insert into public.zad_glucose_settings (user_id, enabled) values (v_owner, v_on)
    on conflict (user_id) do update set enabled = excluded.enabled, updated_at = now();
    if not v_on then
      delete from public.zad_glucose_viewers where user_id = v_owner;
    elsif v_owner <> p_uid then
      insert into public.zad_glucose_viewers (user_id, viewer_id, alerts) values (v_owner, p_uid, true)
      on conflict (user_id, viewer_id) do update set alerts = true;
    end if;
    return jsonb_build_object('ok', true, 'row_id', v_owner, 'payload', jsonb_build_object('row_id', v_owner));
  end if;

  if p_kind = 'health.context_set' then
    if not public.zad_urgent_is_adult(p_uid) then
      return jsonb_build_object('ok', false, 'reason', 'guardian_required');
    end if;
    v_cond := p ->> 'condition';
    if v_cond is null or v_cond not in ('diabetes', 'hypertension', 'allergy', 'pregnancy') then
      return jsonb_build_object('ok', false, 'reason', 'bad_shape');
    end if;
    if v_on then
      insert into public.zad_health_context (user_id, condition, note)
      values (p_uid, v_cond, nullif(btrim(left(coalesce(p ->> 'note', ''), 120)), ''))
      on conflict (user_id, condition) do update set note = excluded.note;
    else
      delete from public.zad_health_context where user_id = p_uid and condition = v_cond;
    end if;
    return jsonb_build_object('ok', true, 'row_id', p_uid, 'payload', jsonb_build_object('row_id', p_uid));
  end if;

  select * into v_set from public.zad_glucose_settings where user_id = v_owner for update;
  if v_set.user_id is null or not v_set.enabled then
    return jsonb_build_object('ok', false, 'reason', 'glucose_off');
  end if;

  if p_kind = 'health.glucose_settings_set' then
    v_unit := coalesce(p ->> 'unit', v_set.unit);
    if v_unit is not null and v_unit not in ('mg_dl', 'mmol_l') then
      return jsonb_build_object('ok', false, 'reason', 'bad_unit');
    end if;
    -- تغيير الوحدة بيمسح الحدود: ١٨٠ mg/dL مابتتقريش ١٨٠ mmol/L.
    v_high := case when p ? 'high' then (p ->> 'high')::numeric
                   when v_unit is distinct from v_set.unit then null else v_set.high_limit end;
    v_low := case when p ? 'low' then (p ->> 'low')::numeric
                  when v_unit is distinct from v_set.unit then null else v_set.low_limit end;
    if (v_high is not null or v_low is not null) and v_unit is null then
      return jsonb_build_object('ok', false, 'reason', 'unit_required');
    end if;
    if v_high <= v_low or v_high <= 0 or v_low <= 0
       or (v_unit = 'mmol_l' and greatest(v_high, v_low) > 85) or greatest(v_high, v_low) > 1500 then
      return jsonb_build_object('ok', false, 'reason', 'bad_limits');
    end if;
    update public.zad_glucose_settings s set
      unit = v_unit, high_limit = v_high, low_limit = v_low,
      doctor_instructions = case when p ? 'doctor_instructions'
        then nullif(p ->> 'doctor_instructions', '') else s.doctor_instructions end,
      doctor_phone = case when p ? 'doctor_phone' then nullif(btrim(p ->> 'doctor_phone'), '') else s.doctor_phone end,
      emergency_phone = case when p ? 'emergency_phone' then nullif(btrim(p ->> 'emergency_phone'), '') else s.emergency_phone end,
      contact_phone = case when p ? 'contact_phone' then nullif(btrim(p ->> 'contact_phone'), '') else s.contact_phone end,
      meal_check_minutes = case when p ? 'meal_check_minutes' then (p ->> 'meal_check_minutes')::int else s.meal_check_minutes end,
      hba1c_every_months = coalesce((p ->> 'hba1c_every_months')::int, s.hba1c_every_months),
      last_hba1c_on = case when p ? 'last_hba1c_on' then (p ->> 'last_hba1c_on')::date else s.last_hba1c_on end,
      next_checkup_on = case when p ? 'next_checkup_on' then (p ->> 'next_checkup_on')::date else s.next_checkup_on end,
      sleep_in_patterns = coalesce((p ->> 'sleep_in_patterns')::boolean, s.sleep_in_patterns),
      updated_at = now()
     where s.user_id = v_owner;
    v_id := v_owner;

  elsif p_kind = 'health.viewer_set' then
    v_viewer := (p ->> 'viewer_id')::uuid;
    if not v_on then
      delete from public.zad_glucose_viewers where user_id = v_owner and viewer_id = v_viewer;
    else
      if v_viewer is null or v_viewer = v_owner or not public.zad_urgent_is_adult(v_viewer)
         or not exists (select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
                         where a.user_id = v_owner and b.user_id = v_viewer)
         or (not public.zad_urgent_is_adult(v_owner) and v_viewer <> all (public.zad_child_adults(v_owner))) then
        return jsonb_build_object('ok', false, 'reason', 'person_not_allowed');
      end if;
      insert into public.zad_glucose_viewers (user_id, viewer_id, alerts)
      values (v_owner, v_viewer, coalesce((p ->> 'alerts')::boolean, false))
      on conflict (user_id, viewer_id) do update set alerts = excluded.alerts;
    end if;
    v_id := v_viewer;

  elsif p_kind = 'health.reading_added' then
    v_value := (p ->> 'value')::numeric;
    v_unit := p ->> 'unit';
    v_at := coalesce((p ->> 'measured_at')::timestamptz, p_occurred);
    if v_set.unit is null then
      return jsonb_build_object('ok', false, 'reason', 'unit_required');
    end if;
    if v_unit is distinct from v_set.unit then
      return jsonb_build_object('ok', false, 'reason', 'unit_mismatch');
    end if;
    if v_id is null or v_value is null or v_value <= 0 or v_value > (case v_unit when 'mmol_l' then 85 else 1500 end) then
      return jsonb_build_object('ok', false, 'reason', 'bad_value');
    end if;
    if v_at > now() + interval '10 minutes' then
      return jsonb_build_object('ok', false, 'reason', 'future_time');
    end if;
    if coalesce(p ->> 'source', 'manual') = 'photo' and (p ->> 'confirmed')::boolean is not true then
      return jsonb_build_object('ok', false, 'reason', 'photo_not_confirmed');
    end if;
    if (case v_unit when 'mmol_l' then v_value < 2.2 or v_value > 25 else v_value < 40 or v_value > 450 end)
       and (p ->> 'confirm_unusual')::boolean is not true then
      return jsonb_build_object('ok', false, 'reason', 'unusual_value');
    end if;
    insert into public.zad_glucose_readings (id, user_id, value, unit, measured_at, context, source, note)
    values (v_id, v_owner, v_value, v_unit, v_at, coalesce(p ->> 'context', 'other'), coalesce(p ->> 'source', 'manual'),
            nullif(btrim(left(coalesce(p ->> 'note', ''), 200)), ''))
    on conflict (id) do nothing;

  elsif p_kind = 'health.reading_deleted' then
    delete from public.zad_glucose_readings where id = v_id and user_id = v_owner;
    if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;

  elsif p_kind = 'health.regimen_saved' then
    v_kind := p ->> 'insulin_kind';
    if v_id is null or v_kind not in ('meal', 'long') or nullif(btrim(coalesce(p ->> 'name', '')), '') is null then
      return jsonb_build_object('ok', false, 'reason', 'bad_shape');
    end if;
    select coalesce(array_agg(t), '{}') into v_times
      from jsonb_array_elements_text(coalesce(p -> 'times', '[]'::jsonb)) t where t ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$';
    insert into public.zad_insulin_regimens as g (id, user_id, insulin_kind, name, units, times, pen_opened_on, pen_valid_days)
    values (v_id, v_owner, v_kind, left(btrim(p ->> 'name'), 60), (p ->> 'units')::numeric, v_times,
            (p ->> 'pen_opened_on')::date, (p ->> 'pen_valid_days')::int)
    on conflict (id) do update set insulin_kind = excluded.insulin_kind, name = excluded.name, units = excluded.units,
      times = excluded.times, pen_opened_on = excluded.pen_opened_on, pen_valid_days = excluded.pen_valid_days,
      removed_at = null, updated_at = now()
    where g.user_id = v_owner;
    if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;

  elsif p_kind = 'health.regimen_removed' then
    update public.zad_insulin_regimens set removed_at = now(), updated_at = now() where id = v_id and user_id = v_owner;
    if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;

  elsif p_kind = 'health.dose_added' then
    if nullif(p ->> 'regimen_id', '') is not null then
      select * into v_regimen from public.zad_insulin_regimens
       where id = (p ->> 'regimen_id')::uuid and user_id = v_owner;
      if v_regimen.id is null then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
    end if;
    v_kind := coalesce(v_regimen.insulin_kind, p ->> 'insulin_kind');
    v_value := (p ->> 'units')::numeric;
    v_at := coalesce((p ->> 'taken_at')::timestamptz, p_occurred);
    if v_id is null or v_kind is null or v_kind not in ('meal', 'long') or v_value is null or v_value <= 0 or v_value > 300 then
      return jsonb_build_object('ok', false, 'reason', 'bad_shape');
    end if;
    if v_at > now() + interval '10 minutes' then
      return jsonb_build_object('ok', false, 'reason', 'future_time');
    end if;
    if (p ->> 'confirm_duplicate')::boolean is not true then
      select max(d.taken_at) into v_last from public.zad_insulin_doses d
       where d.user_id = v_owner and d.insulin_kind = v_kind and d.id <> v_id
         and abs(extract(epoch from (v_at - d.taken_at))) < (case v_kind when 'long' then 12 else 3 end) * 3600;
      if v_last is not null then
        return jsonb_build_object('ok', false, 'reason', 'duplicate_dose',
          'detail', jsonb_build_object('minutes', round(abs(extract(epoch from (v_at - v_last))) / 60)));
      end if;
    end if;
    insert into public.zad_insulin_doses (id, user_id, regimen_id, insulin_kind, units, taken_at, site)
    values (v_id, v_owner, v_regimen.id, v_kind, v_value, v_at, nullif(p ->> 'site', ''))
    on conflict (id) do nothing;

  elsif p_kind = 'health.dose_deleted' then
    delete from public.zad_insulin_doses where id = v_id and user_id = v_owner;
    if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;

  elsif p_kind = 'health.meal_logged' then
    if v_id is null then return jsonb_build_object('ok', false, 'reason', 'bad_shape'); end if;
    insert into public.zad_glucose_meals (id, user_id, eaten_at)
    values (v_id, v_owner, coalesce((p ->> 'eaten_at')::timestamptz, p_occurred))
    on conflict (id) do nothing;

  else
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', jsonb_build_object('row_id', v_id));
exception
  when invalid_text_representation or numeric_value_out_of_range or check_violation or invalid_datetime_format
       or datetime_field_overflow then
    return jsonb_build_object('ok', false, 'reason', 'bad_shape');
end $fn$;
revoke all on function public.zad_intent_health(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- الباب بيسجّل النية المرفوضة كلها: داتا الصحة ماتفضلش في سجل الرفض.
create or replace function public.zad_guard_events_strip_health()
returns trigger language plpgsql set search_path = public, pg_temp as $$
begin
  if new.kind like 'health.%' then new.intent := new.intent - 'payload'; end if;
  return new;
end $$;
drop trigger if exists zad_guard_events_strip_health on public.zad_guard_events;
create trigger zad_guard_events_strip_health before insert on public.zad_guard_events
  for each row execute function public.zad_guard_events_strip_health();

-- مجال health بيتضاف على **آخر** تعريف شغال للباب والغلاف (تعديل على النص، مش نسخة)، عشان مجال أو نوع اتضاف في
-- ميجريشن موازية مايتمسحش. أي مرساة مش موجودة = الميجريشن تقع بدل ما تعدّي ناقصة.
do $patch$
declare
  v_def text;
  v_new text;
begin
  v_def := pg_get_functiondef('public.zad_commit_intent(jsonb)'::regprocedure);
  if position('zad_intent_health' in v_def) = 0 then
    v_new := replace(v_def, 'split_part(v_kind, ''.'', 1) not in (', 'split_part(v_kind, ''.'', 1) not in (''health'', ');
    v_new := replace(v_new, 'if split_part(v_kind, ''.'', 1) = ''inventory'' then',
      'if split_part(v_kind, ''.'', 1) = ''health'' then' || chr(10) ||
      '      v_res := public.zad_intent_health(v_uid, v_kind, v_payload, v_occurred);' || chr(10) ||
      '    elsif split_part(v_kind, ''.'', 1) = ''inventory'' then');
    if position('not in (''health'', ' in v_new) = 0 or position('zad_intent_health' in v_new) = 0 then
      raise exception 'zad_commit_intent: anchor not found for the health domain';
    end if;
    execute v_new;
  end if;

  v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
  if position('health.reading_added' in v_def) = 0 then
    v_new := replace(v_def, 'p_kind not in (',
      'p_kind not in (''health.glucose_enabled'', ''health.glucose_settings_set'', ''health.viewer_set'', ' ||
      '''health.reading_added'', ''health.reading_deleted'', ''health.regimen_saved'', ''health.regimen_removed'', ' ||
      '''health.dose_added'', ''health.dose_deleted'', ''health.meal_logged'', ''health.context_set'', ');
    if position('health.reading_added' in v_new) = 0 then
      raise exception 'zad_commit_my_intent: anchor not found for the health kinds';
    end if;
    execute v_new;
  end if;
end $patch$;

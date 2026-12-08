-- v2 ١٫٣ (20261231900000): الكتّاب الباقيين كل واحد بمصدره.
\set ON_ERROR_STOP on

do $$
declare
  u constant uuid := '00000000-0000-0000-0000-0000000000f1';
  v_id uuid;
  v_old uuid;
  v jsonb;
begin
  -- السيرفر من غير مصدر: unknown.
  perform public.zad_memory_upsert(u, 'general', 'ملاحظة من السيرفر من غير مصدر', 0.5);
  assert (select source from public.zad_memory where note = 'ملاحظة من السيرفر من غير مصدر') = 'unknown';

  -- التطبيق (جلسة العميل): manual.
  perform set_config('request.jwt.claims', json_build_object('sub', u)::text, true);
  perform public.zad_memory_upsert(u, 'dismissal', 'مش مهتم بتنبيه القهوة', 0.6);
  assert (select source from public.zad_memory where note = 'مش مهتم بتنبيه القهوة') = 'manual', 'app write';
  perform set_config('request.jwt.claims', '{}', true);

  -- إجابات الأزرار من تليجرام (من غير uid): manual.
  insert into public.zad_habit_trials (id, user_id, status, kind, category, baseline_weekly, result_weekly, currency)
  values ('f2000000-0000-4000-8000-000000000001', u, 'measured', 'delivery', 'مطاعم', 200, 100, 'EGP');
  perform public.zad_habit_trial_answer_service(u, 'f2000000-0000-4000-8000-000000000001', true);
  assert (select source from public.zad_memory where user_id = u and scope = 'house_habit') = 'manual', 'habit trial';

  insert into public.zad_house_learnings (id, user_id, note) values ('f3000000-0000-4000-8000-000000000001', u, 'الجمعة أغلى يوم');
  perform public.zad_house_learning_answer_service(u, 'f3000000-0000-4000-8000-000000000001', true);
  assert (select source from public.zad_memory where user_id = u and scope = 'house_pattern') = 'manual', 'house learning';

  insert into public.agent_tasks (id, user_id, kind) values ('f4000000-0000-4000-8000-000000000001', u, 'restock_alert');
  v := public.zad_memory_record_proactive_dismissal(u, 'f4000000-0000-4000-8000-000000000001', 'timing');
  assert (v ->> 'ok')::boolean, v::text;
  assert (select source from public.zad_memory where user_id = u and scope = 'proactive_dismissal') = 'manual', 'dismissal';

  -- أغلفة العقل.
  v_id := public.zad_memory_replace_single_sourced(u, 'weekly_synthesis', 'تلخيص الأسبوع', 0.8, 'cron');
  assert (select source from public.zad_memory where id = v_id) = 'cron', 'replace_single';
  v_id := public.zad_memory_replace_single_sourced(u, 'commute_pattern', 'بيخرج تمانية', 0.7);
  assert (select source from public.zad_memory where id = v_id) = 'unknown', 'replace_single no source';

  v_old := public.zad_memory_replace_single_sourced(u, 'general', 'بيروح الجيم كل يوم', 0.7, 'manual');
  v := public.zad_memory_pause_sourced(u, v_old, now() + interval '7 days', 'مسافر أسبوع', 'model');
  assert (v ->> 'ok')::boolean, v::text;
  assert (select source from public.zad_memory where id = (v ->> 'pause_note_id')::uuid) = 'model', 'pause';
  assert (select source from public.zad_memory where id = v_old) = 'manual', 'pause changed first source';

  v := public.zad_memory_resolve_conflict_sourced(u, v_old, 'general', 'بطّل الجيم خالص', 0.6, 'model');
  assert (select source from public.zad_memory where id = (v ->> 'new_id')::uuid) = 'model', 'resolve_conflict';

  v_id := public.zad_memory_set_occasion_sourced(u, 'birthday', 'ماما', '03-15', 'عيد ميلاد ماما ١٥ مارس', 'model');
  assert (select source from public.zad_memory where id = v_id) = 'model', 'occasion';

  -- المصدر مابيتسربش.
  insert into public.zad_memory (user_id, note) values (u, 'بعد الأغلفة');
  assert (select source from public.zad_memory where note = 'بعد الأغلفة') = 'unknown', 'source leaked';
end $$;

do $$
declare
  f text;
begin
  foreach f in array array[
    'public.zad_memory_replace_single_sourced(uuid,text,text,real,text)',
    'public.zad_memory_pause_sourced(uuid,uuid,timestamptz,text,text)',
    'public.zad_memory_resolve_conflict_sourced(uuid,uuid,text,text,real,text)',
    'public.zad_memory_set_occasion_sourced(uuid,text,text,text,text,text)',
    'public.zad_memory_record_proactive_dismissal(uuid,uuid,text)',
    'public.zad_house_learning_answer_service(uuid,uuid,boolean)',
    'public.zad_habit_trial_answer_service(uuid,uuid,boolean)'
  ] loop
    assert not has_function_privilege('anon', f, 'execute'), 'anon ' || f;
    assert not has_function_privilege('authenticated', f, 'execute'), 'authenticated ' || f;
    assert has_function_privilege('service_role', f, 'execute'), 'service_role ' || f;
  end loop;
end $$;

select 'memory_source_rest: ok' as result;

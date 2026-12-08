-- v2 ١٫٣ (20261231880000): كل حقيقة ليها valid_from وvalid_until وsource وconfidence.
\set ON_ERROR_STOP on

do $$
declare
  u constant uuid := '00000000-0000-0000-0000-0000000000f1';
  r public.zad_memory%rowtype;
  v text;
  v_old jsonb;
begin
  -- القديم: مصدر unknown، والصلاحية والثقة زي ما هي.
  assert (select count(*) from public.zad_memory where user_id = u and source = 'unknown') = 2, 'old rows must be unknown';
  select * into r from public.zad_memory where id = 'f1000000-0000-4000-8000-000000000001';
  assert r.valid_from = r.created_at and r.valid_until is null and r.confidence = 0.8::real, 'old row changed';

  -- الكاتب القديم شغال زي ما هو.
  v := public.zad_memory_upsert(u, 'general', 'بيصحى الساعة ستة الصبح', 0.5);
  assert v = 'inserted', v;
  select * into r from public.zad_memory where user_id = u and note = 'بيصحى الساعة ستة الصبح';
  assert r.source = 'unknown' and r.valid_from is not null and r.confidence = 0.5::real, 'plain upsert: ' || r.source;

  -- الكاتب اللي عارف مصدره.
  v := public.zad_memory_upsert_sourced(u, 'general', 'مابياكلش السمك خالص', 'model', 0.7, null, now() + interval '3 days');
  assert v = 'inserted', v;
  select * into r from public.zad_memory where user_id = u and note = 'مابياكلش السمك خالص';
  assert r.source = 'model' and r.confidence = 0.7::real and r.valid_until is not null, 'sourced upsert: ' || r.source;

  -- المصدر مابيتسربش للكتابة اللي بعده في نفس الترانزاكشن.
  insert into public.zad_memory (user_id, note) values (u, 'ملاحظة مباشرة من غير مصدر');
  assert (select source from public.zad_memory where user_id = u and note = 'ملاحظة مباشرة من غير مصدر') = 'unknown', 'source leaked';

  -- التقوية مابتغيرش أول مصدر.
  v := public.zad_memory_upsert_sourced(u, 'general', 'مابياكلش السمك خالص', 'cron');
  assert v = 'strengthened', v;
  assert (select source from public.zad_memory where user_id = u and note = 'مابياكلش السمك خالص') = 'model', 'source overwritten';

  -- مصدر مخترع مرفوض.
  begin
    perform public.zad_memory_upsert_sourced(u, 'general', 'حاجة جديدة تماما عن الرياضة', 'guess');
    raise exception 'bad source accepted';
  exception when check_violation then null;
  end;

  -- إدراج مباشر بمصدر صريح (doseDoor).
  insert into public.zad_memory (user_id, scope, note, source) values (u, 'dismissal', 'كتم سؤال المخزن', 'manual');
  assert (select source from public.zad_memory where user_id = u and scope = 'dismissal') = 'manual';

  -- صف اتمسح قبل العمود (zad_trash.row_data من غير source) لازم يرجع.
  select to_jsonb(m) - 'source' into v_old from public.zad_memory m where id = 'f1000000-0000-4000-8000-000000000002';
  delete from public.zad_memory where id = 'f1000000-0000-4000-8000-000000000002';
  insert into public.zad_memory select * from jsonb_populate_record(null::public.zad_memory, v_old);
  select * into r from public.zad_memory where id = 'f1000000-0000-4000-8000-000000000002';
  assert r.source = 'unknown' and r.valid_until is not null, 'old trash row did not come back';

  -- تصحيح التعارض (كاتب SQL مابيعرفش المصدر) لسه شغال.
  assert (public.zad_memory_resolve_conflict(u, 'f1000000-0000-4000-8000-000000000001', 'general', 'مابقاش بيشرب شاي بالنعناع') ->> 'ok')::boolean;
  assert (select source from public.zad_memory where user_id = u and note = 'مابقاش بيشرب شاي بالنعناع') = 'unknown';
end $$;

do $$ begin
  assert not has_function_privilege('anon', 'public.zad_memory_upsert_sourced(uuid,text,text,text,real,uuid,timestamptz)', 'execute');
  assert not has_function_privilege('authenticated', 'public.zad_memory_upsert_sourced(uuid,text,text,text,real,uuid,timestamptz)', 'execute');
  assert has_function_privilege('service_role', 'public.zad_memory_upsert_sourced(uuid,text,text,text,real,uuid,timestamptz)', 'execute');
end $$;

-- النداء بدور السيرفر نفسه (security invoker).
set role service_role;
select public.zad_memory_upsert_sourced('00000000-0000-0000-0000-0000000000f1', 'general', 'بيحب القهوة التركي', 'manual');
reset role;
do $$ begin
  assert (select source from public.zad_memory where note = 'بيحب القهوة التركي') = 'manual';
end $$;

select 'memory_fact_validity: ok' as result;

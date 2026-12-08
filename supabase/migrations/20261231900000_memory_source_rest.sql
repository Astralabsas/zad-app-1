-- v2 ١٫٣ (الباقي): مصدر الحقيقة للكتّاب اللي كانوا 'unknown' بعد 20261231880000. المعنى زي ما هو: أول من سجّلها.
--
-- ١) جلسة العميل نفسه (auth.uid() موجود: التطبيق بينادي zad_memory_upsert بعد رفض تنبيه، حتى النسخ القديمة) = 'manual'.
--    السيرفر (service_role) مالوش uid، فاللي ماقالش مصدره يفضل 'unknown'. مفيش تغيير في التطبيق.
-- ٢) إجابات الأزرار (تجربة العادة، «صح» على النمط، رفض المبادرة): بتيجي من تليجرام بـservice_role، فالمصدر 'manual'
--    متكتوب في الإدراج. الأجسام منسوخة من آخر تعريف (20261027080000، 20261027013000، 20260913190000) + العمود ده بس.
-- ٣) دوال العقل (استبدال نسخة واحدة، إيقاف، حل تعارض، مناسبة): المصدر بيعرفه المنادي، فأغلفة *_sourced بنفس طريقة
--    zad_memory_upsert_sourced. الأصلية مابتتغيرش.
--
-- مفيش تعبئة للقديم. التراجع: supabase/deferred/20261231900000_memory_source_rest_rollback.sql

alter table public.zad_memory
  alter column source set default coalesce(
    nullif(current_setting('zad.memory_source', true), ''),
    case when auth.uid() is not null then 'manual' else 'unknown' end);

-- ── إجابات الأزرار ──

create or replace function public.zad_habit_trial_answer_service(p_user uuid, p_trial uuid, p_yes boolean)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $fn$
declare
  v_row public.zad_habit_trials%rowtype;
begin
  select * into v_row from public.zad_habit_trials where id = p_trial and user_id = p_user for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if v_row.status = 'proposed' then
    if p_yes then
      update public.zad_habit_trials
         set status = 'active', started_at = now(), ends_at = now() + interval '14 days'
       where id = p_trial;
      return jsonb_build_object('ok', true, 'answer', 'start', 'ends_at', now() + interval '14 days');
    end if;
    update public.zad_habit_trials set status = 'declined', decided_at = now() where id = p_trial;
    return jsonb_build_object('ok', true, 'answer', 'decline');
  end if;
  if v_row.status = 'measured' then
    if p_yes then
      update public.zad_habit_trials set status = 'kept', decided_at = now() where id = p_trial;
      insert into public.zad_memory (user_id, scope, note, confidence, evidence_count, source)
      values (p_user, 'house_habit',
              format('البيت جرّب «%s» أسبوعين وقرر يثبّتها: «%s» كانت %s في الأسبوع وبقت %s.',
                     public.zad_habit_trial_behaviour(v_row.kind), v_row.category,
                     public.zad_habit_trial_amount(v_row.kind, v_row.baseline_weekly, v_row.currency),
                     public.zad_habit_trial_amount(v_row.kind, v_row.result_weekly, v_row.currency)),
              0.9, 1, 'manual');
      return jsonb_build_object('ok', true, 'answer', 'keep');
    end if;
    update public.zad_habit_trials set status = 'dropped', decided_at = now() where id = p_trial;
    return jsonb_build_object('ok', true, 'answer', 'drop');
  end if;
  return jsonb_build_object('ok', true, 'already', true, 'status', v_row.status);
end
$fn$;

create or replace function public.zad_house_learning_answer_service(p_user uuid, p_learning uuid, p_yes boolean)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $fn$
declare
  v_row public.zad_house_learnings%rowtype;
begin
  select * into v_row from public.zad_house_learnings where id = p_learning and user_id = p_user for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if v_row.answer is not null then
    return jsonb_build_object('ok', true, 'already', true, 'answer', v_row.answer);
  end if;
  update public.zad_house_learnings
     set answer = case when p_yes then 'yes' else 'no' end, answered_at = now()
   where id = p_learning;
  if p_yes and not exists (
    select 1 from public.zad_memory m
     where m.user_id = p_user and m.scope = 'house_pattern' and m.note = v_row.note and m.superseded_by is null
  ) then
    insert into public.zad_memory (user_id, scope, note, confidence, evidence_count, source)
    values (p_user, 'house_pattern', v_row.note, 0.9, coalesce((v_row.evidence ->> 'times')::int, 1), 'manual');
  end if;
  return jsonb_build_object('ok', true, 'answer', case when p_yes then 'yes' else 'no' end);
end
$fn$;

create or replace function public.zad_memory_record_proactive_dismissal(
  p_user uuid, p_task_id uuid, p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_kind text;
  v_label text;
  v_existing_id uuid;
  v_count int;
  v_days int;
  v_until timestamptz;
  v_note text;
  v_conf real;
begin
  if p_reason is null or p_reason not in ('not_relevant', 'timing', 'wrong_data') then
    return jsonb_build_object('ok', false, 'error', 'unknown_reason');
  end if;

  select kind into v_kind from public.agent_tasks where id = p_task_id and user_id = p_user;
  if v_kind is null then
    return jsonb_build_object('ok', false, 'error', 'task_not_found');
  end if;
  if v_kind = 'reminder' then
    return jsonb_build_object('ok', false, 'error', 'not_proactive');
  end if;

  v_label := public._agent_proactive_kind_label(v_kind);

  select m.id, m.evidence_count into v_existing_id, v_count
  from public.zad_memory m
  where m.user_id = p_user and m.scope = 'proactive_dismissal' and m.subject_kind = v_kind
  order by m.last_seen desc nulls last
  limit 1;
  v_count := coalesce(v_count, 0) + 1;

  v_days := case p_reason
    when 'not_relevant' then least(180, 30 * (2 ^ least(v_count - 1, 3))::int)
    when 'timing'       then 3
    else 7
  end;
  if v_kind = 'med_followup' then
    v_days := least(v_days, 3);
  end if;
  v_until := now() + make_interval(days => v_days);

  v_note := case p_reason
    when 'not_relevant' then format('العميل مش مهتم بتنبيهات «%s» — رفضها %s مرة. متبعتهاش ومتقترحهاش قبل %s.',
                                    v_label, v_count, to_char(v_until at time zone 'utc', 'YYYY-MM-DD'))
    when 'timing'       then format('العميل كان عارف بتنبيه «%s» وقت ما اتبعت — متكرروش قبل %s.',
                                    v_label, to_char(v_until at time zone 'utc', 'YYYY-MM-DD'))
    else                     format('العميل قال إن أرقام تنبيه «%s» غلط — البيانات المصدر محتاجة مراجعة قبل ما تتبني عليها.',
                                    v_label)
  end;
  v_conf := case p_reason when 'not_relevant' then 0.6 when 'timing' then 0.4 else 0.7 end;

  if v_existing_id is not null then
    update public.zad_memory
      set note = v_note, confidence = v_conf, evidence_count = v_count,
          last_seen = now(), suppress_until = v_until, embedding = null
      where id = v_existing_id;
  else
    insert into public.zad_memory (user_id, scope, note, confidence, evidence_count, last_seen, subject_kind, suppress_until, source)
    values (p_user, 'proactive_dismissal', v_note, v_conf, v_count, now(), v_kind, v_until, 'manual');
  end if;

  return jsonb_build_object('ok', true, 'kind', v_kind, 'label', v_label, 'reason', p_reason,
                            'days', v_days, 'count', v_count, 'suppress_until', v_until);
end;
$$;

revoke all on function public.zad_habit_trial_answer_service(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.zad_habit_trial_answer_service(uuid, uuid, boolean) to service_role;
revoke all on function public.zad_house_learning_answer_service(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.zad_house_learning_answer_service(uuid, uuid, boolean) to service_role;
revoke all on function public.zad_memory_record_proactive_dismissal(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.zad_memory_record_proactive_dismissal(uuid, uuid, text) to service_role;

-- ── أغلفة دوال العقل (security invoker) ──

create or replace function public.zad_memory_replace_single_sourced(
  p_user uuid,
  p_scope text,
  p_note text,
  p_confidence real,
  p_source text default null
)
returns uuid
language plpgsql
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_out uuid;
begin
  perform set_config('zad.memory_source', coalesce(p_source, ''), true);
  v_out := public.zad_memory_replace_single(p_user, p_scope, p_note, p_confidence);
  perform set_config('zad.memory_source', '', true);
  return v_out;
end
$function$;

revoke all on function public.zad_memory_replace_single_sourced(uuid, text, text, real, text) from public, anon, authenticated;
grant execute on function public.zad_memory_replace_single_sourced(uuid, text, text, real, text) to service_role;

create or replace function public.zad_memory_pause_sourced(
  p_user uuid,
  p_note uuid,
  p_until timestamptz,
  p_reason text,
  p_source text default null
)
returns jsonb
language plpgsql
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_out jsonb;
begin
  perform set_config('zad.memory_source', coalesce(p_source, ''), true);
  v_out := public.zad_memory_pause(p_user, p_note, p_until, p_reason);
  perform set_config('zad.memory_source', '', true);
  return v_out;
end
$function$;

revoke all on function public.zad_memory_pause_sourced(uuid, uuid, timestamptz, text, text) from public, anon, authenticated;
grant execute on function public.zad_memory_pause_sourced(uuid, uuid, timestamptz, text, text) to service_role;

create or replace function public.zad_memory_resolve_conflict_sourced(
  p_user uuid,
  p_old_id uuid,
  p_scope text,
  p_note text,
  p_conf real,
  p_source text default null
)
returns jsonb
language plpgsql
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_out jsonb;
begin
  perform set_config('zad.memory_source', coalesce(p_source, ''), true);
  v_out := public.zad_memory_resolve_conflict(p_user, p_old_id, p_scope, p_note, p_conf);
  perform set_config('zad.memory_source', '', true);
  return v_out;
end
$function$;

revoke all on function public.zad_memory_resolve_conflict_sourced(uuid, uuid, text, text, real, text) from public, anon, authenticated;
grant execute on function public.zad_memory_resolve_conflict_sourced(uuid, uuid, text, text, real, text) to service_role;

create or replace function public.zad_memory_set_occasion_sourced(
  p_user uuid,
  p_occasion text,
  p_for text,
  p_md text,
  p_note text,
  p_source text default null
)
returns uuid
language plpgsql
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_out uuid;
begin
  perform set_config('zad.memory_source', coalesce(p_source, ''), true);
  v_out := public.zad_memory_set_occasion(p_user, p_occasion, p_for, p_md, p_note);
  perform set_config('zad.memory_source', '', true);
  return v_out;
end
$function$;

revoke all on function public.zad_memory_set_occasion_sourced(uuid, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.zad_memory_set_occasion_sourced(uuid, text, text, text, text, text) to service_role;

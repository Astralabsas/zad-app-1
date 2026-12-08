-- تراجع 20261231900000_memory_source_rest. بيتشغّل بالإيد بقرار المالك بس.
-- **الأول** رجّع كود zad-brain وانشره (بينادي الأغلفة *_sourced)، وإلا حفظ الإيقاف والتعارض والمناسبة والنسخة الواحدة هيفشل.
-- بيرجّع الـdefault والدوال لشكلها قبل الميجريشن. قيم source اللي اتكتبت بتفضل.
begin;
alter table public.zad_memory
  alter column source set default coalesce(nullif(current_setting('zad.memory_source', true), ''), 'unknown');
drop function if exists public.zad_memory_replace_single_sourced(uuid, text, text, real, text);
drop function if exists public.zad_memory_pause_sourced(uuid, uuid, timestamptz, text, text);
drop function if exists public.zad_memory_resolve_conflict_sourced(uuid, uuid, text, text, real, text);
drop function if exists public.zad_memory_set_occasion_sourced(uuid, text, text, text, text, text);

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
      insert into public.zad_memory (user_id, scope, note, confidence, evidence_count)
      values (p_user, 'house_habit',
              format('البيت جرّب «%s» أسبوعين وقرر يثبّتها: «%s» كانت %s في الأسبوع وبقت %s.',
                     public.zad_habit_trial_behaviour(v_row.kind), v_row.category,
                     public.zad_habit_trial_amount(v_row.kind, v_row.baseline_weekly, v_row.currency),
                     public.zad_habit_trial_amount(v_row.kind, v_row.result_weekly, v_row.currency)),
              0.9, 1);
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
    insert into public.zad_memory (user_id, scope, note, confidence, evidence_count)
    values (p_user, 'house_pattern', v_row.note, 0.9, coalesce((v_row.evidence ->> 'times')::int, 1));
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
    insert into public.zad_memory (user_id, scope, note, confidence, evidence_count, last_seen, subject_kind, suppress_until)
    values (p_user, 'proactive_dismissal', v_note, v_conf, v_count, now(), v_kind, v_until);
  end if;

  return jsonb_build_object('ok', true, 'kind', v_kind, 'label', v_label, 'reason', p_reason,
                            'days', v_days, 'count', v_count, 'suppress_until', v_until);
end;
$$;
commit;

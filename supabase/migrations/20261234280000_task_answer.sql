-- A day-plan part can be answered four ways; every answer is logged, even when the status does not change.
-- done sets done_at; cant declines (never handed on); not_yet and partial keep the status, and are logged as «said:<answer>». No table, no column.
-- Rollback: supabase/sql/rollback/20261234280000_task_answer.sql

create or replace function public.zad_day_plan_answer_service(p_user uuid, p_handoff uuid, p_answer text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype; v_status text;
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_user is null or p_handoff is null or p_answer is null or p_answer not in ('done', 'partial', 'not_yet', 'cant') then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> p_user or h.handoff_kind <> 'errand' or not coalesce(h.payload ? 'plan_key', false) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.done_at is not null then return jsonb_build_object('ok', true, 'already', true, 'status', 'done'); end if;
  if p_answer = 'cant' and h.status not in ('pending', 'delivered', 'done') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  v_status := h.status;
  if p_answer = 'done' then
    update public.zad_agent_handoffs set status = 'done', done_at = now(), delivered_at = coalesce(delivered_at, now()) where id = h.id;
    v_status := 'done';
  elsif p_answer = 'cant' then
    update public.zad_agent_handoffs set status = 'declined' where id = h.id;
    v_status := 'declined';
  end if;
  -- done and cant change the status, and the trigger logs that. not_yet and partial change nothing, so they are logged here:
  -- zad_errand_log has no answer or note column (and none is added), so to_status carries «said:<answer> <note>».
  if p_answer in ('not_yet', 'partial') then
    insert into public.zad_errand_log (handoff_id, actor, from_status, to_status)
    values (h.id, p_user, h.status, left('said:' || p_answer || coalesce(' ' || nullif(btrim(p_note), ''), ''), 200));
  end if;
  return jsonb_build_object('ok', true, 'status', v_status, 'answer', p_answer);
end;
$$;
revoke all on function public.zad_day_plan_answer_service(uuid, uuid, text, text) from public, anon, authenticated;
grant execute on function public.zad_day_plan_answer_service(uuid, uuid, text, text) to service_role;

-- The old entry point keeps working for deployed code: it is the same thing as answering done or cant.
create or replace function public.zad_day_plan_confirm_service(p_user uuid, p_handoff uuid, p_done boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_done is null then return jsonb_build_object('ok', false, 'reason', 'invalid_input'); end if;
  return public.zad_day_plan_answer_service(p_user, p_handoff, case when p_done then 'done' else 'cant' end);
end;
$$;
revoke all on function public.zad_day_plan_confirm_service(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.zad_day_plan_confirm_service(uuid, uuid, boolean) to service_role;

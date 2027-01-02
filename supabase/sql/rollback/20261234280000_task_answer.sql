-- Undo of 20261234280000_task_answer.sql: the confirm function as 20261234170000 wrote it, and no answer function.
drop function if exists public.zad_day_plan_answer_service(uuid, uuid, text, text);

create or replace function public.zad_day_plan_confirm_service(p_user uuid, p_handoff uuid, p_done boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype;
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_user is null or p_handoff is null or p_done is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> p_user or h.handoff_kind <> 'errand' or not coalesce(h.payload ? 'plan_key', false) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.done_at is not null then return jsonb_build_object('ok', true, 'already', true, 'status', 'done'); end if;
  if p_done then
    update public.zad_agent_handoffs set status = 'done', done_at = now(), delivered_at = coalesce(delivered_at, now())
     where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'done');
  end if;
  if h.status not in ('pending', 'delivered', 'done') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  update public.zad_agent_handoffs set status = 'declined' where id = h.id;
  return jsonb_build_object('ok', true, 'status', 'declined');
end;
$$;
revoke all on function public.zad_day_plan_confirm_service(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.zad_day_plan_confirm_service(uuid, uuid, boolean) to service_role;

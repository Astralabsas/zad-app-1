-- A day-plan part (errand with payload.plan_key): agreeing is not doing it. status 'done' with done_at null = agreed,
-- waiting for confirmation (the shipped app shows no buy buttons for 'done'); done_at = really done.
-- Rollback: supabase/sql/rollback/20261234170000_day_plan_confirmed.sql

create or replace function public.zad_errand_answer_impl(p_me uuid, p_handoff uuid, p_accept boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype;
begin
  if p_me is null or p_handoff is null or p_accept is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> p_me or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status not in ('pending', 'delivered') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  -- A day-plan part has nothing to buy or bring: accepting it closes it (no «bought» / «not available» buttons).
  -- done_at stays null: agreed, not yet done. Only zad_day_plan_confirm_service sets it.
  if p_accept and h.payload ? 'plan_key' then
    update public.zad_agent_handoffs set status = 'done', delivered_at = coalesce(delivered_at, now())
     where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'done');
  end if;
  if p_accept then
    update public.zad_agent_handoffs set status = 'accepted' where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'accepted');
  end if;

  update public.zad_agent_handoffs set status = 'declined' where id = h.id;
  return public.zad_errand_reroute(h, 'declined');
end;
$$;
revoke all on function public.zad_errand_answer_impl(uuid, uuid, boolean) from public, anon, authenticated;

-- The person says whether they did it. No reason is taken or stored (private), and the part never moves to anyone else.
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

-- The log says what happened: 'done' without done_at is only 'accepted', and confirming writes its own 'done' line.
create or replace function public.zad_errand_log_trg()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_old text; v_new text;
begin
  if new.handoff_kind <> 'errand' then return null; end if;
  v_new := case when new.status = 'done' and new.done_at is null then 'accepted' else new.status end;
  if tg_op = 'UPDATE' then
    v_old := case when old.status = 'done' and old.done_at is null then 'accepted' else old.status end;
  end if;
  if v_new is distinct from v_old then
    insert into public.zad_errand_log (handoff_id, actor, from_status, to_status)
    values (new.id, auth.uid(), v_old, v_new);
  end if;
  return null;
end;
$$;
revoke all on function public.zad_errand_log_trg() from public, anon, authenticated;
drop trigger if exists trg_zad_errand_log on public.zad_agent_handoffs;
create trigger trg_zad_errand_log after insert or update of status, done_at on public.zad_agent_handoffs
  for each row execute function public.zad_errand_log_trg();

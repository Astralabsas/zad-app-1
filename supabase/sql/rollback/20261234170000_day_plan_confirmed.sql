-- Undo of 20261234170000_day_plan_confirmed.sql: the bodies from 20261234050000 and the log trigger from 20261233260000.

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
  -- A day-plan part has nothing to buy or bring: accepting it finishes it (no «bought» / «not available» buttons).
  if p_accept and h.payload ? 'plan_key' then
    update public.zad_agent_handoffs set status = 'done', done_at = now(), delivered_at = coalesce(delivered_at, now())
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

create or replace function public.zad_errand_log_trg()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.handoff_kind = 'errand' and (tg_op = 'INSERT' or new.status is distinct from old.status) then
    insert into public.zad_errand_log (handoff_id, actor, from_status, to_status)
    values (new.id, auth.uid(), case when tg_op = 'UPDATE' then old.status end, new.status);
  end if;
  return null;
end;
$$;
revoke all on function public.zad_errand_log_trg() from public, anon, authenticated;
drop trigger if exists trg_zad_errand_log on public.zad_agent_handoffs;
create trigger trg_zad_errand_log after insert or update of status on public.zad_agent_handoffs
  for each row execute function public.zad_errand_log_trg();

drop function if exists public.zad_day_plan_confirm_service(uuid, uuid, boolean);

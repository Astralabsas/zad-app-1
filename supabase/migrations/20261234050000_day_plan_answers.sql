-- A day-plan part is sent as an errand with payload.plan_key. Accepting it settles it; refusing it (or silence)
-- never moves it to someone else. Both bodies are 20261233260000 plus those lines.
-- Rollback: run again the `create or replace` of zad_errand_answer_impl and zad_errand_reroute from
-- 20261233260000_errand_lifecycle.sql (no table or column changes here).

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

create or replace function public.zad_errand_reroute(h public.zad_agent_handoffs, p_status text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_chain jsonb; v_next uuid; v_next_alias text;
begin
  -- A day-plan part is that person's own schedule: a refusal or silence never hands it to another adult.
  if h.payload ? 'plan_key' then return jsonb_build_object('ok', true, 'status', p_status); end if;
  v_chain := coalesce(h.payload -> 'declined_by', '[]'::jsonb) || to_jsonb(h.to_user_id::text);
  if jsonb_array_length(v_chain) > 2 or public.zad_handoff_is_protected_domain(h.payload ->> 'domain') then
    return jsonb_build_object('ok', true, 'status', p_status);
  end if;
  select m.user_id, m.alias into v_next, v_next_alias from public.family_members m
   where m.family_id = h.family_id and m.user_id is not null and m.user_id <> h.from_user_id
     and not (v_chain ? m.user_id::text)
     and not coalesce(public.zad_handoff_is_minor(h.family_id, m.user_id), false)
   order by m.id limit 1;
  if v_next is null then return jsonb_build_object('ok', true, 'status', p_status); end if;
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, subject_person_id, handoff_kind, payload, for_user)
  values (h.family_id, h.from_user_id, v_next, h.subject_person_id, 'errand',
          h.payload || jsonb_build_object('declined_by', v_chain, 'rerouted_from', h.id), h.for_user);
  return jsonb_build_object('ok', true, 'status', p_status, 'rerouted_to', coalesce(v_next_alias, ''));
end;
$$;
revoke all on function public.zad_errand_reroute(public.zad_agent_handoffs, text) from public, anon, authenticated;

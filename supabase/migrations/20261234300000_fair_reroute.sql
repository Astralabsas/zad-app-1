-- Fair reroute: pick the next adult with the fewest confirmed errands (done_at) and completed family chores
-- in the last 7 days, matching zad-brain/familyDayFairness.ts (loadWeeklyLoad / sortByFairness); ties by m.id.
-- Body from 20261234050000_day_plan_answers.sql; only the ORDER BY changed.
-- Rollback: supabase/sql/rollback/20261234300000_fair_reroute.sql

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
   order by
     (select count(*) from public.zad_agent_handoffs x
       where x.handoff_kind = 'errand' and x.to_user_id = m.user_id
         and x.done_at is not null and x.done_at >= now() - interval '7 days')
     + (select count(*) from public.family_chores c
         where c.family_id = h.family_id and c.assigned_to = m.id
           and c.is_completed and c.completed_at is not null
           and c.completed_at >= now() - interval '7 days'),
     m.id
   limit 1;
  if v_next is null then return jsonb_build_object('ok', true, 'status', p_status); end if;
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, subject_person_id, handoff_kind, payload, for_user)
  values (h.family_id, h.from_user_id, v_next, h.subject_person_id, 'errand',
          h.payload || jsonb_build_object('declined_by', v_chain, 'rerouted_from', h.id), h.for_user);
  return jsonb_build_object('ok', true, 'status', p_status, 'rerouted_to', coalesce(v_next_alias, ''));
end;
$$;
revoke all on function public.zad_errand_reroute(public.zad_agent_handoffs, text) from public, anon, authenticated;

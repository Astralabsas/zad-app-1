-- Learned screen shows finished day plans: zad_what_i_learned gets a new key plans = the caller's own day_plan decisions with a result
-- (done_all / done_part / changed), newest 10. Re-creates the function with the exact previous body; the only change is the plans key.
-- Rollback: supabase/sql/rollback/20261234380000_learned_plan_results.sql

create or replace function public.zad_what_i_learned(p_limit int default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;
  return jsonb_build_object('ok', true,
    'pending', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'summary', p.summary, 'intent_kind', p.intent_kind,
                                'amount', p.intent_payload -> 'amount', 'confidence', p.confidence,
                                'confidence_level', public.zad_confidence_level(null, p.confidence),
                                'needs_confirmation', true, 'created_at', p.created_at) order by p.created_at desc)
                           from public.zad_learned_pending p where p.user_id = v_me and p.status = 'pending'), '[]'::jsonb),
    'log', coalesce((select jsonb_agg(s.x order by s.sq desc)
                       from (select a.seq as sq,
                                    jsonb_build_object('action_id', a.id, 'tool', a.tool_name, 'summary', a.result_summary, 'status', a.status,
                                      'undoable', a.status = 'applied', 'at', a.created_at,
                                      'confidence_level', coalesce(a.input ->> 'confidence_level',
                                        case when a.tool_name like 'trait\_%' then public.zad_confidence_level(a.input ->> 'source', null) else 'high' end)) as x
                               from public.agent_actions a
                              where a.user_id = v_me
                                and a.tool_name in ('trait_set', 'trait_reinforced', 'trait_end', 'purchase_rated', 'learned_confirmed', 'notification_share_set')
                              order by a.seq desc
                              limit greatest(1, least(coalesce(p_limit, 50), 200))) s), '[]'::jsonb),
    'plans', coalesce((select jsonb_agg(jsonb_build_object('label', d.label, 'result', d.result, 'result_value', d.result_value,
                                                           'result_at', d.result_at) order by d.result_at desc)
                         from (select d.label, d.result, d.result_value, d.result_at
                                 from public.zad_decision_log d
                                where d.user_id = v_me and d.kind = 'day_plan' and d.result is not null
                                order by d.result_at desc
                                limit 10) d), '[]'::jsonb));
end;
$fn$;
revoke all on function public.zad_what_i_learned(int) from public, anon;
grant execute on function public.zad_what_i_learned(int) to authenticated;

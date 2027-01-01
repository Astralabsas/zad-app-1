-- The result of an agreed day plan is written once, from one place: when the last part reaches a final state.
-- Final = done_at set, or status declined / expired / unavailable. A part that is «done» with no done_at is only agreed;
-- a silent part is never final, so a plan with a silent part gets no result. The decision row (kind 'day_plan', written by
-- apply, matched by outcome->>'plan_key' and the asker) gets result done_all / done_part / changed, result_value = share done (0-100).
-- Plans agreed before the decision row existed have none: nothing happens. Running twice changes nothing.
-- Rollback: supabase/sql/rollback/20261234320000_plan_result.sql

create or replace function public.zad_plan_result_write() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_total int; v_final int; v_done int; v_id uuid;
begin
  -- Two parts finishing at once: the second waits here, then counts after the first commits.
  perform pg_advisory_xact_lock(hashtextextended(new.from_user_id::text || ':' || coalesce(new.payload ->> 'plan_key', ''), 0));
  select count(*), count(*) filter (where done_at is not null or status in ('declined', 'expired', 'unavailable')),
         count(*) filter (where done_at is not null)
    into v_total, v_final, v_done
  from public.zad_agent_handoffs
  where from_user_id = new.from_user_id and handoff_kind = 'errand' and payload ->> 'plan_key' = new.payload ->> 'plan_key';
  if v_total = 0 or v_final < v_total then return null; end if;
  select id into v_id from public.zad_decision_log
  where user_id = new.from_user_id and kind = 'day_plan' and outcome ->> 'plan_key' = new.payload ->> 'plan_key'
  order by decided_at desc limit 1;
  if v_id is null then return null; end if;
  update public.zad_decision_log
     set result = case when v_done = v_total then 'done_all' when v_done > 0 then 'done_part' else 'changed' end,
         result_value = round(100.0 * v_done / v_total), result_at = coalesce(result_at, now())
   where id = v_id
     and (result is distinct from case when v_done = v_total then 'done_all' when v_done > 0 then 'done_part' else 'changed' end
          or result_value is distinct from round(100.0 * v_done / v_total));
  return null;
end;
$$;
revoke all on function public.zad_plan_result_write() from public, anon, authenticated;

drop trigger if exists zad_plan_result on public.zad_agent_handoffs;
create trigger zad_plan_result after update of status, done_at on public.zad_agent_handoffs
  for each row when (new.payload ? 'plan_key' and (new.status is distinct from old.status or new.done_at is distinct from old.done_at))
  execute function public.zad_plan_result_write();

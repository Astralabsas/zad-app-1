-- A family writing to Zad made every member's home state due again every two minutes, in the busiest minutes of the database:
-- 27 rebuilds in 40 minutes of one family's talk (28/12/2026). A home that is still being written to now waits until it has been
-- quiet for 3 minutes, and never waits once its state is 15 minutes old. One lone write is still picked up by the next run.
-- Undo: supabase/sql/rollback/20261234180000_home_state_waits_for_quiet.sql

create or replace function public.zad_home_states_due(p_version int default null, p_limit int default 10)
returns table (user_id uuid)
language sql
stable
security definer
set search_path to 'public'
as $$
  select h.user_id
    from public.zad_home_state h
   where h.computed_at is null
      or (h.dirty_at > h.computed_at
          and (h.dirty_at < now() - interval '3 minutes' or h.computed_at < now() - interval '15 minutes'))
      or (p_version is not null and h.version is distinct from p_version)
      or (h.computed_at < now() - interval '6 hours' and h.dirty_at > now() - interval '30 days')
   order by h.dirty_at desc
   limit greatest(least(coalesce(p_limit, 10), 50), 1);
$$;

revoke all on function public.zad_home_states_due(int, int) from public, anon, authenticated;
grant execute on function public.zad_home_states_due(int, int) to service_role;

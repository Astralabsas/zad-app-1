-- Undo of 20261234180000_home_state_waits_for_quiet.sql: the body from 20261025012500_home_state.sql.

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
      or h.dirty_at > h.computed_at
      or (p_version is not null and h.version is distinct from p_version)
      or (h.computed_at < now() - interval '6 hours' and h.dirty_at > now() - interval '30 days')
   order by h.dirty_at desc
   limit greatest(least(coalesce(p_limit, 10), 50), 1);
$$;

revoke all on function public.zad_home_states_due(int, int) from public, anon, authenticated;
grant execute on function public.zad_home_states_due(int, int) to service_role;

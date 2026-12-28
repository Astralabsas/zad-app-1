-- A home waits for quiet before its state is computed again (migration 20261234180000). Run after home_state_scaffold.sql.
\set ON_ERROR_STOP on

create or replace function pg_temp.due_when(p_computed interval, p_dirty interval) returns boolean language plpgsql as $$
begin
  update public.zad_home_state set computed_at = now() - p_computed, dirty_at = now() - p_dirty, version = 1;
  return exists (select 1 from public.zad_home_states_due(1, 50));
end $$;

do $$ begin
  if pg_temp.due_when('4 minutes', '1 minute') then raise exception 'FAIL: a home still being written to was computed again'; end if;
  if not pg_temp.due_when('5 minutes', '4 minutes') then raise exception 'FAIL: a home that went quiet is not due'; end if;
  if not pg_temp.due_when('16 minutes', '0 minutes') then raise exception 'FAIL: a busy home waits for ever, or a lone write waits'; end if;
  if pg_temp.due_when('1 minute', '2 minutes') then raise exception 'FAIL: a home with no change since is due'; end if;
  if not pg_temp.due_when('7 hours', '8 hours') then raise exception 'FAIL: an old state is not due'; end if;
  update public.zad_home_state set computed_at = null;
  if not exists (select 1 from public.zad_home_states_due(1, 50)) then raise exception 'FAIL: a home never computed is not due'; end if;
  if has_function_privilege('authenticated', 'public.zad_home_states_due(int, int)', 'execute') then raise exception 'FAIL: customers can list due homes'; end if;
  raise notice 'ok: home state waits for quiet';
end $$;

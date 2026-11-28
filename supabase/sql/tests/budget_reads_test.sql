-- P2.5b م٢ (ب): zad_budget_state / zad_budget_period / zad_brain_self_review بيقروا أعمدة الميزانية من zad_user_budget (20261129070000).
-- Chain: scratch_scaffold, view_rpcs_scaffold, visibility_matrix_scaffold, user_budget_split_scaffold, budget_reads_scaffold,
--   20261001130000, 20261127140000, 20261127150000, 20261128190000, 20261128260000, 20260919180000, 20260919232941,
--   20261101170000, 20261129070000, then this file.
-- The same checks run again with the select revoked in supabase/deferred/budget_columns_revoked_test.sql.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); set role authenticated; end $$;
grant execute on function pg_temp.who(uuid) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set o '''00000000-0000-0000-0000-0000000000e1'''
\set QUIET 0

-- an adult reads their own limit through the state, the period and the self review.
select pg_temp.who(:b);
select pg_temp.check((public.zad_budget_state(:b) ->> 'monthly_limit')::numeric = 3000, 'adult: zad_budget_state sees their own monthly_limit');
select pg_temp.check((select count(*) from public.zad_budget_period(now(), :b)) = 1, 'adult: zad_budget_period answers');
select pg_temp.check((public.zad_brain_self_review(:b) ->> 'velocity_checked') is not null, 'adult: zad_brain_self_review runs');

-- a guardian reads their child's budget state; the child does not.
select pg_temp.who(:a);
select pg_temp.check((public.zad_budget_state(:k) ->> 'monthly_limit')::numeric = 50, 'guardian: sees the child''s monthly_limit');
select pg_temp.who(:k);
select pg_temp.check((public.zad_budget_state(:k) ->> 'monthly_limit') is null, 'minor: zad_budget_state does not leak their own monthly_limit');
select pg_temp.check((select count(*) from public.zad_budget_period(now(), :k)) = 0, 'minor: zad_budget_period returns no cycle settings');
-- a stranger gets nothing of another family's.
select pg_temp.who(:o);
select pg_temp.check((public.zad_budget_state(:a) ->> 'monthly_limit') is null, 'stranger: no monthly_limit of another family');

-- a definer caller (cron, parent alerts) reads any user's budget whatever JWT is in the session.
reset role;
select pg_temp.check((public.zad_budget_state(:k) ->> 'monthly_limit')::numeric = 50, 'owner/service: reads any user (internal callers unaffected)');
\echo budget_reads: all checks passed

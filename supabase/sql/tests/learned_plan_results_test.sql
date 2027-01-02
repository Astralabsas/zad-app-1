-- Learned plan results (migration 20261234380000): zad_what_i_learned().plans lists only the caller's own day plans that have a result.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('b0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.as_user(p uuid) returns void language plpgsql as $$
begin
  reset role;
  perform set_config('request.jwt.claims', json_build_object('role', 'authenticated', 'sub', p)::text, false);
  set role authenticated;
end $$;
create function pg_temp.plans() returns jsonb language sql as $$ select public.zad_what_i_learned() -> 'plans' $$;

insert into auth.users (id) values (pg_temp.u(1)), (pg_temp.u(2)) on conflict do nothing;

-- caller (1): one plan with a result, one plan with no result. other (2): one plan with a result.
insert into public.zad_decision_log (user_id, label, kind, outcome, result, result_value, result_at) values
  (pg_temp.u(1), 'mine done part', 'day_plan', jsonb_build_object('plan_key', 'p1'), 'done_part', 60, now()),
  (pg_temp.u(1), 'mine no result', 'day_plan', jsonb_build_object('plan_key', 'p2'), null, null, null),
  (pg_temp.u(2), 'theirs done all', 'day_plan', jsonb_build_object('plan_key', 'p3'), 'done_all', 100, now());

select pg_temp.as_user(pg_temp.u(1));
select pg_temp.check(jsonb_array_length(pg_temp.plans()) = 1, 'caller sees exactly one plan result');
select pg_temp.check((select x ->> 'label' = 'mine done part' and x ->> 'result' = 'done_part' and (x ->> 'result_value')::int = 60
                        from jsonb_array_elements(pg_temp.plans()) x), 'caller sees their own plan result');
select pg_temp.check(not exists (select 1 from jsonb_array_elements(pg_temp.plans()) x where x ->> 'label' = 'theirs done all'),
  'another user''s result is not in plans');
select pg_temp.check(not exists (select 1 from jsonb_array_elements(pg_temp.plans()) x where x ->> 'label' = 'mine no result'),
  'a plan with no result is not listed');
reset role;
\echo learned_plan_results_test OK

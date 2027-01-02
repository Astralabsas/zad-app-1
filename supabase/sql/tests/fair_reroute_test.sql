-- Fair reroute: declined errand goes to the adult with the fewest confirmed errands (done_at in last 7 days)
-- plus completed family chores in the last 7 days; ties break by family_members.id.
-- Home 1 from errand_lifecycle_scaffold: Mom (1, b..01), Dad (2, b..02), Son (3, b..03), Kid (4, child), Gran (5, b..05).
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.m(n int) returns uuid language sql immutable as $$ select ('b0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.f(n int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.as_user(n int) returns void language sql as $$ select set_config('request.jwt.claim.sub', pg_temp.u(n)::text, false) $$;
create function pg_temp.r(j jsonb, k text) returns text language sql as $$ select j ->> k $$;

create function pg_temp.send(p_from int, p_to int, p_extra jsonb default '{}'::jsonb) returns uuid language plpgsql as $$
declare v uuid;
begin
  perform set_config('request.jwt.claim.sub', '', false);
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, handoff_kind, payload)
  values (pg_temp.f(1), pg_temp.u(p_from), pg_temp.u(p_to), 'errand',
          jsonb_build_object('domain', 'reminder', 'message', 'هات لبن') || p_extra)
  returning id into v;
  return v;
end $$;
create temp table t_h (name text primary key, id uuid);

-- 1. Unconfirmed (done_at null) and old (> 7 days) errands on Dad do not count: tie (0 vs 0) breaks by m.id -> Dad.
select set_config('request.jwt.claim.sub', '', false);
insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, handoff_kind, status, done_at, payload) values
  (pg_temp.f(1), pg_temp.u(1), pg_temp.u(2), 'errand', 'done', null, jsonb_build_object('domain', 'reminder', 'message', 'agreed only', 'plan_key', 'k0')),
  (pg_temp.f(1), pg_temp.u(1), pg_temp.u(2), 'errand', 'done', now() - interval '10 days', jsonb_build_object('domain', 'reminder', 'message', 'old errand'));
insert into t_h values ('tie', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'tie'), false), 'rerouted_to') = 'Dad',
  'equal weekly load breaks ties by m.id (Dad before Gran)');

-- 2. Dad has 2 confirmed errands in the last 7 days: Dad is skipped and the errand goes to Gran.
select set_config('request.jwt.claim.sub', '', false);
insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, handoff_kind, status, done_at, payload) values
  (pg_temp.f(1), pg_temp.u(1), pg_temp.u(2), 'errand', 'done', now() - interval '1 day', jsonb_build_object('domain', 'reminder', 'message', 'milk')),
  (pg_temp.f(1), pg_temp.u(1), pg_temp.u(2), 'errand', 'done', now() - interval '2 days', jsonb_build_object('domain', 'reminder', 'message', 'bread'));
insert into t_h values ('skip_dad', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'skip_dad'), false), 'rerouted_to') = 'Gran',
  'adult with more confirmed errands this week (Dad) is skipped in favor of Gran');

-- 3. Completed family chores in the last 7 days count too: Gran gets 3 chores (load 3 vs Dad load 2),
--    while incomplete or old chores on Dad are ignored -> skips Gran and picks Dad.
select set_config('request.jwt.claim.sub', '', false);
insert into public.family_chores (family_id, assigned_to, title, is_completed, completed_at) values
  (pg_temp.f(1), pg_temp.m(5), 'c1', true, now() - interval '1 day'),
  (pg_temp.f(1), pg_temp.m(5), 'c2', true, now() - interval '2 days'),
  (pg_temp.f(1), pg_temp.m(5), 'c3', true, now() - interval '3 days'),
  (pg_temp.f(1), pg_temp.m(2), 'open', false, now()),
  (pg_temp.f(1), pg_temp.m(2), 'old', true, now() - interval '10 days');
insert into t_h values ('skip_gran', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'skip_gran'), false), 'rerouted_to') = 'Dad',
  'completed family chores this week count toward load (Gran load 3 > Dad load 2 -> picks Dad)');

-- 4. Day-plan parts still never reroute (preserves 20261234050000 behavior).
insert into t_h values ('plan', pg_temp.send(1, 3, jsonb_build_object('plan_key', 'k1')));
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'plan'), false), 'rerouted_to') is null,
  'a day-plan part is never rerouted');
\echo 'fair_reroute_test: all checks passed'

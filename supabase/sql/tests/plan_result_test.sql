-- Plan result (migration 20261234320000): written once, when the last part is final, from the handoff trigger.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.f(n int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create temp table t_p (plan text, n int, id uuid);

-- plan: key, parts; a decision row is written unless the key starts with 'old'
create function pg_temp.mk(p_key text, p_parts int) returns void language plpgsql as $$
declare v uuid; i int;
begin
  for i in 1..p_parts loop
    insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, handoff_kind, payload)
    values (pg_temp.f(1), pg_temp.u(1), pg_temp.u(2), 'errand', jsonb_build_object('domain', 'reminder', 'message', 'x', 'plan_key', p_key))
    returning id into v;
    insert into t_p values (p_key, i, v);
  end loop;
  if p_key not like 'old%' then
    insert into public.zad_decision_log (user_id, label, kind, outcome) values (pg_temp.u(1), p_key, 'day_plan', jsonb_build_object('plan_key', p_key));
  end if;
end $$;
create function pg_temp.fin(p_key text, p_n int, how text) returns void language sql as $$
  update public.zad_agent_handoffs set status = case how when 'done' then 'done' else how end,
    done_at = case how when 'done' then now() end
  where id = (select id from t_p where plan = p_key and n = p_n) $$;
create function pg_temp.res(p_key text) returns text language sql as
  $$ select coalesce(result, 'none') || ':' || coalesce(result_value::text, '-') from public.zad_decision_log where label = p_key $$;

insert into auth.users (id) values (pg_temp.u(1)), (pg_temp.u(2)) on conflict do nothing;

select pg_temp.mk('all', 2);
select pg_temp.fin('all', 1, 'done');
select pg_temp.check(pg_temp.res('all') = 'none:-', 'one part left: no result yet');
select pg_temp.fin('all', 2, 'done');
select pg_temp.check(pg_temp.res('all') = 'done_all:100', 'all done gives done_all 100');
select pg_temp.fin('all', 2, 'done');
select pg_temp.check(pg_temp.res('all') = 'done_all:100', 'writing the same thing twice changes nothing');

select pg_temp.mk('part', 4);
select pg_temp.fin('part', n, 'done') from generate_series(1, 3) n;
select pg_temp.fin('part', 4, 'declined');
select pg_temp.check(pg_temp.res('part') = 'done_part:75', '3 of 4 done and 1 declined gives done_part 75');

select pg_temp.mk('silent', 3);
select pg_temp.fin('silent', 1, 'done');
select pg_temp.fin('silent', 2, 'declined');
select pg_temp.check(pg_temp.res('silent') = 'none:-', 'a silent part: no result');
update public.zad_agent_handoffs set status = 'done' where id = (select id from t_p where plan = 'silent' and n = 3);
select pg_temp.check(pg_temp.res('silent') = 'none:-', 'done without done_at is only agreed, not final');

select pg_temp.mk('none', 2);
select pg_temp.fin('none', 1, 'declined');
select pg_temp.fin('none', 2, 'expired');
select pg_temp.check(pg_temp.res('none') = 'changed:0', 'none done gives changed 0');

select pg_temp.mk('old', 1);
select pg_temp.fin('old', 1, 'done');
select pg_temp.check((select count(*) from public.zad_decision_log where label = 'old') = 0, 'a plan without a decision row is untouched');
\echo plan_result_test OK

-- The four answers to a day-plan part: each is logged; only done sets done_at; cant declines; the old confirm still works.
-- بيت ٢: غريب (٦). المسؤولية بتتشال من الأم في الأول عشان نثبت إنها مش من الدور.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.f(n int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.as_user(n int) returns void language sql as $$ select set_config('request.jwt.claim.sub', pg_temp.u(n)::text, false) $$;
create function pg_temp.status(h uuid) returns text language sql as $$ select status from public.zad_agent_handoffs where id = h $$;
-- اللي بيرجع بيبقى jsonb؛ بنقرا ok/status/reason.
create function pg_temp.r(j jsonb, k text) returns text language sql as $$ select j ->> k $$;


create function pg_temp.part(p_from int, p_to int) returns uuid language plpgsql as $$
declare v uuid;
begin
  perform set_config('request.jwt.claim.sub', '', false);
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, handoff_kind, payload)
  values (pg_temp.f(1), pg_temp.u(p_from), pg_temp.u(p_to), 'errand',
          jsonb_build_object('domain', 'reminder', 'message', 'day plan', 'plan_key', 'k1', 'day', '2026-12-30'))
  returning id into v;
  return v;
end $$;

create temp table t_p (name text primary key, id uuid);
create function pg_temp.log(h uuid) returns text language sql as
  $$ select string_agg(to_status, ',' order by id) from public.zad_errand_log where handoff_id = h $$;
create function pg_temp.ans(p_user int, part text, a text, n text default null) returns jsonb language sql as
  $$ select public.zad_day_plan_answer_service(pg_temp.u(p_user), (select id from t_p where name = part), a, n) $$;
create function pg_temp.done_at(part text) returns timestamptz language sql as
  $$ select done_at from public.zad_agent_handoffs where id = (select id from t_p where name = part) $$;
create function pg_temp.st(part text) returns text language sql as
  $$ select pg_temp.status((select id from t_p where name = part)) $$;

insert into t_p values ('a', pg_temp.part(1, 2)), ('b', pg_temp.part(1, 2)), ('c', pg_temp.part(1, 2)), ('d', pg_temp.part(1, 2));
select pg_temp.as_user(2);
select public.zad_errand_answer((select id from t_p where name = n), true) from unnest(array['a','b','c','d']) n;
select set_config('request.jwt.claim.sub', '', false);
select set_config('t.role', 'service_role', false);

select pg_temp.check(pg_temp.r(pg_temp.ans(3, 'a', 'not_yet'), 'reason') = 'not_found', 'another person cannot answer');
select pg_temp.check(pg_temp.r(pg_temp.ans(2, 'a', 'maybe'), 'reason') = 'invalid_input', 'an unknown answer is refused');
select pg_temp.check(pg_temp.log((select id from t_p where name = 'a')) = 'pending,accepted', 'nothing was logged by the refusals');

select pg_temp.check(pg_temp.r(pg_temp.ans(2, 'a', 'not_yet'), 'status') = 'done' and pg_temp.done_at('a') is null, 'not yet keeps the status, no done_at');
select pg_temp.check(pg_temp.log((select id from t_p where name = 'a')) = 'pending,accepted,said:not_yet', 'not yet is logged once');
select pg_temp.check(pg_temp.r(pg_temp.ans(2, 'a', 'partial', 'the bread only'), 'answer') = 'partial' and pg_temp.done_at('a') is null, 'partial keeps the status');
select pg_temp.check(pg_temp.log((select id from t_p where name = 'a')) = 'pending,accepted,said:not_yet,said:partial the bread only', 'partial is logged with its note');

select pg_temp.check(pg_temp.r(pg_temp.ans(2, 'b', 'cant'), 'status') = 'declined' and pg_temp.done_at('b') is null, 'cant declines, never done');
select pg_temp.check(pg_temp.log((select id from t_p where name = 'b')) = 'pending,accepted,declined', 'cant is logged once, not twice');
select pg_temp.check(pg_temp.r(pg_temp.ans(2, 'b', 'cant'), 'already') = 'true', 'saying it twice changes nothing');
select pg_temp.check((select count(*) from public.zad_agent_handoffs where payload ->> 'plan_key' = 'k1') = 4, 'never handed on');

select pg_temp.check(pg_temp.r(pg_temp.ans(2, 'c', 'done'), 'status') = 'done' and pg_temp.done_at('c') is not null, 'done sets done_at');
select pg_temp.check(pg_temp.log((select id from t_p where name = 'c')) = 'pending,accepted,done', 'done is logged once');
select pg_temp.check(pg_temp.r(pg_temp.ans(2, 'c', 'cant'), 'already') = 'true' and pg_temp.st('c') = 'done', 'a done part stays done');

select pg_temp.check(pg_temp.r(public.zad_day_plan_confirm_service(pg_temp.u(2), (select id from t_p where name = 'd'), false), 'status') = 'declined',
  'the old confirm(false) still declines');
select pg_temp.check(pg_temp.r(public.zad_day_plan_confirm_service(pg_temp.u(2), (select id from t_p where name = 'd'), null), 'reason') = 'invalid_input',
  'the old confirm refuses null');

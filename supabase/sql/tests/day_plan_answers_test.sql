-- A day-plan part (errand with plan_key): accept settles it, refusal and expiry never hand it on.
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

insert into t_p values ('yes', pg_temp.part(1, 2)), ('no', pg_temp.part(1, 3));
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_p where name = 'yes'), true), 'status') = 'done',
  'accepting a day-plan part settles it');
select pg_temp.check((select status = 'done' and done_at is not null from public.zad_agent_handoffs
  where id = (select id from t_p where name = 'yes')), 'the row is done with a time');
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_p where name = 'yes'), false), 'already') = 'true',
  'a second answer changes nothing');
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_p where name = 'no'), false), 'rerouted_to') is null,
  'a refused part is not handed to another adult');
select pg_temp.check(pg_temp.status((select id from t_p where name = 'no')) = 'declined', 'it stays declined');

insert into t_p values ('silent', pg_temp.part(1, 3));
select set_config('t.role', 'service_role', false);
select pg_temp.check(pg_temp.r(public.zad_errand_expire_service((select id from t_p where name = 'silent')), 'rerouted_to') is null,
  'an expired part is not handed on either');
select pg_temp.check((select count(*) from public.zad_agent_handoffs where payload ->> 'plan_key' = 'k1') = 3,
  'no copy was ever made');

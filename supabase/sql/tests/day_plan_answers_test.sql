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
  'accepting a day-plan part closes it');
select pg_temp.check((select status = 'done' and done_at is null from public.zad_agent_handoffs
  where id = (select id from t_p where name = 'yes')), 'closed, but not said to be done');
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

-- أوافق غير خلّصت: done_at هو الدليل الوحيد.
create function pg_temp.log(h uuid) returns text language sql as
  $$ select string_agg(to_status, ',' order by id) from public.zad_errand_log where handoff_id = h $$;
create function pg_temp.confirm(p_user int, part text, p_done boolean) returns jsonb language sql as
  $$ select public.zad_day_plan_confirm_service(pg_temp.u(p_user), (select id from t_p where name = part), p_done) $$;
create function pg_temp.done_at(part text) returns timestamptz language sql as
  $$ select done_at from public.zad_agent_handoffs where id = (select id from t_p where name = part) $$;

insert into t_p values ('did', pg_temp.part(1, 2)), ('quiet', pg_temp.part(1, 3)), ('didnt', pg_temp.part(1, 3));
select pg_temp.as_user(2);
select public.zad_errand_answer((select id from t_p where name = 'did'), true);
select pg_temp.as_user(3);
select public.zad_errand_answer((select id from t_p where name = 'didnt'), true);
select set_config('request.jwt.claim.sub', '', false);
select pg_temp.check(pg_temp.done_at('did') is null, 'accepting does not say it was done');
select pg_temp.check(pg_temp.log((select id from t_p where name = 'did')) = 'pending,accepted', 'accepting is logged as accepted');
select pg_temp.check(pg_temp.r(pg_temp.confirm(3, 'did', true), 'reason') = 'not_found', 'another person cannot confirm');
select pg_temp.check(pg_temp.done_at('did') is null, 'and nothing changed');
select pg_temp.check(pg_temp.r(pg_temp.confirm(2, 'did', null), 'reason') = 'invalid_input', 'a null answer is refused');
select pg_temp.check(pg_temp.r(pg_temp.confirm(2, 'did', true), 'status') = 'done', 'confirming');
select pg_temp.check(pg_temp.done_at('did') is not null, 'confirming sets done_at');
select pg_temp.check(pg_temp.log((select id from t_p where name = 'did')) = 'pending,accepted,done', 'confirming is logged as done');
select pg_temp.check(pg_temp.r(pg_temp.confirm(2, 'did', false), 'already') = 'true', 'a done part stays done');
select pg_temp.check(pg_temp.r(pg_temp.confirm(3, 'quiet', true), 'status') = 'done' and pg_temp.done_at('quiet') is not null,
  'a part nobody answered can be confirmed');
select pg_temp.check(pg_temp.r(pg_temp.confirm(3, 'didnt', false), 'status') = 'declined', 'agreed then not done is declined');
select pg_temp.check(pg_temp.done_at('didnt') is null
  and pg_temp.log((select id from t_p where name = 'didnt')) = 'pending,accepted,declined', 'logged as declined, never done');
select pg_temp.check(pg_temp.r(pg_temp.confirm(3, 'didnt', false), 'already') = 'true', 'saying no twice changes nothing');
select pg_temp.check((select count(*) from public.zad_agent_handoffs where payload ->> 'plan_key' = 'k1') = 6,
  'it was not handed to anyone else');

with e as (
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, handoff_kind, payload)
  values (pg_temp.f(1), pg_temp.u(1), pg_temp.u(2), 'errand', jsonb_build_object('domain', 'reminder', 'message', 'milk'))
  returning id)
insert into t_p select 'plain', id from e;
select pg_temp.check(pg_temp.r(pg_temp.confirm(2, 'plain', true), 'reason') = 'not_found', 'a plain errand is not confirmed here');

select set_config('t.role', 'authenticated', false);
do $$ begin
  perform public.zad_day_plan_confirm_service(pg_temp.u(2), (select id from t_p where name = 'did'), true);
  raise exception 'FAILED: an authenticated caller got in';
exception when insufficient_privilege then null;
end $$;
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_day_plan_confirm_service(uuid, uuid, boolean)', 'execute'),
  'authenticated has no execute');

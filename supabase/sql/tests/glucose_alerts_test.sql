-- E50 part 3: the fixed danger rule on the patient's limits, chosen caregivers only, no values in the notification, one
-- follow-up after 15 minutes without an acknowledgement.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.as_user(x text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('role', 'authenticated', 'sub', pg_temp.u(x))::text, false) $$;
create sequence pg_temp.n;
create function pg_temp.door(x text, p_kind text, p_payload jsonb) returns text language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.as_user(x);
  r := public.zad_commit_my_intent(p_kind, 'ga:' || nextval('pg_temp.n'), p_payload);
  return case when (r ->> 'ok')::boolean then 'ok' else r ->> 'reason' end;
end $$;
create function pg_temp.read(x text, v numeric, ago interval default '0') returns text language sql as $$
  select pg_temp.door(x, 'health.reading_added', jsonb_build_object('item_id', gen_random_uuid(), 'value', v, 'unit', 'mg_dl',
    'measured_at', now() - ago, 'confirm_unusual', true)) $$;
create function pg_temp.moments(m text) returns bigint language sql as $$
  select count(*) from public.zad_voice_moments where moment = m $$;

select pg_temp.check(public.zad_glucose_danger(60, 'mg_dl', 'mg_dl', null, null) is null, 'no limits, no danger');
select pg_temp.check(public.zad_glucose_danger(70, 'mg_dl', 'mg_dl', 70, 250) = 'low', 'low inclusive');
select pg_temp.check(public.zad_glucose_danger(250, 'mg_dl', 'mg_dl', 70, 250) = 'high', 'high inclusive');
select pg_temp.check(public.zad_glucose_danger(120, 'mg_dl', 'mg_dl', 70, 250) is null, 'inside');
select pg_temp.check(public.zad_glucose_danger(3, 'mmol_l', 'mg_dl', 70, 250) = 'low', 'converted');

-- a1 patient, a2 spouse (caregiver), a3 chosen second caregiver, a5 sees without alerts, a6 not chosen.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','a2','a3','a5','a6']) x;
insert into public.zad_users (id) select pg_temp.u(x) from unnest(array['a1','a2','a3','a5','a6']) x;
insert into public.family_groups (id) values ('f0000000-0000-0000-0000-000000000001');
insert into public.family_members (family_id, user_id, role, member_kind, alias)
select 'f0000000-0000-0000-0000-000000000001', pg_temp.u(x), 'member', k, 'n-' || x
  from (values ('a1', null), ('a2', 'spouse'), ('a3', null), ('a5', null), ('a6', null)) v(x, k);

select pg_temp.door('a1', 'health.glucose_enabled', '{"on":true}');
select pg_temp.door('a1', 'health.glucose_settings_set', '{"unit":"mg_dl"}');
select pg_temp.door('a1', 'health.viewer_set', jsonb_build_object('viewer_id', pg_temp.u('a2'), 'alerts', true));
select pg_temp.door('a1', 'health.viewer_set', jsonb_build_object('viewer_id', pg_temp.u('a3'), 'alerts', true));
select pg_temp.door('a1', 'health.viewer_set', jsonb_build_object('viewer_id', pg_temp.u('a5'), 'alerts', false));

select pg_temp.check(pg_temp.read('a1', 40) = 'ok', 'saved without limits');
select pg_temp.check((select count(*) from public.zad_glucose_alerts) = 0, 'no limits: nothing raised');

select pg_temp.door('a1', 'health.glucose_settings_set', '{"low":70,"high":250}');
select pg_temp.read('a1', 120);
select pg_temp.read('a1', 50, interval '5 hours');
select pg_temp.check((select count(*) from public.zad_glucose_alerts) = 0, 'normal or old: nothing raised');
select pg_temp.read('a1', 55);
select pg_temp.read('a1', 54);
select pg_temp.check((select count(*) from public.zad_glucose_alerts where kind = 'low') = 1, 'one open alert');
select pg_temp.check(pg_temp.moments('urgent_glucose_check') = 2, 'the two chosen caregivers');
select pg_temp.check(not exists (select 1 from public.zad_voice_moments where user_id in (pg_temp.u('a5'), pg_temp.u('a6'), pg_temp.u('a1'))),
  'nobody else');
select pg_temp.check(not exists (select 1 from public.zad_voice_moments where facts::text ~ '"(value|unit|kind)"'), 'no health values');
select pg_temp.check((select public.zad_glucose_still_relevant(user_id, facts) from public.zad_voice_moments
                       where user_id = pg_temp.u('a2')), 'still relevant');

select pg_temp.check(public.zad_enqueue_glucose_unacked() = 0, 'not before 15 minutes');
update public.zad_glucose_alerts set created_at = now() - interval '16 minutes';
select pg_temp.check(public.zad_enqueue_glucose_unacked() = 1, 'follow-up');
select pg_temp.check(public.zad_enqueue_glucose_unacked() = 0, 'once');
select pg_temp.check((select user_id from public.zad_voice_moments where moment = 'urgent_glucose_unacked') = pg_temp.u('a3'),
  'the second chosen caregiver');

select pg_temp.as_user('a6');
select pg_temp.check(not (public.zad_glucose_alert_ack((select id from public.zad_glucose_alerts)) ->> 'ok')::boolean, 'stranger cannot ack');
select pg_temp.as_user('a2');
select pg_temp.check(jsonb_array_length(public.zad_glucose_open_alerts()) = 1, 'caregiver sees it');
select pg_temp.check((public.zad_glucose_alert_ack((select id from public.zad_glucose_alerts)) ->> 'ok')::boolean, 'ack');
select pg_temp.check((select not public.zad_glucose_still_relevant(user_id, facts) from public.zad_voice_moments
                       where user_id = pg_temp.u('a3') limit 1), 'acked: nothing more is sent');

-- Consent withdrawn: no alert goes out.
delete from public.zad_glucose_alerts;
delete from public.zad_voice_moments;
select pg_temp.door('a1', 'health.viewer_set', jsonb_build_object('viewer_id', pg_temp.u('a2'), 'on', false));
select pg_temp.door('a1', 'health.viewer_set', jsonb_build_object('viewer_id', pg_temp.u('a3'), 'on', false));
select pg_temp.read('a1', 55);
select pg_temp.check(pg_temp.moments('urgent_glucose_check') = 0, 'no consent, no notification');

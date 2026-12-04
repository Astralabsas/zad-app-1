-- E50 part 2: the door. Off by default, photo needs confirmation, duplicate dose needs confirmation, no health values in the
-- ledger or the refusal log, child managed by the guardian.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('c0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.as_user(x text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('role', 'authenticated', 'sub', pg_temp.u(x))::text, false) $$;
create sequence pg_temp.n;
create function pg_temp.door(x text, p_kind text, p_payload jsonb default '{}') returns text language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.as_user(x);
  r := public.zad_commit_my_intent(p_kind, 'gl:' || nextval('pg_temp.n'), p_payload);
  return case when (r ->> 'ok')::boolean then 'ok' else r ->> 'reason' end;
end $$;
create function pg_temp.reading(x text, n int, v numeric, extra jsonb default '{}') returns text language sql as $$
  select pg_temp.door(x, 'health.reading_added',
    jsonb_build_object('item_id', pg_temp.id(n), 'value', v, 'unit', 'mg_dl') || extra) $$;
create function pg_temp.dose(x text, n int, k text, extra jsonb default '{}') returns text language sql as $$
  select pg_temp.door(x, 'health.dose_added',
    jsonb_build_object('item_id', pg_temp.id(n), 'insulin_kind', k, 'units', 4) || extra) $$;

-- a1 patient, a2 spouse (guardian of a4), a3 adult, a4 child.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','a2','a3','a4','b1']) x;
insert into public.zad_users (id) select pg_temp.u(x) from unnest(array['a1','a2','a3','a4','b1']) x;
insert into public.family_groups (id) values ('f0000000-0000-0000-0000-000000000001');
insert into public.family_members (family_id, user_id, role, member_kind)
select 'f0000000-0000-0000-0000-000000000001', pg_temp.u(x), r, k
  from (values ('a1','admin',null), ('a2','member','spouse'), ('a3','member',null), ('a4','child','child')) v(x, r, k);

select pg_temp.check(pg_temp.reading('a1', 1, 120) = 'glucose_off', 'off by default');
select pg_temp.check(pg_temp.door('a1', 'health.glucose_enabled', '{"on":true}') = 'ok', 'enable');
select pg_temp.check(pg_temp.reading('a1', 1, 120) = 'unit_required', 'unit chosen first');
select pg_temp.check(pg_temp.door('a1', 'health.glucose_settings_set', '{"unit":"mg_dl","high":250,"low":70}') = 'ok', 'limits');
select pg_temp.check(pg_temp.reading('a1', 1, 120) = 'ok', 'manual reading');
select pg_temp.check(pg_temp.reading('a1', 2, 120, '{"source":"photo"}') = 'photo_not_confirmed', 'photo unconfirmed refused');
select pg_temp.check(not exists (select 1 from public.zad_glucose_readings where id = pg_temp.id(2)), 'nothing saved');
select pg_temp.check(pg_temp.reading('a1', 2, 120, '{"source":"photo","confirmed":true}') = 'ok', 'confirmed photo');
select pg_temp.check(pg_temp.reading('a1', 3, 600) = 'unusual_value', 'out of plausible range asks');
select pg_temp.check(pg_temp.reading('a1', 3, 600, '{"confirm_unusual":true}') = 'ok', 'confirmed unusual');
select pg_temp.check(pg_temp.reading('a1', 4, 7, '{"unit":"mmol_l"}') = 'unit_mismatch', 'unit mismatch');

select pg_temp.check(pg_temp.dose('a1', 10, 'meal') = 'ok', 'dose');
select pg_temp.check(pg_temp.dose('a1', 11, 'meal') = 'duplicate_dose', 'duplicate warned');
select pg_temp.check(pg_temp.dose('a1', 11, 'meal', '{"confirm_duplicate":true}') = 'ok', 'duplicate confirmed');
select pg_temp.check(pg_temp.dose('a1', 12, 'long', '{"site":"thigh_left"}') = 'ok', 'other kind with site');
select pg_temp.check(pg_temp.door('a1', 'health.dose_added', jsonb_build_object('item_id', pg_temp.id(13), 'insulin_kind', 'long'))
  = 'bad_shape', 'units never filled in by zad');
select pg_temp.check(pg_temp.door('a1', 'health.regimen_saved', jsonb_build_object('item_id', pg_temp.id(20),
  'insulin_kind', 'long', 'name', 'x', 'units', 10, 'times', '["22:00","bad"]'::jsonb,
  'pen_opened_on', '2026-01-01', 'pen_valid_days', 28)) = 'ok', 'regimen with pen');
select pg_temp.check((select times = array['22:00'] and pen_valid_days = 28 from public.zad_insulin_regimens), 'regimen row');

select pg_temp.check((select count(*) from public.zad_events where kind like 'health.%') > 5, 'events recorded');
select pg_temp.check(not exists (select 1 from public.zad_events where kind like 'health.%' and payload - 'row_id' <> '{}'::jsonb),
  'no health values in the ledger');
select pg_temp.check(not exists (select 1 from public.zad_guard_events where kind like 'health.%' and intent ? 'payload'),
  'no health values in the refusal log');

select pg_temp.check(pg_temp.door('a1', 'health.glucose_settings_set', '{"unit":"mmol_l"}') = 'ok', 'unit change');
select pg_temp.check((select high_limit is null and low_limit is null from public.zad_glucose_settings), 'limits cleared');

-- Another account cannot touch the patient's rows.
select pg_temp.door('a3', 'health.glucose_enabled', '{"on":true}');
select pg_temp.check(pg_temp.door('a3', 'health.reading_deleted', jsonb_build_object('item_id', pg_temp.id(1))) = 'not_found', 'not mine');
select pg_temp.check(pg_temp.door('a3', 'health.glucose_settings_set',
  jsonb_build_object('for_user', pg_temp.u('a1'), 'unit', 'mg_dl')) = 'not_allowed', 'no settings for another adult');

-- Child: cannot enable himself; the guardian enables and sees.
select pg_temp.check(pg_temp.door('a4', 'health.glucose_enabled', '{"on":true}') = 'guardian_required', 'child cannot enable');
select pg_temp.check(pg_temp.door('a2', 'health.glucose_enabled',
  jsonb_build_object('for_user', pg_temp.u('a4'), 'on', true)) = 'ok', 'guardian enables');
select pg_temp.check(exists (select 1 from public.zad_glucose_viewers where user_id = pg_temp.u('a4') and viewer_id = pg_temp.u('a2') and alerts),
  'guardian sees');
select pg_temp.check(pg_temp.door('a4', 'health.viewer_set',
  jsonb_build_object('viewer_id', pg_temp.u('a2'), 'on', false)) = 'guardian_required', 'child cannot revoke');
select pg_temp.check(pg_temp.door('a1', 'health.viewer_set',
  jsonb_build_object('viewer_id', pg_temp.u('b1'), 'on', true)) = 'person_not_allowed', 'stranger cannot be a viewer');
select pg_temp.check(pg_temp.door('a1', 'health.viewer_set',
  jsonb_build_object('viewer_id', pg_temp.u('a2'), 'on', true, 'alerts', true)) = 'ok', 'named viewer');
select pg_temp.check(pg_temp.door('a1', 'health.glucose_enabled', '{"on":false}') = 'ok', 'off');
select pg_temp.check(not exists (select 1 from public.zad_glucose_viewers where user_id = pg_temp.u('a1')), 'off removes viewers');

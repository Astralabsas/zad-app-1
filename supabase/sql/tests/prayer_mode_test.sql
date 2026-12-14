-- 4.20 أ: prayer.mode_set من الباب. بعد سلسلة modes_door (…20261232100000) + 20261232150000. Scratch بس.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.ci(j text) returns jsonb language sql as $$ select zad_commit_intent(j::jsonb) $$;
select pg_temp.check((select prayer_mode is null from zad_users where id = '11111111-1111-1111-1111-111111111111'), 'not asked by default');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"prayer.mode_set","client_event_id":"p1","payload":{"on":true}}') ->> 'ok')::boolean, 'on');
select pg_temp.check((select prayer_mode from zad_users where id = '11111111-1111-1111-1111-111111111111'), 'stored true');
select pg_temp.check((select prayer_mode is null from zad_users where id = '22222222-2222-2222-2222-222222222222'), 'neighbour untouched');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"prayer.mode_set","client_event_id":"p2","payload":{"on":"yes"}}') ->> 'reason') = 'on_invalid', 'non-boolean refused');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"prayer.mode_set","client_event_id":"p3","payload":{}}') ->> 'reason') = 'on_invalid', 'missing refused');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"prayer.mode_set","client_event_id":"p4","payload":{"on":false}}') ->> 'ok')::boolean, 'off');
select pg_temp.check((select prayer_mode is false from zad_users where id = '11111111-1111-1111-1111-111111111111'), 'stored false');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"prayer.mode_set","client_event_id":"p5","payload":{"on":null}}') ->> 'ok')::boolean, 'clear');
select pg_temp.check((select prayer_mode is null from zad_users where id = '11111111-1111-1111-1111-111111111111'), 'cleared');
set role service_role;
do $$ begin
  perform zad_intent_prayer('11111111-1111-1111-1111-111111111111', 'prayer.mode_set', '{}'::jsonb, now());
  raise exception 'FAILED: service_role can call zad_intent_prayer';
exception when insufficient_privilege then null;
end $$;
reset role;
select 'prayer_mode: all checks passed';

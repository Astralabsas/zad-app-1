-- 20261233180000: the rest-time consent is off until the owner of the account turns it on, through the settings door.
\set ON_ERROR_STOP on
create or replace function pg_temp.ok(p boolean, m text) returns void language plpgsql as $$
begin if p is not true then raise exception 'FAILED: %', m; end if; end $$;
-- The scratch database has no such column; production does (20261108150000).
alter table public.zad_users add column if not exists pet_calls_enabled boolean not null default true;
\set u '''00000000-0000-0000-0000-0000000000b1'''
select pg_temp.ok((select not share_rest_times from public.zad_users where id = :u), 'off by default');
select pg_temp.ok((public.zad_intent_settings(:u, 'settings.app_flag_set', '{"setting":"share_rest","on":true}', now()) ->> 'ok')::boolean, 'the door accepts it');
select pg_temp.ok((select share_rest_times from public.zad_users where id = :u), 'on');
select pg_temp.ok((select count(*) from public.zad_users where share_rest_times) = 1, 'only for that account');
select public.zad_intent_settings(:u, 'settings.app_flag_set', '{"setting":"share_rest","on":false}', now());
select pg_temp.ok((select not share_rest_times from public.zad_users where id = :u), 'and off again');
select public.zad_intent_settings(:u, 'settings.app_flag_set', '{"setting":"pet_calls","on":false}', now());
select pg_temp.ok((select not pet_calls_enabled and not share_rest_times from public.zad_users where id = :u), 'the other settings still work');
select pg_temp.ok(public.zad_intent_settings(:u, 'settings.app_flag_set', '{"setting":"nope","on":true}', now()) ->> 'reason' = 'setting_unknown', 'unknown is refused');

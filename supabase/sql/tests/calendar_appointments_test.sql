-- L3. After the appointments chain (see appointments_buttons_test) + 20261233600000.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('77777777-7777-7777-7777-777777777777');
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"77777777-7777-7777-7777-777777777777"}', false);

select pg_temp.check((public.zad_commit_my_intent('appointment.added', 'cal:1',
  '{"item_id":"cccccccc-0000-4000-8000-000000000001","title":"Dentist","kind":"personal","starts_at":"2026-12-25T10:00:00Z","source":"calendar","remind_minutes_before":30}') ->> 'ok')::boolean, 'calendar source accepted');
select pg_temp.check((select source = 'calendar' from public.zad_appointments where id = 'cccccccc-0000-4000-8000-000000000001'), 'row has source calendar');
select pg_temp.check(public.zad_commit_my_intent('appointment.added', 'cal:2',
  '{"title":"Dentist","starts_at":"2026-12-25T10:00:00Z","source":"gcal"}') ->> 'reason' = 'source_invalid', 'unknown source still refused');
select 'calendar_appointments_test ok';

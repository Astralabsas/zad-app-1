-- E33 7.8: the context stamp. Friday 2027-01-08 12:00 UTC = 14:00 Cairo, 16:00 Dubai.
\set ON_ERROR_STOP on
insert into public.zad_users values
  ('00000000-0000-0000-0000-000000000001', 'EG', null, 30.04, 31.23, now()),
  ('00000000-0000-0000-0000-000000000002', 'EG', 'AE', 30.04, 31.23, now()),
  ('00000000-0000-0000-0000-000000000003', 'EG', null, 30.04, 31.23, now() - interval '31 days');
insert into public.zad_weather_cache values
  ('30.00,31.20', '[{"date":"2027-01-08","max":19,"min":9,"rain_mm":0,"label":"x"}]');
insert into public.zad_events (user_id, occurred_at)
select id, '2027-01-08 12:00:00+00' from public.zad_users;
insert into public.zad_events (user_id, occurred_at)
values ('00000000-0000-0000-0000-000000000009', now());

do $$
declare c jsonb;
begin
  select context into c from public.zad_events where user_id = '00000000-0000-0000-0000-000000000001';
  assert c = '{"dow":5,"hour":14,"weekend":true,"travelling":false,"weather":{"max":19,"min":9,"rain_mm":0}}'::jsonb,
    'home: ' || c::text;
  select context into c from public.zad_events where user_id = '00000000-0000-0000-0000-000000000002';
  assert c = '{"dow":5,"hour":16,"weekend":false,"travelling":true}'::jsonb, 'travelling in AE: ' || c::text;
  select context into c from public.zad_events where user_id = '00000000-0000-0000-0000-000000000003';
  assert not c ? 'weather', 'stale point must give no weather: ' || c::text;
  assert (select context is null from public.zad_events where user_id = '00000000-0000-0000-0000-000000000009'),
    'unknown account: no stamp, write still succeeds';
end $$;

-- A broken stamp must never fail the write.
drop table public.zad_weather_cache;
insert into public.zad_events (user_id, occurred_at) values ('00000000-0000-0000-0000-000000000001', now());
do $$ begin
  assert (select count(*) = 5 from public.zad_events), 'the event is recorded when the stamp fails';
end $$;

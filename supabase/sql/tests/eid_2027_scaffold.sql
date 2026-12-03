-- seasonal_event_windows with the 2027 rows as 20260722070000 seeded them (that migration needs zad_transactions,
-- so it cannot run whole on a scratch database). Scratch only.
\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create table public.seasonal_event_windows (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null,
  year integer not null,
  start_date timestamptz not null,
  end_date timestamptz not null,
  unique (event_id, year)
);

insert into public.seasonal_event_windows (event_id, year, start_date, end_date) values
  ('00000000-0000-0000-0000-000000000001', 2027, '2027-02-08', '2027-03-09'),
  ('00000000-0000-0000-0000-000000000002', 2027, '2027-03-10', '2027-03-12'),
  ('00000000-0000-0000-0000-000000000003', 2027, '2027-05-17', '2027-05-20'),
  ('00000000-0000-0000-0000-000000000004', 2027, '2027-08-15', '2027-09-05');

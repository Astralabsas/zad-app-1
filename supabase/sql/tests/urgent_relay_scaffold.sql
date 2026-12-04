-- E31-د: after the sos_unacked chain. Sleep columns, the two activity tables, a copy of _zad_quiet_hour_at
-- (20261011281730; parity with shared.ts is scanCards_test.ts), and a market time zone taken straight from `country`
-- so a test can put anyone at 3 a.m. or 2 p.m. whatever the clock says. Never against live.
\set ON_ERROR_STOP on
alter table public.zad_users add column if not exists sleep_bed time, add column if not exists sleep_wake time;
create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select coalesce(p_country, 'UTC') $$;
create table public.zad_product_events (id bigserial primary key, user_id uuid not null, name text not null, at timestamptz not null default now());
create table public.zad_chat_turns (id bigserial primary key, user_id uuid not null, role text not null, created_at timestamptz not null default now());
create or replace function public._zad_quiet_hour_at(p_bed time, p_wake time, p_local_hour int)
returns boolean language sql immutable set search_path to 'public' as $fn$
  select case when w.s > w.e then p_local_hour >= w.s or p_local_hour < w.e
              else p_local_hour >= w.s and p_local_hour < w.e end
  from (
    select case when v.ok then extract(hour from p_bed)::int else 23 end as s,
           case when v.ok then extract(hour from p_wake)::int + case when extract(minute from p_wake) > 0 then 1 else 0 end
                else 7 end as e
    from (select p_bed is not null and p_wake is not null
                 and (extract(hour from p_bed) >= 20 or extract(hour from p_bed) <= 3)
                 and extract(hour from p_wake) between 4 and 12 as ok) v
  ) w;
$fn$;

-- zad_shein_picks_for's fallback offer is filtered by country (20261201030000). Scratch only:
--   scratch_scaffold.sql ; 20261112090000 ; 20261129155000 ; 20261129160000 ; 20261129170000 ; 20261201030000 ; this
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

alter table public.zad_users add column if not exists country text;
create table if not exists public.zad_home_state (
  user_id uuid primary key, state jsonb not null default '{}'::jsonb);

begin;
do $$
declare
  eg uuid := gen_random_uuid(); sa uuid := gen_random_uuid(); nul uuid := gen_random_uuid();
  S constant text := 'https://onelink.shein.com/60/saonly';
  A constant text := 'https://onelink.shein.com/60/allall';
  E constant text := 'https://onelink.shein.com/60/egonly';
begin
  assert not has_function_privilege('authenticated', 'public.zad_shein_picks_for(uuid,int)', 'execute'), 'customers can pick for anyone';
  assert has_function_privilege('service_role', 'public.zad_shein_picks_for(uuid,int)', 'execute'), 'service cannot pick';
  insert into public.zad_users (id, country) values (eg, 'EG'), (sa, 'SA'), (nul, null);
  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries)
    values ('السعودية', S, '4559428113', array['SA']);

  -- another country's offer is not a fallback: nothing to earn on for EG, nothing shown
  assert public.zad_shein_picks_for(eg, 8) -> 'items' = '[]'::jsonb, 'eg got the sa link: ' || public.zad_shein_picks_for(eg, 8)::text;
  assert public.zad_shein_picks_for(nul, 8) -> 'items' = '[]'::jsonb, 'unknown country got the sa link';
  assert public.zad_shein_picks_for(sa, 8) #>> '{items,0,web_url}' = S, 'sa takes its own';

  -- ALL serves everyone else; the customer's country still wins, even when older
  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries, created_at)
    values ('عالمي', A, '4559428113', array['ALL'], now() + interval '1 hour');
  assert public.zad_shein_picks_for(eg, 8) #>> '{items,0,web_url}' = A, 'eg takes ALL';
  assert public.zad_shein_picks_for(nul, 8) #>> '{items,0,web_url}' = A, 'unknown takes ALL';
  assert public.zad_shein_picks_for(sa, 8) #>> '{items,0,web_url}' = S, 'sa over a newer ALL';
  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries, created_at)
    values ('مصر', E, '4559428113', array['EG'], now() - interval '1 hour');
  assert public.zad_shein_picks_for(eg, 8) #>> '{items,0,web_url}' = E, 'eg takes eg';
end $$;
rollback;
\echo shein_fallback_country_test: all checks passed

-- ٧٫٨: after the urgent_relay chain. A stand-in for zad_glucose_caregivers (20261215000200). Never against live.
\set ON_ERROR_STOP on
create table public.test_chosen (patient uuid not null, viewer uuid not null, n int not null);
create or replace function public.zad_glucose_caregivers(p_owner uuid)
returns uuid[] language sql stable security definer set search_path = public, pg_temp as $$
  select array(select viewer from public.test_chosen where patient = p_owner order by n) $$;

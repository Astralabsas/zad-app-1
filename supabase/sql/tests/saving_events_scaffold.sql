-- Scratch shape for saving_events_test.sql: the currency column and the two money helpers from 20261231992000 (that migration
-- touches dozens of tables the debts chain lacks). Never against live.
\set ON_ERROR_STOP on
alter table public.zad_users add column if not exists currency text;
create or replace function public.zad_money_decimals(p_currency text)
returns int language sql immutable as $$
  select case when upper(btrim(coalesce(p_currency, ''))) in ('KWD','BHD','OMR','JOD','TND','IQD','LYD') then 3 else 2 end
$$;
create or replace function public.zad_round_money(p_uid uuid, p_x numeric)
returns numeric language sql stable set search_path = public as $$
  select round(p_x, public.zad_money_decimals((select u.currency from public.zad_users u where u.id = p_uid)))
$$;

-- 20261203140000: «هيخلص إمتى؟» quotes a cheapest price only when three homes reported the item.
-- Same chain as crowd_exclusions_test (every later redefinition of the function included), then the migration.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create or replace function pg_temp.u(n int) returns uuid language sql as
  $$ select ('00000000-0000-0000-0000-0000000000d' || n)::uuid $$;
create or replace function pg_temp.note() returns text language sql as
  $$ select task_description from public.agent_tasks where kind = 'predicted_shortage'
       and user_id = '00000000-0000-0000-0000-0000000000d6' $$;

begin;
insert into auth.users select pg_temp.u(n) from generate_series(1, 6) n;
insert into public.zad_users (id, currency, country) select pg_temp.u(n), 'SAR', 'SA' from generate_series(1, 6) n;
-- d1 and d2 are one family: one home.
insert into public.family_groups (id) values ('00000000-0000-0000-0000-00000000fd01');
insert into public.family_members (family_id, user_id)
  values ('00000000-0000-0000-0000-00000000fd01', pg_temp.u(1)), ('00000000-0000-0000-0000-00000000fd01', pg_temp.u(2));
insert into public.zad_inventory (user_id, item_name, quantity, low_stock_threshold) values (pg_temp.u(6), 'لبن', 3, 1);
insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values (pg_temp.u(6), 'لبن', 1.5, true);

-- two homes (three reporters): no price is quoted
insert into public.price_index (item_name, price, currency, user_id, source, store_name) values
  ('لبن', 7, 'SAR', pg_temp.u(1), 'crowdsource', 'محل الأول'),
  ('لبن', 8, 'SAR', pg_temp.u(2), 'crowdsource', 'محل التاني'),
  ('لبن', 9, 'SAR', pg_temp.u(3), 'crowdsource', 'محل التالت');
select public._agent_predicted_shortage_for_user(pg_temp.u(6));
do $$ begin
  assert pg_temp.note() like '%«لبن»%', 'the shortage itself is still told';
  assert pg_temp.note() not like '%أرخص سعر%' and pg_temp.note() not like '%محل الأول%',
    'a price quoted from two homes: ' || pg_temp.note();
end $$;

-- a third home: the cheapest is quoted
delete from public.agent_tasks;
insert into public.price_index (item_name, price, currency, user_id, source, store_name)
  values ('لبن', 10, 'SAR', pg_temp.u(4), 'crowdsource', 'محل الرابع');
select public._agent_predicted_shortage_for_user(pg_temp.u(6));
do $$ begin
  assert pg_temp.note() like '%أرخص سعر متسجّل 7.00 SAR في «محل الأول»%', pg_temp.note();
end $$;

-- an opted-out home does not count towards the three
delete from public.agent_tasks;
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(4));
select public._agent_predicted_shortage_for_user(pg_temp.u(6));
do $$ begin
  assert pg_temp.note() not like '%أرخص سعر%', 'an opted-out home counted: ' || pg_temp.note();
end $$;

-- 20261203160000: the home's pantry counts, a rough rate is enough, and the home's list excludes it.
delete from public.agent_tasks;
insert into public.zad_inventory (user_id, item_name, quantity, low_stock_threshold, family_id)
  values (pg_temp.u(1), 'رز', 3, 1, '00000000-0000-0000-0000-00000000fd01');
insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values (pg_temp.u(1), 'رز', 1.5, false);
select public._agent_predicted_shortage_for_user(pg_temp.u(2));
do $$ begin
  assert exists (select 1 from public.agent_tasks where user_id = pg_temp.u(2) and task_description like '%«رز»%'),
    'the family pantry with a rough rate was not seen';
end $$;

delete from public.agent_tasks;
insert into public.zad_shopping_list (user_id, item_name, family_id)
  values (pg_temp.u(1), 'رز', '00000000-0000-0000-0000-00000000fd01');
select public._agent_predicted_shortage_for_user(pg_temp.u(2));
do $$ begin
  assert not exists (select 1 from public.agent_tasks where user_id = pg_temp.u(2)),
    'asked about something already on the family list';
end $$;
rollback;

\echo shortage_price_floor_test: all checks passed

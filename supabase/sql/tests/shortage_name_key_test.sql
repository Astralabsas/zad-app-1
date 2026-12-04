-- 20261205300100: «هيخلص إمتى؟» joins pantry, consumption and shopping list by zad_inventory_name_key,
-- not by the exact spelling. Scratch only.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create or replace function pg_temp.u(n int) returns uuid language sql as
  $$ select ('00000000-0000-0000-0000-0000000000e' || n)::uuid $$;
create or replace function pg_temp.note(n int) returns text language sql as
  $$ select task_description from public.agent_tasks where kind = 'predicted_shortage' and user_id = pg_temp.u(n) $$;

begin;
insert into auth.users select pg_temp.u(n) from generate_series(1, 3) n;
insert into public.zad_users (id, currency, country) select pg_temp.u(n), 'SAR', 'SA' from generate_series(1, 3) n;

-- the pantry says «القهوة», the learner «قهوه»
insert into public.zad_inventory (user_id, item_name, quantity, low_stock_threshold) values (pg_temp.u(1), 'القهوة', 3, 1);
insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values (pg_temp.u(1), 'قهوه', 1.5, true);
select public._agent_predicted_shortage_for_user(pg_temp.u(1));
do $$ begin
  assert pg_temp.note(1) like '%«القهوة»%', 'consumption under another spelling was not joined: ' || coalesce(pg_temp.note(1), 'no task');
end $$;

-- the list says it in another spelling too: not asked about again
insert into public.zad_inventory (user_id, item_name, quantity, low_stock_threshold) values (pg_temp.u(2), 'شاي 40جم', 3, 1);
insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values (pg_temp.u(2), 'شاي 40جم', 1.5, true);
insert into public.zad_shopping_list (user_id, item_name) values (pg_temp.u(2), 'الشاي 40 جم');
select public._agent_predicted_shortage_for_user(pg_temp.u(2));
do $$ begin
  assert pg_temp.note(2) is null, 'asked about an item already on the list: ' || pg_temp.note(2);
end $$;

-- two spellings in the learner: the item is said once
insert into public.zad_inventory (user_id, item_name, quantity, low_stock_threshold) values (pg_temp.u(3), 'لبنة', 3, 1);
insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values
  (pg_temp.u(3), 'لبنة', 1.5, true), (pg_temp.u(3), 'اللبنه', 1.5, true);
select public._agent_predicted_shortage_for_user(pg_temp.u(3));
do $$ begin
  assert regexp_count(pg_temp.note(3), '«لبنة»') = 1, 'listed other than once: ' || coalesce(pg_temp.note(3), 'no task');
end $$;
rollback;

\echo shortage_name_key_test: all checks passed

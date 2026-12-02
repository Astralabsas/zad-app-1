-- E32-1 (20261202200000): minors, opted-out users and health items stay out of every crowd aggregate.
-- Homes: m1..m5 are five Saudi accounts (one home each). m6 is a sixth. The household floors are untouched,
-- so each case below puts exactly the floor in, then removes one home by opt-out or minority.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$
begin perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); end $$;
create or replace function pg_temp.u(n int) returns uuid language sql as
  $$ select ('00000000-0000-0000-0000-0000000000c' || n)::uuid $$;

insert into auth.users select pg_temp.u(n) from generate_series(1, 6) n;
insert into public.zad_users (id, currency, country) select pg_temp.u(n), 'SAR', 'SA' from generate_series(1, 6) n;
insert into public.family_groups (id) values ('00000000-0000-0000-0000-00000000fc01');
\set QUIET 0

-- ── the switch: oneself only, sharing on by default, no direct table access ──
select pg_temp.who(pg_temp.u(1));
set role authenticated;
select pg_temp.check(public.zad_crowd_sharing(), 'sharing is on by default');
select pg_temp.check(not public.zad_set_crowd_sharing(false), 'a user turns sharing off');
select pg_temp.check(not public.zad_crowd_sharing(), 'and reads it back off');
do $$ begin
  perform 1 from public.zad_crowd_optouts;
  raise exception 'FAIL: a client reads the opt-out table';
exception when insufficient_privilege then raise notice 'ok: the opt-out table is closed to clients';
end $$;
do $$ begin
  perform 1 from public.zad_crowd_price_index;
  raise exception 'FAIL: a client reads the crowd view';
exception when insufficient_privilege then raise notice 'ok: the crowd view is closed to clients';
end $$;
do $$ begin
  perform public.zad_crowd_allowed('00000000-0000-0000-0000-0000000000c2');
  raise exception 'FAIL: a client asks about another user';
exception when insufficient_privilege then raise notice 'ok: nobody asks about another user';
end $$;
reset role;
select pg_temp.who(pg_temp.u(2));
set role authenticated;
select pg_temp.check(public.zad_crowd_sharing(), 'one user''s switch is not another''s');
reset role;
select pg_temp.who(pg_temp.u(1));
set role authenticated;
select pg_temp.check(public.zad_set_crowd_sharing(true), 'a user turns sharing back on');
-- zad_crowd_sharing is stable: it reads the write only from the next statement.
select pg_temp.check(public.zad_crowd_sharing(), 'and reads it back on');
reset role;
set role anon;
do $$ begin
  perform public.zad_set_crowd_sharing(false);
  raise exception 'FAIL: anon sets a switch';
exception when insufficient_privilege then raise notice 'ok: anon cannot call the switch';
end $$;
reset role;
\set QUIET 1
select set_config('request.jwt.claims', '{}', false);
\set QUIET 0

-- ── what is health ──
select pg_temp.check(public.zad_is_health_item('بنادول اكسترا') and public.zad_is_health_item('كونجستال أدوية', null)
  and public.zad_is_health_item('Concor 5 mg') and public.zad_is_health_item('كريم', 'صحة')
  and public.zad_is_health_item('شامبو', null, 'صيدلية العزبي') and public.zad_is_health_item('x', 'pharmacy')
  and public.zad_is_health_item('مضاد حيوى') and public.zad_is_health_item('Vitamin C'), 'medicines and health are recognised');
select pg_temp.check(not public.zad_is_health_item('دواجن', 'general', 'كارفور')
  and not public.zad_is_health_item('لبن', 'milk', 'بنده') and not public.zad_is_health_item('عيش', null, null)
  and not public.zad_is_health_item(null, null, null), 'food is not health');
insert into public.zad_medicine_prices (country, name_key, name, price_low, price_high, sources)
  values ('SA', 'كونكور', 'كونكور', 10, 20, '["https://example.com"]');
select pg_temp.check(public.zad_is_health_item('كونكور'), 'a name known to the medicine price table is a medicine');

-- ── the writer: health never enters price_index ──
select pg_temp.check((public.zad_report_price_for(pg_temp.u(1), gen_random_uuid(), 'بنادول', 10) ->> 'reason') = 'private_category',
  'a medicine report is refused');
select pg_temp.check((public.zad_report_price_for(pg_temp.u(1), gen_random_uuid(), 'شامبو', 10, null, null, 'صيدلية الشفاء') ->> 'reason')
  = 'private_category', 'a pharmacy report is refused');
select pg_temp.check((select count(*) from public.price_index) = 0, 'and nothing was written');
select pg_temp.check((public.zad_report_price_for(pg_temp.u(1), gen_random_uuid(), 'زبادي', 3) ->> 'ok')::boolean,
  'food is still reported');
delete from public.price_index;

-- ── the server's own read of the view (edge functions run as service_role) ──
set role service_role;
select pg_temp.check((select count(*) from public.zad_crowd_price_index) = 0, 'service_role reads the crowd view');
reset role;

-- ── cheapest prices and the receipt deals: floor 3 homes ──
begin;
insert into public.price_index (item_name, price, currency, user_id, source, store_name)
  select 'لبن', 10 + n, 'SAR', pg_temp.u(n), 'crowdsource', 'بنده' from generate_series(1, 3) n;
insert into public.price_index (item_name, price, currency, user_id, source, store_name)  -- stored before this migration
  select 'بنادول', 5, 'SAR', pg_temp.u(n), 'crowdsource', 'بنده' from generate_series(1, 4) n;
select pg_temp.check((select array_agg(item_name) from public.zad_cheapest_prices('SAR')) = array['لبن'],
  'three homes show; an old medicine row never leaves');
select public.zad_deals_from_receipts();
select pg_temp.check((select count(*) from public.zad_deals where source_kind = 'receipt') = 1, 'one receipt deal, no medicine');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(3));
select pg_temp.check(not exists (select 1 from public.zad_cheapest_prices('SAR')), 'the opt-out holds from the next read');
select public.zad_deals_from_receipts();
select pg_temp.check(not exists (select 1 from public.zad_deals where source_kind = 'receipt'), 'and from the next deals run');
select pg_temp.check((select count(*) from public.price_index) = 7, 'no data was deleted');
select pg_temp.check(not exists (select 1 from public.zad_price_leaderboard('SAR') l where l.reports > 1)
  and (select count(*) from public.zad_price_leaderboard('SAR')) = 2, 'the leaderboard counts no opted-out or medicine row');
delete from public.zad_crowd_optouts;
insert into public.family_members (family_id, user_id, role) values ('00000000-0000-0000-0000-00000000fc01', pg_temp.u(3), 'child');
select pg_temp.check(not exists (select 1 from public.zad_cheapest_prices('SAR')), 'a minor is not a home in the crowd');
rollback;

-- ── area trends (floor 5): price_index + shopping list ──
begin;
insert into public.zad_shopping_list (user_id, item_name)
  select pg_temp.u(n), i from generate_series(1, 5) n, unnest(array['رز', 'بنادول']) i;
select pg_temp.check((select jsonb_path_query_array(public.zad_area_trends(pg_temp.u(6)), '$.items[*].item')) = '["رز"]'::jsonb,
  'area trends show food and never medicine');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(5));
select pg_temp.check(public.zad_area_trends(pg_temp.u(6)) -> 'items' = '[]'::jsonb, 'area trends drop the opted-out home');
rollback;

-- ── store targets: receipts, bank, cities ──
begin;
insert into public.price_index (item_name, price, currency, user_id, source, store_name)
  values ('لبن', 10, 'SAR', pg_temp.u(1), 'crowdsource', 'محل الاول');
insert into public.zad_transactions (user_id, amount, currency, merchant_name, is_expense, txn_kind, category)
  select pg_temp.u(n), 50, 'SAR', m, true, 'expense', c from generate_series(1, 2) n,
    (values ('محل البنك', 'بقالة'), ('صيدلية النهدي', 'بقالة'), ('عيادة ما', 'صحة')) v(m, c);
select pg_temp.check((select array_agg(store order by store) from public.zad_deal_source_targets(50, 'search')
  where homes > 0) = array['محل الاول', 'محل البنك'], 'store targets carry no pharmacy and no health spend');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(1));
select pg_temp.check(not exists (select 1 from public.zad_deal_search_targets(50) where store in ('محل الاول', 'محل البنك')),
  'an opted-out home neither names a store nor counts toward the two');
rollback;

-- ── trend signals and surges (floor 5) ──
begin;
insert into public.zad_events (user_id, kind, payload)
  select pg_temp.u(n), 'shopping.added', jsonb_build_object('item_name', i)
    from generate_series(1, 5) n, unnest(array['رز', 'انسولين']) i;
select pg_temp.check((select array_agg(item_key) from public.zad_trend_signals()) = array['رز'], 'signals carry no medicine');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(2));
select pg_temp.check(not exists (select 1 from public.zad_trend_signals()), 'signals drop the opted-out home');
insert into public.zad_trend_surges (day, item_key, houses, signal_count, baseline, z)
  values ((now() at time zone 'utc')::date, 'رز', 5, 9, 1, 3), ((now() at time zone 'utc')::date, 'انسولين', 5, 9, 1, 4);
select pg_temp.check((select array_agg(item_key) from public.zad_trend_surges_read()) = array['رز'], 'a stored medicine surge is not read');
select pg_temp.who(pg_temp.u(6));
select pg_temp.check((select array_agg(item_key) from public.zad_chef_trend_items()) = array['رز'], 'nor shown to the chef screen');
rollback;

-- ── delivery fees (two readings) ──
begin;
insert into public.zad_delivery_fees (country, app_key, app, fee, currency, home_key)
  select 'SA', 'ninja', 'Ninja', 10, 'SAR', left(encode(sha256(convert_to('delivery-fee:' || pg_temp.u(n), 'UTF8')), 'hex'), 32)
    from generate_series(1, 2) n;
select pg_temp.check((select readings from public.zad_delivery_fees_typical('SA')) = 2, 'two readings make a typical fee');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(2));
select pg_temp.check(not exists (select 1 from public.zad_delivery_fees_typical('SA')), 'an opted-out reading is not counted');
rollback;

-- ── the founder's market numbers (floor 5) ──
begin;
insert into public.zad_shopping_list (user_id, item_name)
  select pg_temp.u(n), i from generate_series(1, 5) n, unnest(array['تمر', 'بنادول']) i;
select pg_temp.check(public.zad_founder_market() like '%تمر (5)%' and public.zad_founder_market() not like '%بنادول%',
  'the founder market names no medicine');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(4));
select pg_temp.check(public.zad_founder_market() not like '%تمر%', 'the founder market drops the opted-out home');
rollback;

begin;
insert into public.zad_customer_profile (user_id, city) select pg_temp.u(n), 'الرياض' from generate_series(1, 5) n;
insert into public.zad_shopping_list (user_id, item_name)
  select pg_temp.u(n), i from generate_series(1, 5) n, unnest(array['تمر', 'بنادول']) i;
select pg_temp.check(public.zad_founder_report() like '%تمر (5%' and public.zad_founder_report() not like '%بنادول%',
  'the founder report names no medicine');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(4));
select pg_temp.check(public.zad_founder_report() not like '%تمر%', 'the founder report drops the opted-out home');
rollback;

-- ── «هيخلص إمتى؟» never quotes an excluded user's price ──
begin;
insert into public.zad_inventory (user_id, item_name, quantity, low_stock_threshold) values (pg_temp.u(6), 'لبن', 3, 1);
insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values (pg_temp.u(6), 'لبن', 1.5, true);
insert into public.price_index (item_name, price, currency, user_id, source, store_name)
  values ('لبن', 7, 'SAR', pg_temp.u(1), 'crowdsource', 'محل المقفول');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(1));
select public._agent_predicted_shortage_for_user(pg_temp.u(6));
select pg_temp.check((select task_description from public.agent_tasks where kind = 'predicted_shortage') not like '%محل المقفول%',
  'the shortage note quotes nothing from an opted-out home');
rollback;

\echo crowd_exclusions_test: all checks passed

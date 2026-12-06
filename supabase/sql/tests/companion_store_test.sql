-- Item 58b (20261231000000): the second shelf sells for seeds only, earning is
-- slower, and what was already earned or owned stays. Scratch database only:
-- the chain is in .github/workflows/edge-functions.yml.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
insert into auth.users (id) values ('00000000-0000-0000-0000-00000000000a') on conflict do nothing;
insert into public.zad_users (id, country) values ('00000000-0000-0000-0000-00000000000a', 'EG')
on conflict do nothing;
create or replace function pg_temp.a() returns uuid language sql as $$
  select '00000000-0000-0000-0000-00000000000a'::uuid $$;
create or replace function pg_temp.sign_in() returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.a(), 'role', 'authenticated')::text, false);
end $$;
create or replace function pg_temp.expect(ok boolean, note text) returns void language plpgsql as $$
begin
  if not coalesce(ok, false) then raise exception 'companion_store: %', note; end if;
end $$;

-- Ten new items, none of them sold on Play.
select pg_temp.expect(count(*) = 10, 'ten new items') from public.zad_companion_items
 where id in ('tamra','rumman','ghayma','round_glasses','bow_tie','headphones','crown','sea','desert','space')
   and unlock = 'seeds' and seed_price > 0 and play_product is null and usd_price is null;
select pg_temp.expect(count(*) = 29, 'twenty-nine in all') from public.zad_companion_items;

-- Ten expenses make level 2: 30 seeds now, not 50.
select pg_temp.sign_in(); set role authenticated;
select zad_companion_status();
reset role;
insert into zad_transactions (user_id, amount) select pg_temp.a(), 50 from generate_series(1, 10);
select pg_temp.expect(seeds = 30, 'level pays 30, got ' || seeds) from zad_companion where user_id = pg_temp.a();

-- The day's three missions pay 15.
insert into zad_transactions (user_id, amount, source_type) values (pg_temp.a(), 120, 'receipt');
insert into zad_inventory (user_id, item_name) values (pg_temp.a(), 'لبن');
select pg_temp.expect(seeds = 15, 'missions pay 15') from zad_companion_ledger
 where user_id = pg_temp.a() and source = 'missions';

-- A seventh day pays 60.
update zad_companion set streak = 6, streak_day = zad_companion_today(user_id) - 1 where user_id = pg_temp.a();
delete from zad_companion_ledger where user_id = pg_temp.a() and source = 'streak';
insert into zad_transactions (user_id, amount) values (pg_temp.a(), 10);
select pg_temp.expect(seeds = 60, 'a week pays 60') from zad_companion_ledger
 where user_id = pg_temp.a() and source = 'streak_milestone';

-- Games stop at 30 a day.
select pg_temp.sign_in(); set role authenticated;
select zad_game_reward('ball', 1000) from generate_series(1, 10);
reset role;
select pg_temp.expect(sum(seeds) = 30, 'games cap at 30, got ' || sum(seeds)) from zad_companion_ledger
 where user_id = pg_temp.a() and source in ('game', 'game_double');

-- Not enough seeds: nothing opens and nothing is spent.
update zad_companion set seeds = 100 where user_id = pg_temp.a();
select pg_temp.sign_in(); set role authenticated;
select pg_temp.expect(zad_companion_buy('crown') ->> 'reason' = 'not_enough', 'too dear');
reset role;
select pg_temp.expect(seeds = 100, 'nothing spent') from zad_companion where user_id = pg_temp.a();

-- Enough: it opens that one thing, takes its price, and it can be worn.
update zad_companion set seeds = 9000 where user_id = pg_temp.a();
select pg_temp.sign_in(); set role authenticated;
select pg_temp.expect((zad_companion_buy('crown') ->> 'ok')::boolean, 'buys the crown');
select pg_temp.expect((zad_companion_equip('crown') ->> 'ok')::boolean, 'wears it');
select pg_temp.expect(zad_companion_equip('tamra') ->> 'reason' = 'not_owned', 'only what was paid for');
reset role;
select pg_temp.expect(seeds = 5000 and outfit = 'crown', 'price taken') from zad_companion where user_id = pg_temp.a();

-- No Play product opens a new item.
select set_config('request.jwt.claims', '{}', false);
select pg_temp.expect(zad_companion_grant_purchase(pg_temp.a(), 'zad_pet_crown', 'GPA.1') ->> 'reason'
  = 'unknown_product', 'no product');
\echo 'companion_store: all checks passed'

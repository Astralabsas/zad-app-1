-- 20261205300200: restock alerts skip occasional pantry items and see the household's stock and list, as
-- «هيخلص إمتى؟» does. Scratch only.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

begin;
do $$ declare got text[];
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); s uuid := gen_random_uuid();
  f uuid := gen_random_uuid(); other uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (a), (b), (s);
  insert into family_groups (id) values (f), (other);
  insert into family_members (family_id, user_id) values (f, a), (f, b), (other, s);
  insert into zad_users (id, country, last_lat, last_lon, last_location_at) values
    (a, 'EG', 30.0, 31.0, now()), (b, 'EG', null, null, null), (s, 'EG', 30.0, 31.0, now());

  -- b's pantry and list belong to a's home; the stranger's belong to another home.
  insert into zad_inventory (user_id, item_name, quantity, low_stock_threshold, family_id, restock_mode) values
    (b, 'لبن', 0, 2, f, null),
    (a, 'رنجة', 0, 2, f, 'occasional'),
    (b, 'فسيخ', 0, 2, f, 'occasional'),
    (a, 'تونة', 0, 2, f, null),
    (s, 'زيت', 0, 2, other, null);
  -- تونة: bought every ~70 days by the customer: occasional by history.
  insert into zad_inventory_observations (user_id, item_name, qty, source, observed_at) values
    (a, 'تونة', 1, 'purchase', now() - interval '140 days'),
    (a, 'تونة', 1, 'purchase', now() - interval '70 days'),
    (a, 'تونة', 1, 'purchase', now() - interval '1 day');
  insert into zad_shopping_list (user_id, item_name, family_id) values
    (b, 'عدس', f),
    -- asked for by name: an occasional item on the list is still needed
    (a, 'رنجة مدخنة', f),
    (b, 'فسيخ', f),
    (s, 'سكر', other);

  select needed into got from zad_restock_alert_candidates() where user_id = a;
  assert got @> array['لبن', 'عدس'], 'the household stock and list are not seen: ' || coalesce(got::text, 'no row');
  assert not got && array['رنجة', 'تونة'], 'occasional pantry items alerted: ' || got::text;
  assert got @> array['رنجة مدخنة', 'فسيخ'], 'an item on the list must stay: ' || got::text;
  assert not got && array['زيت', 'سكر'], 'another home leaked: ' || got::text;
  select needed into got from zad_restock_alert_candidates() where user_id = s;
  assert got = array['زيت', 'سكر'], 'the other home sees only its own: ' || got::text;
  assert not has_function_privilege('authenticated', 'public.zad_restock_alert_candidates(integer)', 'execute');
end $$;
rollback;

\echo restock_alert_household_test: all checks passed

-- Test for 20261234250000_removed_stays_removed.sql (made-up data only).
-- Verifies:
--   1. Removed yesterday (direct DELETE -> zad_trash, shopping.deleted -> zad_events,
--      cross-spouse removal, spelling variant, canonical alias) = NOT auto-added
--      and no shopping.added event written.
--   2. Removed 15 days ago = auto-added.
--   3. Removed yesterday then bought today (zad_inventory_observations purchase,
--      ) = auto-added. Manual observation does NOT lift hold.
--      Remove -> buy -> remove again stays suppressed.
--   4. Ticked as bought (remaining on list or deleted after ticked) = NOT a removal.
--   5. Customer's own request (model, manual, app shopping.item_added) = ALWAYS added.
--   6. Two members' automatic runs (spelling variant + canonical alias)
--      = ONE open row per product identity in the household.
--   7. A standing order still adds; the guard is not callable by clients.
\set ON_ERROR_STOP on
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create or replace function pg_temp.ci(j jsonb) returns jsonb language sql as $$ select zad_commit_intent(j) $$;

-- Household: Spouse A (1111...) and Spouse B (2222...) in family f000...0001.
-- Stranger: 3333... (no family).
insert into public.family_groups (id, name) values ('f0000000-0000-0000-0000-000000000001', 'بيت تجربة');
insert into public.family_members values
  ('f0000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111'),
  ('f0000000-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222');

-- Product identity pair: 'حليب' and 'لبن' are the same product in this household.
insert into public.zad_product_pairs (user_id, family_id, a_key, b_key, verdict, canonical_name)
values (
  '11111111-1111-1111-1111-111111111111',
  'f0000000-0000-0000-0000-000000000001',
  public.zad_inventory_name_key('حليب'),
  public.zad_inventory_name_key('لبن'),
  'same',
  'لبن'
);

-- ── 1) Removed yesterday (direct DELETE -> zad_trash) = NOT auto-added ─────────
insert into public.zad_shopping_list (id, user_id, item_name, quantity, is_purchased)
values ('d0000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'لبن', 1, false);
delete from public.zad_shopping_list where id = 'd0000000-0000-0000-0000-000000000001';
update public.zad_trash set deleted_at = now() - interval '1 day' where row_id = 'd0000000-0000-0000-0000-000000000001';

-- Same user, cron
select pg_temp.check(
  pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r1-cron-a","payload":{"item_name":"لبن","quantity":1,"automatic":true}}') ->> 'reason' = 'recently_removed',
  '1a: removed yesterday blocked for cron (same user)'
);
-- Spouse B, spelling variant 'اللبن', cron
select pg_temp.check(
  pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"shopping.added","source":"cron","client_event_id":"r1-cron-b","payload":{"item_name":"اللبن","quantity":1,"automatic":true}}') ->> 'reason' = 'recently_removed',
  '1b: removed yesterday blocked for spouse spelling variant'
);
-- Spouse B, canonical alias 'حليب', automatic:true with source=model (ranOut path)
select pg_temp.check(
  pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"shopping.added","source":"model","client_event_id":"r1-auto-alias","payload":{"item_name":"حليب","quantity":1,"automatic":true}}') ->> 'reason' = 'recently_removed',
  '1c: removed yesterday blocked for automatic:true canonical alias'
);
-- No row created and no shopping.added event logged
select pg_temp.check(
  (select count(*) from public.zad_shopping_list where item_name in ('لبن', 'اللبن', 'حليب')) = 0,
  '1d: no shopping row created when suppressed'
);
select pg_temp.check(
  (select count(*) from public.zad_events where client_event_id in ('r1-cron-a', 'r1-cron-b', 'r1-auto-alias')) = 0,
  '1e: no shopping.added event logged when suppressed'
);
-- Stranger is unaffected by this household's removal
select pg_temp.check(
  (pg_temp.ci('{"user_id":"33333333-3333-3333-3333-333333333333","kind":"shopping.added","source":"cron","client_event_id":"r1-stranger","payload":{"item_name":"لبن","quantity":1,"automatic":true}}') ->> 'ok')::boolean,
  '1f: other household is unaffected'
);

-- Also verify removal via door (shopping.deleted -> zad_events even if trash row were absent)
insert into public.zad_shopping_list (id, user_id, item_name, quantity, is_purchased)
values ('d0000000-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'زيت زيتون', 1, false);
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.deleted","source":"model","client_event_id":"r1-del-evt","payload":{"item_id":"d0000000-0000-0000-0000-000000000002"}}') ->> 'ok')::boolean,
  '1g: deleted via shopping.deleted'
);
delete from public.zad_trash where row_id = 'd0000000-0000-0000-0000-000000000002';
select pg_temp.check(
  pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"shopping.added","source":"cron","client_event_id":"r1-evt-only","payload":{"item_name":"زيت زيتون","quantity":1,"automatic":true}}') ->> 'reason' = 'recently_removed',
  '1h: shopping.deleted event alone still suppresses auto-add'
);

-- ── 2) Removed 15 days ago = added ─────────────────────────────────────────────
insert into public.zad_shopping_list (id, user_id, item_name, quantity, is_purchased)
values ('d0000000-0000-0000-0000-000000000004', '11111111-1111-1111-1111-111111111111', 'سكر', 1, false);
delete from public.zad_shopping_list where id = 'd0000000-0000-0000-0000-000000000004';
update public.zad_trash set deleted_at = now() - interval '15 days' where row_id = 'd0000000-0000-0000-0000-000000000004';
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r2-15d","payload":{"item_name":"سكر","quantity":1,"automatic":true}}') ->> 'ok')::boolean,
  '2: removed 15 days ago is auto-added'
);

-- ── 3) Removed yesterday then bought = added; manual obs does NOT lift hold ────
insert into public.zad_shopping_list (id, user_id, item_name, quantity, is_purchased)
values ('d0000000-0000-0000-0000-000000000005', '11111111-1111-1111-1111-111111111111', 'ارز بسمتي', 1, false);
delete from public.zad_shopping_list where id = 'd0000000-0000-0000-0000-000000000005';
update public.zad_trash set deleted_at = now() - interval '1 day' where row_id = 'd0000000-0000-0000-0000-000000000005';

-- Manual observation does NOT lift the hold
insert into public.zad_inventory_observations (user_id, item_name, qty, observed_at, source)
values ('11111111-1111-1111-1111-111111111111', 'ارز بسمتي', 2, now() - interval '12 hours', 'manual');
select pg_temp.check(
  pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r3-manual-obs","payload":{"item_name":"ارز بسمتي","quantity":1,"automatic":true}}') ->> 'reason' = 'recently_removed',
  '3a: manual observation does not lift hold'
);

-- Purchase observation by spouse lifts the hold
insert into public.zad_inventory_observations (user_id, item_name, qty, observed_at, source)
values ('22222222-2222-2222-2222-222222222222', 'الأرز البسمتي', 1, now() - interval '2 hours', 'purchase');
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r3-bought","payload":{"item_name":"ارز بسمتي","quantity":1,"automatic":true}}') ->> 'ok')::boolean,
  '3b: purchase after removal lifts hold'
);

-- Remove -> buy -> remove again stays suppressed
delete from public.zad_shopping_list where user_id = '11111111-1111-1111-1111-111111111111' and item_name = 'ارز بسمتي';
select pg_temp.check(
  pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r3-re-removed","payload":{"item_name":"ارز بسمتي","quantity":1,"automatic":true}}') ->> 'reason' = 'recently_removed',
  '3c: remove -> buy -> remove again stays suppressed'
);

-- ── 4) Ticked as bought = NOT a removal ────────────────────────────────────────
insert into public.zad_shopping_list (id, user_id, item_name, quantity, is_purchased)
values ('d0000000-0000-0000-0000-000000000006', '11111111-1111-1111-1111-111111111111', 'شاي', 1, false);
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.completed","source":"manual","client_event_id":"r4-tick","payload":{"item_id":"d0000000-0000-0000-0000-000000000006"}}') ->> 'ok')::boolean,
  '4a: ticked as bought'
);
delete from public.zad_shopping_list where id = 'd0000000-0000-0000-0000-000000000006';
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r4-readd","payload":{"item_name":"شاي","quantity":1,"automatic":true}}') ->> 'ok')::boolean,
  '4b: deleting a ticked/bought line does not suppress future auto-add'
);

-- ── 5) Customer's own request = ALWAYS added at once ───────────────────────────
-- 'لبن' was removed yesterday in section 1 and still has no open row.
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"model","client_event_id":"r5-chat","payload":{"item_name":"لبن","quantity":1}}') ->> 'ok')::boolean,
  '5a: chat request adds recently removed item at once'
);
delete from public.zad_shopping_list where user_id = '11111111-1111-1111-1111-111111111111' and item_name = 'لبن';
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"manual","client_event_id":"r5-manual","payload":{"item_name":"لبن","quantity":1}}') ->> 'ok')::boolean,
  '5b: manual request adds recently removed item at once'
);
delete from public.zad_shopping_list where user_id = '11111111-1111-1111-1111-111111111111' and item_name = 'لبن';
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_added","source":"manual","client_event_id":"r5-app","payload":{"id":"d0000000-0000-0000-0000-0000000000a5","item_name":"لبن","quantity":1}}') ->> 'ok')::boolean,
  '5c: app shopping.item_added adds recently removed item at once'
);
delete from public.zad_shopping_list where id = 'd0000000-0000-0000-0000-0000000000a5';

-- ── 6) Two members' runs = ONE open row per product identity ───────────────────
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r6-a","payload":{"item_name":"العيش البلدي","quantity":1,"automatic":true}}') ->> 'ok')::boolean,
  '6a: spouse A auto-adds العيش البلدي'
);
select pg_temp.check(
  pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"shopping.added","source":"cron","client_event_id":"r6-b","payload":{"item_name":"عيش بلدي","quantity":1,"automatic":true}}') ->> 'reason' = 'already_on_list',
  '6b: spouse B auto-add sees open row across spelling'
);
select pg_temp.check(
  (select count(*) from public.zad_shopping_list
    where user_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222')
      and not is_purchased
      and public.zad_inventory_name_key(item_name) = public.zad_inventory_name_key('عيش بلدي')) = 1,
  '6c: exactly one open row in household'
);

-- Canonical alias dedupe across spouses ('لبن' bought first to lift hold)
insert into public.zad_inventory_observations (user_id, item_name, qty, observed_at, source)
values ('11111111-1111-1111-1111-111111111111', 'لبن', 1, now() + interval '1 second', 'purchase');
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r6-milk-a","payload":{"item_name":"لبن","quantity":1,"automatic":true}}') ->> 'ok')::boolean,
  '6d: spouse A auto-adds لبن'
);
select pg_temp.check(
  pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"shopping.added","source":"cron","client_event_id":"r6-milk-b","payload":{"item_name":"حليب","quantity":1,"automatic":true}}') ->> 'reason' = 'already_on_list',
  '6e: spouse B auto-add for canonical alias حليب blocked'
);
select pg_temp.check(
  (select count(*) from public.zad_shopping_list
    where user_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222')
      and not is_purchased
      and public.zad_inventory_name_key(private.zad_product_canonical_for('11111111-1111-1111-1111-111111111111', item_name)) = public.zad_inventory_name_key('لبن')) = 1,
  '6f: exactly one open milk row in household'
);

-- ── 7) A standing order (source cron, not automatic) is the customer's own ──────
delete from public.zad_shopping_list where user_id = '11111111-1111-1111-1111-111111111111' and item_name = 'لبن';
select pg_temp.check(
  (pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.added","source":"cron","client_event_id":"r7-standing","payload":{"item_name":"لبن","quantity":1}}') ->> 'ok')::boolean,
  '7a: a standing order adds a line removed today'
);
select pg_temp.check(
  not has_function_privilege('authenticated', 'public.zad_shopping_auto_add_guard(uuid,text)', 'execute')
  and not has_function_privilege('anon', 'public.zad_shopping_auto_add_guard(uuid,text)', 'execute'),
  '7b: only the door reads the guard'
);

select 'removed_stays_removed: all checks passed';

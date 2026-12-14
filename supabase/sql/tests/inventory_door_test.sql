-- 3.1ج: inventory.updated من الباب (وinventory.deleted الموجود). بعد سلسلة commit_intent_domains + 20261232120000. Scratch بس.
\set ON_ERROR_STOP on
alter table zad_inventory add column if not exists member_id uuid;
alter table zad_inventory add column if not exists low_stock_threshold numeric;
alter table zad_inventory add column if not exists restock_cycle_days integer;
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create or replace function pg_temp.ci(j text) returns jsonb language sql as $$ select zad_commit_intent(j::jsonb) $$;

insert into family_members values ('f0000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111'),
                                  ('f0000000-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222');
insert into zad_inventory (id, user_id, item_name, quantity, unit, family_id) values
  ('c1000000-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'لبن', 3, 'علبة', 'f0000000-0000-0000-0000-000000000001'),
  ('c1000000-0000-0000-0000-000000000002', '33333333-3333-3333-3333-333333333333', 'رز', 5, 'كيلو', null);

-- صف جديد بـid العميل، ونفس الـid بحدث تاني = صف واحد.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u1","payload":{"id":"c1000000-0000-0000-0000-0000000000a1","item_name":"زيت","quantity":2,"unit":"زجاجة","category":"البقالة","expiry_date":"2027-01-01","low_stock_threshold":1,"restock_mode":"staple","restock_cycle_days":30}}') ->> 'ok')::boolean, 'insert ok');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u2","payload":{"id":"c1000000-0000-0000-0000-0000000000a1","item_name":"زيت زيتون","unit":"زجاجة"}}') ->> 'ok')::boolean, 'retry with a new event id updates');
select pg_temp.check((select count(*) = 1 and bool_and(user_id = '11111111-1111-1111-1111-111111111111' and item_name = 'زيت زيتون' and quantity = 2
    and low_stock_threshold = 1 and restock_mode = 'staple' and restock_cycle_days = 30)
  from zad_inventory where id = 'c1000000-0000-0000-0000-0000000000a1'), 'one row; the missing quantity kept its count');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u1","payload":{"id":"c1000000-0000-0000-0000-0000000000a1","item_name":"x"}}') ->> 'duplicate')::boolean, 'same event id is a duplicate');
select pg_temp.check((select count(*) = 3 from zad_events where kind = 'inventory.updated'), 'one event per event id (u1, u2, u3)');

-- صف عيلة: يتعدّل من عضو تاني، وuser_id بتاع صاحبه مابيتغيرش.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u3","payload":{"id":"c1000000-0000-0000-0000-000000000001","item_name":"لبن كامل","quantity":4}}') ->> 'ok')::boolean, 'family row edit');
select pg_temp.check((select user_id = '22222222-2222-2222-2222-222222222222' and quantity = 4 from zad_inventory where id = 'c1000000-0000-0000-0000-000000000001'), 'family row edited, owner kept');

-- مرفوض: صف بيت تاني، اسم قصير، id مش uuid، تاريخ بايظ، علامة مجهولة.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u4","payload":{"id":"c1000000-0000-0000-0000-000000000002","item_name":"رز","quantity":99}}') ->> 'reason') = 'item_not_found', 'other family refused');
select pg_temp.check((select item_name = 'رز' and quantity = 5 from zad_inventory where id = 'c1000000-0000-0000-0000-000000000002'), 'other family row untouched');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u5","payload":{"id":"c1000000-0000-0000-0000-0000000000a9","item_name":" "}}') ->> 'reason') = 'name_invalid', 'name required');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u6","payload":{"id":"x","item_name":"زيت"}}') ->> 'reason') = 'item_id_invalid', 'id must be uuid');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u7","payload":{"id":"c1000000-0000-0000-0000-0000000000a8","item_name":"زيت","expiry_date":"غدا"}}') ->> 'reason') = 'expiry_bad_format', 'expiry format');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u8","payload":{"id":"c1000000-0000-0000-0000-0000000000a8","item_name":"زيت","restock_mode":"never"}}') ->> 'reason') = 'restock_mode_unknown', 'mode list');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.updated","client_event_id":"u9","payload":{"id":"c1000000-0000-0000-0000-0000000000a8","item_name":"زيت","quantity":-1}}') ->> 'reason') = 'qty_invalid', 'quantity not negative');

-- الحذف (النوع الموجود): صفه، وبتاع العيلة، وبتاع الغريب مرفوض.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.deleted","client_event_id":"d1","payload":{"item_id":"c1000000-0000-0000-0000-0000000000a1"}}') ->> 'ok')::boolean, 'delete own');
select pg_temp.check(not exists (select 1 from zad_inventory where id = 'c1000000-0000-0000-0000-0000000000a1'), 'row gone');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.deleted","client_event_id":"d2","payload":{"item_id":"c1000000-0000-0000-0000-000000000001"}}') ->> 'ok')::boolean, 'delete family row');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"inventory.deleted","client_event_id":"d3","payload":{"item_id":"c1000000-0000-0000-0000-000000000002"}}') ->> 'reason') = 'item_not_found', 'stranger delete refused');

-- دالة المجال مقفولة على السيرفر نفسه.
set role service_role;
do $$ begin
  perform zad_intent_inventory_updated('11111111-1111-1111-1111-111111111111', '{}'::jsonb);
  raise exception 'FAILED: service_role can call zad_intent_inventory_updated';
exception when insufficient_privilege then null;
end $$;
reset role;

select 'inventory_door: all checks passed';

-- 3.1د: shopping.item_added / item_checked من الباب. بعد سلسلة commit_intent_shopping + 20261232080000. Scratch بس.
\set ON_ERROR_STOP on
alter table zad_shopping_list add column if not exists estimated_price double precision default 0;
alter table zad_shopping_list add column if not exists priority text;
alter table zad_shopping_list add column if not exists store text;
alter table zad_shopping_list add column if not exists predicted_days_left numeric;
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create or replace function pg_temp.ci(j text) returns jsonb language sql as $$ select zad_commit_intent(j::jsonb) $$;

insert into family_members values ('f0000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111'),
                                  ('f0000000-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222');
-- صف عيلة (بتاع ٢٢) وصف غريب (٣٣).
insert into zad_shopping_list (id, user_id, item_name, family_id) values
  ('b1000000-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'لبن', 'f0000000-0000-0000-0000-000000000001'),
  ('b1000000-0000-0000-0000-000000000002', '33333333-3333-3333-3333-333333333333', 'عيش', null);

-- إضافة بـid العميل مرتين بنفس الـid (حدث بـclient_event_id تاني) = صف واحد.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_added","client_event_id":"a1","payload":{"id":"b1000000-0000-0000-0000-0000000000a1","item_name":"زيت","quantity":2,"estimated_price":30.5,"priority":"high","store":"كارفور"}}') ->> 'ok')::boolean, 'add ok');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_added","client_event_id":"a2","payload":{"id":"b1000000-0000-0000-0000-0000000000a1","item_name":"زيت","quantity":2}}') ->> 'ok')::boolean, 'retry with a new event id ok');
select pg_temp.check((select count(*) = 1 and bool_and(user_id = '11111111-1111-1111-1111-111111111111' and quantity = 2 and priority = 'high' and store = 'كارفور' and estimated_price = 30.5)
  from zad_shopping_list where id = 'b1000000-0000-0000-0000-0000000000a1'), 'one row, client columns');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_added","client_event_id":"a1","payload":{"id":"b1000000-0000-0000-0000-0000000000a1","item_name":"زيت"}}') ->> 'duplicate')::boolean, 'same event id is a duplicate');

-- مرفوض: id بتاع غريب، اسم فاضي، id مش uuid.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_added","client_event_id":"a3","payload":{"id":"b1000000-0000-0000-0000-000000000002","item_name":"عيش"}}') ->> 'reason') = 'item_not_found', 'other family id refused on add');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_added","client_event_id":"a4","payload":{"id":"b1000000-0000-0000-0000-0000000000a9","item_name":" "}}') ->> 'reason') = 'name_invalid', 'name required');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_added","client_event_id":"a5","payload":{"id":"x","item_name":"زيت"}}') ->> 'reason') = 'item_id_invalid', 'id must be uuid');

-- شطب: صفه، وبتاع العيلة، وإلغاء الشطب.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_checked","client_event_id":"c1","payload":{"id":"b1000000-0000-0000-0000-0000000000a1","checked":true}}') ->> 'ok')::boolean, 'check own');
select pg_temp.check((select is_purchased from zad_shopping_list where id = 'b1000000-0000-0000-0000-0000000000a1'), 'checked');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_checked","client_event_id":"c2","payload":{"id":"b1000000-0000-0000-0000-0000000000a1","checked":false}}') ->> 'ok')::boolean, 'uncheck');
select pg_temp.check(not (select is_purchased from zad_shopping_list where id = 'b1000000-0000-0000-0000-0000000000a1'), 'unchecked');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_checked","client_event_id":"c3","payload":{"id":"b1000000-0000-0000-0000-000000000001","checked":true}}') ->> 'ok')::boolean, 'family row can be checked');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_checked","client_event_id":"c4","payload":{"id":"b1000000-0000-0000-0000-000000000002","checked":true}}') ->> 'reason') = 'item_not_found', 'stranger row refused');
select pg_temp.check(not (select is_purchased from zad_shopping_list where id = 'b1000000-0000-0000-0000-000000000002'), 'stranger row untouched');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.item_checked","client_event_id":"c5","payload":{"id":"b1000000-0000-0000-0000-0000000000a1"}}') ->> 'reason') = 'checked_invalid', 'checked required');

select 'shopping_door: all checks passed';

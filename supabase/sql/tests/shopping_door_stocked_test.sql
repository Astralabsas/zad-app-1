-- 20261208000300: shopping.completed {stocked:true} stamps the line; without it, no stamp. Run after
-- the commit_intent_shopping chain and the migration. Scratch only.
\set ON_ERROR_STOP on
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create or replace function pg_temp.ci(j text) returns jsonb language sql as $$ select zad_commit_intent(j::jsonb) $$;

insert into zad_shopping_list (id, user_id, item_name) values
  ('b0000000-0000-0000-0000-0000000000a1', '11111111-1111-1111-1111-111111111111', 'لبن'),
  ('b0000000-0000-0000-0000-0000000000a2', '11111111-1111-1111-1111-111111111111', 'عيش');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.completed","client_event_id":"k1","payload":{"item_id":"b0000000-0000-0000-0000-0000000000a1","stocked":true}}') ->> 'ok')::boolean, 'stocked tick ok');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"shopping.completed","client_event_id":"k2","payload":{"item_id":"b0000000-0000-0000-0000-0000000000a2"}}') ->> 'ok')::boolean, 'plain tick ok');
select pg_temp.check((select stocked_at is not null and is_purchased from zad_shopping_list where id = 'b0000000-0000-0000-0000-0000000000a1'), 'stamped');
select pg_temp.check((select stocked_at is null and is_purchased from zad_shopping_list where id = 'b0000000-0000-0000-0000-0000000000a2'), 'not stamped');

select 'shopping_door_stocked: all checks passed';

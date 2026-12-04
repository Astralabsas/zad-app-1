-- 20261208000200: goods a ticked shopping line already put in the pantry are not added again by the
-- receipt; the stamp is used once and goes with an untick. Run after the purchase door chain,
-- inventory_keys_scaffold.sql and the migration. Scratch only.

\set ON_ERROR_STOP on

insert into auth.users values ('00000000-0000-0000-0000-00000000000e');
insert into public.zad_inventory (user_id, item_name, quantity, unit) values
  ('00000000-0000-0000-0000-00000000000e', 'لبن', 3, 'حبة'),
  ('00000000-0000-0000-0000-00000000000e', 'عيش', 1, 'حبة');
insert into public.zad_shopping_list (user_id, item_name, is_purchased, stocked_at) values
  ('00000000-0000-0000-0000-00000000000e', 'لبن', true, now() - interval '5 hours'),
  ('00000000-0000-0000-0000-00000000000e', 'عيش', true, now() - interval '4 days');

select set_config('request.jwt.claims', '{"role":"service_role"}', false);
set role service_role;
do $$
declare r jsonb;
begin
  r := public.zad_record_purchase_service('00000000-0000-0000-0000-00000000000e', jsonb_build_object(
    'id', '99999999-9999-9999-9999-999999999902', 'amount', 100, 'title', 'محل',
    'lines', jsonb_build_array(
      jsonb_build_object('name', 'لبن', 'quantity', 1, 'to', 'pantry'),
      jsonb_build_object('name', 'عيش', 'quantity', 2, 'to', 'pantry'))));
  assert r ->> 'ok' = 'true', r::text;
  assert (r -> 'pantry' ->> 'topped_up')::int = 1, 'only the bread (an old tick) is stocked: ' || r::text;
  -- the next purchase of milk is new milk
  r := public.zad_record_purchase_service('00000000-0000-0000-0000-00000000000e', jsonb_build_object(
    'id', '99999999-9999-9999-9999-999999999903', 'amount', 55, 'title', 'محل',
    'lines', jsonb_build_array(jsonb_build_object('name', 'لبن', 'quantity', 2, 'to', 'pantry'))));
  assert (r -> 'pantry' ->> 'topped_up')::int = 1, r::text;
end $$;
reset role;

do $$ begin
  assert (select quantity::numeric from public.zad_inventory
           where user_id = '00000000-0000-0000-0000-00000000000e' and item_name = 'لبن') = 5, 'milk: 3, then only the second receipt';
  assert (select quantity::numeric from public.zad_inventory
           where user_id = '00000000-0000-0000-0000-00000000000e' and item_name = 'عيش') = 3, 'bread: 1 + 2';
end $$;

update public.zad_shopping_list set stocked_at = now() where user_id = '00000000-0000-0000-0000-00000000000e';
update public.zad_shopping_list set is_purchased = false where user_id = '00000000-0000-0000-0000-00000000000e';
do $$ begin
  assert not exists (select 1 from public.zad_shopping_list
                      where user_id = '00000000-0000-0000-0000-00000000000e' and stocked_at is not null), 'untick keeps no stamp';
end $$;

select 'tick_stock_once_test: ok' as result;

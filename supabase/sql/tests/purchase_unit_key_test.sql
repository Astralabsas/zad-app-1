-- 20261205300000: one unit's spellings are one pantry row through the purchase door («EA» = «قطعة»,
-- «كيلو» = «كجم»); a different unit stays a different item. Run after the purchase door chain,
-- inventory_keys_scaffold.sql and the migration. Scratch only.

\set ON_ERROR_STOP on

insert into auth.users values ('00000000-0000-0000-0000-00000000000d');
insert into public.zad_inventory (user_id, item_name, quantity, unit) values
  ('00000000-0000-0000-0000-00000000000d', 'شاي اسود 40 جم', 3, 'EA'),
  ('00000000-0000-0000-0000-00000000000d', 'طماطم', 1, 'كيلو'),
  ('00000000-0000-0000-0000-00000000000d', 'رز', 2, 'كيس');

select set_config('request.jwt.claims', '{"role":"service_role"}', false);
set role service_role;
do $$
declare r jsonb;
begin
  r := public.zad_record_purchase_service('00000000-0000-0000-0000-00000000000d', jsonb_build_object(
    'id', '99999999-9999-9999-9999-999999999901', 'amount', 100, 'title', 'محل',
    'lines', jsonb_build_array(
      jsonb_build_object('name', 'شاي اسود 40جم', 'quantity', 1, 'unit', 'قطعة', 'to', 'pantry'),
      jsonb_build_object('name', 'طماطم', 'quantity', 2, 'unit', 'كجم', 'to', 'pantry'),
      jsonb_build_object('name', 'رز', 'quantity', 1, 'unit', 'كيلو', 'to', 'pantry'))));
  assert r ->> 'ok' = 'true', r::text;
  assert (r -> 'pantry' ->> 'topped_up')::int = 2, 'tea and tomatoes join their rows: ' || r::text;
  assert (r -> 'pantry' ->> 'added')::int = 1, 'a kilo of rice is not a bag of rice: ' || r::text;
end $$;
reset role;

do $$ begin
  assert (select array_agg(quantity::numeric) from public.zad_inventory
           where user_id = '00000000-0000-0000-0000-00000000000d' and item_name like 'شاي%') = array[4::numeric], 'one tea row of 4';
  assert (select array_agg(quantity::numeric) from public.zad_inventory
           where user_id = '00000000-0000-0000-0000-00000000000d' and item_name = 'طماطم') = array[3::numeric], 'one tomato row of 3';
  assert (select count(*) from public.zad_inventory
           where user_id = '00000000-0000-0000-0000-00000000000d' and item_name = 'رز') = 2;
end $$;

select 'purchase_unit_key_test: ok' as result;

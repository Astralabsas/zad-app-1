-- 20261231400000: consent first, crowd price share off by default, the 5-home floor, no identity out, purge cascade.
\set ON_ERROR_STOP on

insert into auth.users values
  ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000a2'),
  ('00000000-0000-0000-0000-0000000000a3'), ('00000000-0000-0000-0000-0000000000a4'),
  ('00000000-0000-0000-0000-0000000000a5'), ('00000000-0000-0000-0000-0000000000a6'),
  ('00000000-0000-0000-0000-0000000000b1'), ('00000000-0000-0000-0000-0000000000c1');
insert into public.family_members (user_id, role) values ('00000000-0000-0000-0000-0000000000c1', 'child');
insert into public.zad_users (id, country, currency) select id, 'EG', 'EGP' from auth.users;
insert into public.zad_customer_profile select id, 'القاهرة' from auth.users;
-- a5 and a6 are one home
insert into public.family_groups (id) values ('99999999-0000-0000-0000-000000000001');
insert into public.family_members (user_id, role, family_id) values
  ('00000000-0000-0000-0000-0000000000a5', 'adult', '99999999-0000-0000-0000-000000000001'),
  ('00000000-0000-0000-0000-0000000000a6', 'adult', '99999999-0000-0000-0000-000000000001');

-- ── consent: off by default, a child never, withdrawing closes the share ──
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000a1"}', false);
set role authenticated;
do $$ begin
  assert public.zad_medicine_scan_state() = '{"allowed":true,"consented":false,"crowd_share":false}'::jsonb, 'off by default';
  assert public.zad_medicine_price_info('Panadol Extra') = '{"own_last":null,"crowd":null}'::jsonb, 'no consent, no data';
  assert not public.zad_set_medicine_crowd_share(true), 'sharing needs the scan consent first';
  assert public.zad_set_medicine_scan_consent(true);
  assert public.zad_set_medicine_crowd_share(true);
  assert public.zad_medicine_scan_state() = '{"allowed":true,"consented":true,"crowd_share":true}'::jsonb;
  assert not public.zad_set_medicine_scan_consent(false);
  assert (public.zad_medicine_scan_state() ->> 'crowd_share')::boolean = false, 'withdrawing closes the share';
  assert public.zad_set_medicine_scan_consent(true);
  begin
    perform 1 from public.zad_medicine_crowd_reports;
    assert false, 'clients never read the reports';
  exception when insufficient_privilege then null; end;
  begin
    perform public.zad_medicine_scan_ok('00000000-0000-0000-0000-0000000000a1');
    assert false, 'the edge guard is service only';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000c1"}', false);
do $$ begin
  assert not public.zad_set_medicine_scan_consent(true), 'a child never consents';
  assert public.zad_medicine_scan_state() = '{"allowed":false,"consented":false,"crowd_share":false}'::jsonb;
  begin perform public.zad_save_prescription('[{"drug":"x"}]'::jsonb); assert false; exception when insufficient_privilege then null; end;
end $$;
reset role;

-- ── the purchase hook: only opted-in, only pharmacies, never sensitive or personal ──
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
set role service_role;
do $$
declare a1 constant uuid := '00000000-0000-0000-0000-0000000000a1'; r jsonb;
  v_lines jsonb := jsonb_build_array(
    jsonb_build_object('name', 'Panadol Extra', 'quantity', 2, 'price', 80, 'to', 'pharmacy'),
    jsonb_build_object('name', 'Xanax 0.5', 'quantity', 1, 'price', 50, 'to', 'pharmacy'),
    jsonb_build_object('name', 'ضغط ماما', 'quantity', 1, 'price', 30, 'to', 'pharmacy'),
    jsonb_build_object('name', 'شامبو', 'quantity', 1, 'price', 20, 'to', 'none'));
begin
  assert (select count(*) from public.zad_medicine_scan_ok(a1) s where s) = 1, 'consented adult';
  assert not public.zad_medicine_scan_ok('00000000-0000-0000-0000-0000000000b1'), 'never consented';
  -- a1 consented but is not sharing yet
  insert into public.zad_medicine_scan_consent (user_id) values ('00000000-0000-0000-0000-0000000000a2');
  r := public.zad_record_purchase_service('00000000-0000-0000-0000-0000000000a2', jsonb_build_object(
    'id', '88888888-0000-0000-0000-000000000001', 'amount', 100, 'title', 'دوا', 'source_type', 'pharmacy',
    'merchant_name', 'صيدلية الشفاء', 'lines', v_lines));
  assert r ->> 'ok' = 'true', r::text;
  assert (select count(*) from public.zad_medicine_crowd_reports) = 0, 'not opted in, nothing shared';
  -- opted in: one report, the unit price, nothing sensitive or personal
  insert into public.zad_medicine_crowd_optins (user_id) values ('00000000-0000-0000-0000-0000000000a2');
  r := public.zad_record_purchase_service('00000000-0000-0000-0000-0000000000a2', jsonb_build_object(
    'id', '88888888-0000-0000-0000-000000000002', 'amount', 101, 'title', 'دوا', 'source_type', 'pharmacy',
    'merchant_name', 'صيدلية الشفاء', 'lines', v_lines));
  assert r ->> 'ok' = 'true', r::text;
  assert (select count(*) from public.zad_medicine_crowd_reports) = 1, 'panadol only';
  assert (select price from public.zad_medicine_crowd_reports) = 40, 'unit price: 80 for 2 boxes';
  -- a supermarket is not a pharmacy
  perform public.zad_record_purchase_service('00000000-0000-0000-0000-0000000000a2', jsonb_build_object(
    'id', '88888888-0000-0000-0000-000000000003', 'amount', 102, 'title', 'محل', 'merchant_name', 'كارفور', 'lines', v_lines));
  assert (select count(*) from public.zad_medicine_crowd_reports) = 1;
end $$;

-- ── the floor: 4 homes say nothing, the 5th makes a number; a home is one voice ──
delete from public.zad_medicine_crowd_reports;
insert into public.zad_medicine_scan_consent (user_id) values
  ('00000000-0000-0000-0000-0000000000a3'), ('00000000-0000-0000-0000-0000000000a4'),
  ('00000000-0000-0000-0000-0000000000a5'), ('00000000-0000-0000-0000-0000000000a6')
  on conflict do nothing;
insert into public.zad_medicine_crowd_reports (user_id, name_key, name, price, currency, area_key) values
  ('00000000-0000-0000-0000-0000000000a2', 'panadol extra', 'Panadol Extra', 40, 'EGP', 'القاهره'),
  ('00000000-0000-0000-0000-0000000000a3', 'panadol extra', 'Panadol Extra', 42, 'EGP', 'القاهره'),
  ('00000000-0000-0000-0000-0000000000a4', 'panadol extra', 'Panadol Extra', 44, 'EGP', 'القاهره'),
  ('00000000-0000-0000-0000-0000000000a5', 'panadol extra', 'Panadol Extra', 41, 'EGP', 'القاهره'),
  ('00000000-0000-0000-0000-0000000000a6', 'panadol extra', 'Panadol Extra', 43, 'EGP', 'القاهره'),
  ('00000000-0000-0000-0000-0000000000b1', 'panadol extra', 'Panadol Extra', 9000, 'EGP', 'القاهره');
reset role;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000a1"}', false);
set role authenticated;
do $$
declare r jsonb;
begin
  -- 4 homes (a5+a6 are one) plus an absurd outlier from b1: still below 5 homes after the trim
  r := public.zad_medicine_price_info('Panadol Extra');
  assert r -> 'crowd' = 'null'::jsonb or r -> 'crowd' is null, 'below the floor returns nothing: ' || r::text;
end $$;
reset role;
insert into public.zad_medicine_crowd_reports (user_id, name_key, name, price, currency, area_key) values
  ('00000000-0000-0000-0000-0000000000a1', 'panadol extra', 'Panadol Extra', 45, 'EGP', 'القاهره');
insert into public.zad_medicine_crowd_reports (user_id, name_key, name, price, currency, area_key)
  select u, btrim(private.zad_radar_text('Xanax 0.5mg')), 'Xanax 0.5mg', 30, 'EGP', 'القاهره'
    from unnest(array['00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2',
      '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a4',
      '00000000-0000-0000-0000-0000000000a5', '00000000-0000-0000-0000-0000000000b1']::uuid[]) u;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000a1"}', false);
set role authenticated;
do $$
declare r jsonb;
begin
  r := public.zad_medicine_price_info('panadol  EXTRA');
  assert (r -> 'crowd' ->> 'count')::int = 7 - 1, 'outlier 9000 trimmed: ' || r::text;
  assert (r -> 'crowd' ->> 'median')::numeric = 42.5, r::text;
  assert (r -> 'crowd' ->> 'high')::numeric = 45 and (r -> 'crowd' ->> 'low')::numeric = 40, r::text;
  assert r -> 'crowd' ->> 'last_date' is not null;
  assert r::text !~ '[0-9a-f]{8}-[0-9a-f]{4}-' and r::text !~ 'user|home|family|area', 'no identity, no address: ' || r::text;
  -- sensitive medicines never aggregate
  assert public.zad_medicine_price_info('Xanax 0.5mg') -> 'crowd' = 'null'::jsonb or public.zad_medicine_price_info('Xanax 0.5mg') -> 'crowd' is null;
  assert public.zad_medicine_price_info('Augmentin') -> 'crowd' is null or public.zad_medicine_price_info('Augmentin') -> 'crowd' = 'null'::jsonb, 'no reports, no number';
end $$;
reset role;
-- another city sees nothing
update public.zad_customer_profile set city = 'الاسكندرية' where user_id = '00000000-0000-0000-0000-0000000000a1';
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000a1"}', false);
set role authenticated;
do $$ begin
  assert (public.zad_medicine_price_info('Panadol Extra') -> 'crowd') is null
      or public.zad_medicine_price_info('Panadol Extra') -> 'crowd' = 'null'::jsonb, 'area level';
end $$;
reset role;

-- ── own last purchase ──
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
set role service_role;
select public.zad_record_purchase_service('00000000-0000-0000-0000-0000000000a1', jsonb_build_object(
  'id', '88888888-0000-0000-0000-000000000010', 'amount', 90, 'title', 'دوا', 'source_type', 'pharmacy',
  'merchant_name', 'صيدلية الشفاء', 'lines', jsonb_build_array(jsonb_build_object('name', 'Panadol Extra', 'quantity', 3, 'price', 90, 'to', 'pharmacy'))));
reset role;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000a1"}', false);
set role authenticated;
do $$
declare r jsonb;
begin
  r := public.zad_medicine_price_info('Panadol Extra');
  assert (r -> 'own_last' ->> 'price')::numeric = 30 and r -> 'own_last' ->> 'date' is not null, r::text;
  assert public.zad_medicine_price_info('Augmentin') -> 'own_last' is null
      or public.zad_medicine_price_info('Augmentin') -> 'own_last' = 'null'::jsonb;
end $$;

-- ── saved prescription: text only, mine only ──
do $$
declare v_id uuid;
begin
  v_id := public.zad_save_prescription('[{"drug":"Augmentin","strength":"1 g","quantity":"1","image":"AAAA"}]'::jsonb);
  assert (select count(*) from public.zad_saved_prescriptions) = 1;
  assert not (select lines::text like '%AAAA%' from public.zad_saved_prescriptions), 'only drug, strength, quantity are kept';
  begin perform public.zad_save_prescription('[]'::jsonb); assert false; exception when others then
    if sqlstate = 'P0001' then raise; end if; end;
end $$;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000a3"}', false);
do $$ begin assert (select count(*) from public.zad_saved_prescriptions) = 0, 'RLS: not mine, not seen'; end $$;
reset role;

-- ── purge: everything goes with the account ──
delete from auth.users where id in ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2');
do $$ begin
  assert not exists (select 1 from public.zad_medicine_crowd_reports where user_id in
    ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2'));
  assert not exists (select 1 from public.zad_saved_prescriptions);
  assert not exists (select 1 from public.zad_medicine_scan_consent where user_id = '00000000-0000-0000-0000-0000000000a1');
end $$;
select 'medicine_scan: ok';

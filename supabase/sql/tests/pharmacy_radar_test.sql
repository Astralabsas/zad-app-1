-- 20261223000000: consent off by default, children never share, sensitive medicines never written,
-- signals carry no person and wait before they show. Scratch only.
\set ON_ERROR_STOP on

-- a: adult, b: adult who never agrees, c: child, e: adult abroad
insert into auth.users values
  ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000b1'),
  ('00000000-0000-0000-0000-0000000000c1'), ('00000000-0000-0000-0000-0000000000e1');
insert into public.family_members (user_id, role) values ('00000000-0000-0000-0000-0000000000c1', 'child');
insert into public.zad_users (id, country, travel_country, travel_since) values
  ('00000000-0000-0000-0000-0000000000a1', 'EG', null, null),
  ('00000000-0000-0000-0000-0000000000b1', 'EG', null, null),
  ('00000000-0000-0000-0000-0000000000c1', 'EG', null, null),
  ('00000000-0000-0000-0000-0000000000e1', 'EG', 'SA', now());
insert into public.zad_customer_profile
  select id, 'القاهرة' from auth.users;
insert into public.zad_pharmacy_items (user_id, name) values
  ('00000000-0000-0000-0000-0000000000e1', 'ميكسدرين');

do $$ begin
  assert not exists (select 1 from public.ai_response_cache where cache_key like 'nearby_pois:%'), 'old Google names are purged';
  assert exists (select 1 from public.ai_response_cache where cache_key = 'other:1');
  assert public.zad_pharmacy_key('صيدلية العزبي') = public.zad_pharmacy_key('صيدليات العزبي'), 'same chain';
  assert public.zad_pharmacy_key('صيدلية العزبي') = public.zad_pharmacy_key('العزبي');
  assert public.zad_pharmacy_key('صيدلية') is null;
  assert public.zad_sensitive_medicine('Xanax 0.5mg') and public.zad_sensitive_medicine('LYRICA75') and public.zad_sensitive_medicine('الترامادول')
     and public.zad_sensitive_medicine('Cytotec') and public.zad_sensitive_medicine('حبوب منع الحمل') and public.zad_sensitive_medicine('Truvada');
  assert not public.zad_sensitive_medicine('Insulin Lantus') and not public.zad_sensitive_medicine('جلوكوفاج 500')
     and not public.zad_sensitive_medicine('Panadol Extra') and not public.zad_sensitive_medicine('كونكور 5');
end $$;

-- ── consent: off by default, only the owner flips it, a child cannot ──
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000a1"}', false);
set role authenticated;
do $$ begin
  assert public.zad_pharmacy_sharing() = '{"allowed":true,"sharing":false}'::jsonb, 'off by default';
  assert public.zad_set_pharmacy_sharing(true);
  assert (public.zad_pharmacy_sharing() ->> 'sharing')::boolean;
  begin
    perform 1 from public.zad_pharmacy_signals;
    assert false, 'clients never read the table';
  exception when insufficient_privilege then null; end;
  begin
    perform public.zad_pharmacy_signal_service('00000000-0000-0000-0000-0000000000a1', 'open', 'x', 'y');
    assert false, 'clients never write signals';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000c1"}', false);
do $$ begin
  assert not public.zad_set_pharmacy_sharing(true), 'a child never shares';
  assert public.zad_pharmacy_sharing() = '{"allowed":false,"sharing":false}'::jsonb;
end $$;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000e1"}', false);
do $$ begin assert public.zad_set_pharmacy_sharing(true); end $$;
reset role;

-- ── receipts through the purchase door ──
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
set role service_role;
do $$
declare r jsonb; v_lines jsonb := jsonb_build_array(
  jsonb_build_object('name', 'Lantus Solostar', 'quantity', 1, 'to', 'pharmacy'),
  jsonb_build_object('name', 'Xanax 0.5', 'quantity', 1, 'to', 'pharmacy'),
  jsonb_build_object('name', 'ضغط ماما', 'quantity', 1, 'to', 'pharmacy'),
  jsonb_build_object('name', 'شامبو', 'quantity', 1, 'to', 'none'));
begin
  -- never agreed
  r := public.zad_record_purchase_service('00000000-0000-0000-0000-0000000000b1', jsonb_build_object(
    'id', '77777777-0000-0000-0000-000000000001', 'amount', 10, 'title', 'دوا', 'source_type', 'pharmacy',
    'merchant_name', 'صيدلية الشفاء', 'lines', v_lines));
  assert r ->> 'ok' = 'true', r::text;
  assert (select count(*) from public.zad_pharmacy_signals) = 0, 'no consent, no signal';
  -- abroad: the profile city is not where they bought
  perform public.zad_record_purchase_service('00000000-0000-0000-0000-0000000000e1', jsonb_build_object(
    'id', '77777777-0000-0000-0000-000000000002', 'amount', 11, 'title', 'دوا', 'source_type', 'pharmacy',
    'merchant_name', 'صيدلية الشفاء', 'lines', v_lines));
  assert (select count(*) from public.zad_pharmacy_signals) = 0, 'no city guess while travelling';
  -- a supermarket is not a pharmacy
  perform public.zad_record_purchase_service('00000000-0000-0000-0000-0000000000a1', jsonb_build_object(
    'id', '77777777-0000-0000-0000-000000000003', 'amount', 12, 'title', 'محل', 'merchant_name', 'كارفور', 'lines', v_lines));
  assert (select count(*) from public.zad_pharmacy_signals) = 0;
  r := public.zad_record_purchase_service('00000000-0000-0000-0000-0000000000a1', jsonb_build_object(
    'id', '77777777-0000-0000-0000-000000000004', 'amount', 13, 'title', 'دوا', 'source_type', 'pharmacy',
    'merchant_name', 'صيدلية الشفاء', 'lines', v_lines));
  assert r ->> 'ok' = 'true', r::text;
end $$;
do $$
declare s public.zad_pharmacy_signals;
begin
  assert (select count(*) from public.zad_pharmacy_signals) = 1, 'insulin only: no sensitive, personal or non-medicine line';
  select * into s from public.zad_pharmacy_signals;
  assert s.kind = 'sold' and s.medicine_name = 'Lantus Solostar' and s.pharmacy_name = 'صيدلية الشفاء';
  assert s.week = date_trunc('week', now() at time zone 'utc')::date, 'week only';
  assert s.visible_on >= (now() at time zone 'utc')::date + 3, 'delayed by days';
  assert not exists (select 1 from information_schema.columns where table_name = 'zad_pharmacy_signals'
                      and (column_name ~ 'user|price|amount' or data_type like 'timestamp%')), 'no person, price or clock';
  -- hidden until the delay passes
  assert jsonb_array_length(public.zad_pharmacy_signals_read('القاهرة', array['الشفاء'], null, 'lantus') -> 'medicine') = 0;
end $$;

-- ── buttons and arrival ──
do $$
declare a constant uuid := '00000000-0000-0000-0000-0000000000a1'; r jsonb;
begin
  assert public.zad_pharmacy_signal_service(a, 'found', 'صيدلية النور', 'القاهرة', 'Concor 5', null, true) ->> 'ok' = 'true';
  assert public.zad_pharmacy_signal_service(a, 'found', 'صيدلية النور', 'القاهرة', 'ترامادول') ->> 'reason' = 'sensitive';
  assert public.zad_pharmacy_signal_service(a, 'found', 'صيدلية النور', 'القاهرة', null) ->> 'reason' = 'bad_input';
  assert public.zad_pharmacy_signal_service(a, 'sold', 'صيدلية النور', 'القاهرة', 'Concor') ->> 'ok' = 'false', 'sold comes from receipts only';
  -- from a map or an arrival: the name is not kept
  assert public.zad_pharmacy_signal_service(a, 'open', 'Google Pharmacy', 'القاهرة', null, 'ChIJ123', false) ->> 'ok' = 'true';
  assert public.zad_pharmacy_signal_service(a, 'visited', 'صيدلية سيف', 'القاهرة') ->> 'ok' = 'true';
  assert not exists (select 1 from public.zad_pharmacy_signals where kind in ('open', 'visited') and pharmacy_name is not null);
  assert public.zad_pharmacy_signal_service('00000000-0000-0000-0000-0000000000b1', 'open', 'x pharmacy', 'القاهرة') ->> 'reason' = 'not_sharing';
  assert public.zad_pharmacy_signal_service('00000000-0000-0000-0000-0000000000c1', 'visited', 'x pharmacy', 'القاهرة') ->> 'reason' = 'not_sharing';
end $$;
reset role;
update public.zad_pharmacy_signals set visible_on = (now() at time zone 'utc')::date;
set role service_role;
do $$
declare r jsonb;
begin
  r := public.zad_pharmacy_signals_read('القاهره', array['صيدلية الشفاء', 'سيف', 'other'], array[null, null, 'ChIJ123'], 'lantus');
  assert r -> 'medicine' -> 0 ->> 'pharmacy' = 'صيدلية الشفاء' and r -> 'medicine' -> 0 ->> 'week' is not null, r::text;
  assert exists (select 1 from jsonb_array_elements(r -> 'matches') m where m ->> 'i' = '0' and m ->> 'kind' = 'sold'), r::text;
  assert exists (select 1 from jsonb_array_elements(r -> 'matches') m where m ->> 'i' = '1' and m ->> 'kind' = 'visited'), r::text;
  assert exists (select 1 from jsonb_array_elements(r -> 'matches') m where m ->> 'i' = '2' and m ->> 'kind' = 'open'), r::text;
  -- without asking for a medicine, no medicine signal comes back
  r := public.zad_pharmacy_signals_read('القاهرة', array['صيدلية الشفاء']);
  assert r -> 'matches' = '[]'::jsonb and r -> 'medicine' = '[]'::jsonb, r::text;
  assert public.zad_pharmacy_signals_read('الاسكندرية', array['صيدلية الشفاء'], null, 'lantus') -> 'medicine' = '[]'::jsonb, 'city level';
end $$;

-- ── quota ──
do $$
declare a constant uuid := '00000000-0000-0000-0000-0000000000a1';
begin
  assert public.zad_places_quota_take('hours', 2, a, 1);
  assert not public.zad_places_quota_take('hours', 2, a, 1), 'per account';
  assert public.zad_places_quota_take('hours', 2, '00000000-0000-0000-0000-0000000000b1', 1);
  assert not public.zad_places_quota_take('hours', 2), 'the whole app';
  assert (select count(*) from public.zad_travel_medicine_candidates()) = 1, 'the traveller with a medicine';
end $$;
reset role;

-- stopping stops new signals
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-0000000000a1"}', false);
set role authenticated;
do $$ begin assert not public.zad_set_pharmacy_sharing(false); end $$;
reset role;
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
set role service_role;
do $$ begin
  assert public.zad_pharmacy_signal_service('00000000-0000-0000-0000-0000000000a1', 'open', 'x pharmacy', 'القاهرة') ->> 'reason' = 'not_sharing';
end $$;
reset role;

select 'pharmacy_radar_test: ok' as result;

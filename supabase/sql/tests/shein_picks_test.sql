-- zad_shein_picks / zad_shein_picks_for / zad_shein_products (20261129150000). Scratch only:
--   psql < scratch_scaffold.sql ; psql < 20261112090000_shein_gulf_offers.sql ; psql < 20261129155000_shein_picks.sql ; psql < 20261129160000_shein_offers_any_country.sql ; psql < this
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

-- the live column/table the function reads (the scaffold's zad_users carries only id and currency)
alter table public.zad_users add column if not exists country text;
create table if not exists public.zad_home_state (
  user_id uuid primary key, state jsonb not null default '{}'::jsonb);

begin;
do $$
declare
  fr uuid := gen_random_uuid(); sa uuid := gen_random_uuid(); ae uuid := gen_random_uuid(); eg uuid := gen_random_uuid(); nul uuid := gen_random_uuid();
  r jsonb; ids text[]; ONE constant text := 'https://onelink.shein.com/60/67x9gydalfpz?ismg_ol=4TYBWTPjnSB_01_KOC-C';
begin
  assert (select relrowsecurity from pg_class where oid = 'public.zad_shein_products'::regclass), 'rls off';
  assert has_table_privilege('authenticated', 'public.zad_shein_products', 'select'), 'customers cannot read';
  assert not has_table_privilege('authenticated', 'public.zad_shein_products', 'insert'), 'customers write catalog';
  assert not has_table_privilege('anon', 'public.zad_shein_products', 'select'), 'anon reads catalog';
  assert not has_function_privilege('authenticated', 'public.zad_shein_picks_for(uuid,int)', 'execute'), 'customers can pick for anyone';
  assert not has_function_privilege('anon', 'public.zad_shein_picks(int)', 'execute'), 'anon calls picks';
  assert has_function_privilege('authenticated', 'public.zad_shein_picks(int)', 'execute'), 'customers cannot call picks';
  assert (select count(*) from public.zad_shein_products) = 5, 'seed missing';

  insert into public.zad_users (id, country) values (sa, 'SA'), (ae, 'ae'), (eg, 'EG'), (nul, null);
  insert into public.zad_home_state (user_id, state)
    values (eg, '{"pantry":{"running_out":[{"name":"علب حفظ"}]}}'::jsonb);

  -- no dashboard link at all yet: nothing to earn on, nothing shown
  r := public.zad_shein_picks_for(eg, 8);
  assert r = jsonb_build_object('ok', true, 'country', 'EG', 'items', '[]'::jsonb), 'items without an affiliate link: ' || r::text;

  insert into public.zad_users (id, country) values (fr, 'FR');
  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries, created_at)
    values ('لوحة السعودية', ONE, '4559428113', array['SA'], now() - interval '3 hours');

  -- Egypt: global products, needed first, through the customer-facing RPC
  perform set_config('request.jwt.claims', json_build_object('sub', eg, 'role', 'authenticated')::text, true);
  set local role authenticated;
  r := public.zad_shein_picks(8);
  reset role;
  assert (r ->> 'ok')::boolean and r ->> 'country' = 'EG', 'eg shape: ' || r::text;
  assert jsonb_array_length(r -> 'items') = 5, 'eg gets the global catalog';
  assert (r #>> '{items,0,title}') = 'علب تخزين للمطبخ' and (r #>> '{items,0,reason}') = 'needed', 'needed first: ' || r::text;
  assert (select count(*) from jsonb_array_elements(r -> 'items') i where i ->> 'reason' = 'needed') = 1, 'only one needed';
  select array_agg(i ->> 'title' order by o) into ids from jsonb_array_elements(r -> 'items') with ordinality t(i, o);
  assert ids = array['علب تخزين للمطبخ','طقم مفارش سرير','فستان صيفي مشجر','ملابس أطفال قطن','منظم أدراج'], 'trending order after needed: ' || ids::text;
  assert (r #>> '{items,1,reason}') = 'trending', 'trending reason';
  assert (r #>> '{items,0,web_url}') = ONE and (r #>> '{items,0,app_url}') = ONE, 'only an SA link exists, EG falls back to it: ' || r::text;
  assert r #> '{items,0}' ?& array['id','title','image_url','price','currency','reason','web_url','app_url'], 'contract keys';
  assert jsonb_array_length(public.zad_shein_picks_for(eg, 2) -> 'items') = 2, 'limit';

  -- unknown country: still gets the global catalog, country comes back empty
  r := public.zad_shein_picks_for(nul, 8);
  assert r ->> 'country' = '' and jsonb_array_length(r -> 'items') = 5, 'unknown country: ' || r::text;

  -- the CHECK takes any ISO country and ALL, and still refuses junk
  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries, created_at)
    values ('لوحة مصر', 'https://onelink.shein.com/60/egegegeg', '4559428113', array['EG'], now() - interval '2 hours'),
           ('لوحة عالمية', 'https://onelink.shein.com/60/allallall', '4559428113', array['ALL'], now() - interval '1 hour');
  begin
    insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries)
      values ('x', 'https://onelink.shein.com/60/bad1bad1', '4559428113', array['EGY']);
    raise exception 'junk country kept';
  exception when check_violation then null; end;
  begin
    insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries)
      values ('x', 'https://onelink.shein.com/60/bad2bad2', '4559428113', array[]::text[]);
    raise exception 'empty countries kept';
  exception when check_violation then null; end;
  -- link order: the customer's country, then ALL, then the newest
  assert public.zad_shein_picks_for(eg, 8) #>> '{items,0,web_url}' = 'https://onelink.shein.com/60/egegegeg', 'eg takes the eg link';
  assert public.zad_shein_picks_for(sa, 8) #>> '{items,0,web_url}' = ONE, 'sa takes the sa link over a newer ALL';
  assert public.zad_shein_picks_for(fr, 8) #>> '{items,0,web_url}' = 'https://onelink.shein.com/60/allallall', 'fr takes ALL';
  assert public.zad_shein_picks_for(nul, 8) #>> '{items,0,web_url}' = 'https://onelink.shein.com/60/allallall', 'unknown country takes ALL';

  -- a country with its own products gets those, not the global ones; its own link wins
  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries)
    values ('لوحة الإمارات', 'https://onelink.shein.com/60/aeaeaeae', '4559428113', array['AE']);
  insert into public.zad_shein_products (title, country, trending_rank) values ('منتج إماراتي', 'AE', 1);
  r := public.zad_shein_picks_for(ae, 8);
  assert r ->> 'country' = 'AE' and jsonb_array_length(r -> 'items') = 1 and (r #>> '{items,0,title}') = 'منتج إماراتي'
    and (r #>> '{items,0,web_url}') like 'https://onelink.shein.com/60/aeaeaeae%', 'ae own products and link: ' || r::text;
  -- and nobody else sees it
  assert not exists (select 1 from jsonb_array_elements(public.zad_shein_picks_for(sa, 8) -> 'items') i where i ->> 'title' = 'منتج إماراتي'), 'ae product leaked';
  assert jsonb_array_length(public.zad_shein_picks_for(sa, 8) -> 'items') = 5, 'sa falls back to global';

  -- a product's own dashboard link beats the country's; an inactive product disappears
  update public.zad_shein_products set affiliate_url = 'https://onelink.shein.com/60/own1own1' where title = 'منظم أدراج';
  update public.zad_shein_products set is_active = false where title = 'فستان صيفي مشجر';
  r := public.zad_shein_picks_for(sa, 8);
  assert jsonb_array_length(r -> 'items') = 4, 'inactive dropped';
  assert (select i ->> 'web_url' from jsonb_array_elements(r -> 'items') i where i ->> 'title' = 'منظم أدراج') = 'https://onelink.shein.com/60/own1own1', 'own link';
  begin
    update public.zad_shein_products set affiliate_url = 'https://ar.shein.com/p-1.html?aff_id=1';
    raise exception 'plain product link kept';
  exception when check_violation then null; end;

  -- no caller, no picks
  perform set_config('request.jwt.claims', '{}', true);
  assert public.zad_shein_picks(8) ->> 'ok' = 'false', 'unauthenticated call answered';
end $$;
rollback;
\echo shein_picks_test: all checks passed

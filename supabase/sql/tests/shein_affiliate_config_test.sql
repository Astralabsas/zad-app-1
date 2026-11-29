-- zad_shein_affiliate_config + shein_affiliate_url + raw_url in zad_shein_picks_for (20261129170000). Scratch only:
--   scratch_scaffold.sql ; 20261112090000 ; 20261129155000 ; 20261129160000 ; 20261129170000 ; this
-- The templates below are test fixtures with a made-up host, not SHEIN parameter names.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

alter table public.zad_users add column if not exists country text;
create table if not exists public.zad_home_state (
  user_id uuid primary key, state jsonb not null default '{}'::jsonb);

begin;
do $$
declare
  eg uuid := gen_random_uuid(); sa uuid := gen_random_uuid(); fr uuid := gen_random_uuid(); nul uuid := gen_random_uuid();
  RAW constant text := 'https://ar.shein.com/pdsearch/فستان-وردي/?a=1&b=2';
  r jsonb;
begin
  -- placeholders only after the migration, and customers cannot read them
  assert (select count(*) from public.zad_shein_affiliate_config where link_template = 'REPLACE_ME' and store_code = 'REPLACE_ME') = 3, 'placeholder seeds';
  assert (select array_agg(country order by country) from public.zad_shein_affiliate_config) = array['ALL','EG','SA'], 'seed countries';
  assert not has_table_privilege('authenticated', 'public.zad_shein_affiliate_config', 'select'), 'customers read config';
  assert not has_table_privilege('anon', 'public.zad_shein_affiliate_config', 'select'), 'anon reads config';
  assert not has_function_privilege('authenticated', 'public.shein_affiliate_url(text,text)', 'execute'), 'customers compose links';
  assert has_function_privilege('service_role', 'public.shein_affiliate_url(text,text)', 'execute'), 'service cannot compose';

  -- REPLACE_ME everywhere: no link, never a half-built one
  assert public.shein_affiliate_url('EG', RAW) is null, 'placeholder gave a link';
  assert public.shein_affiliate_url(null, RAW) is null, 'unknown country placeholder gave a link';

  -- the owner's values (fixtures)
  update public.zad_shein_affiliate_config set store_code = 'EGCODE', link_template = 'https://aff.example/go?c={store_code}&u={url}' where country = 'EG';
  update public.zad_shein_affiliate_config set store_code = 'ALLCODE', link_template = 'https://aff.example/all/{store_code}?u={url}' where country = 'ALL';
  -- url is encoded (Arabic as UTF-8 bytes, ? & =), the store code is not
  assert public.shein_affiliate_url('EG', RAW) =
    'https://aff.example/go?c=EGCODE&u=https%3A%2F%2Far.shein.com%2Fpdsearch%2F%D9%81%D8%B3%D8%AA%D8%A7%D9%86-%D9%88%D8%B1%D8%AF%D9%8A%2F%3Fa%3D1%26b%3D2',
    'eg template: ' || coalesce(public.shein_affiliate_url('EG', RAW), 'null');
  assert public.shein_affiliate_url('eg', RAW) = public.shein_affiliate_url('EG', RAW), 'country is case-insensitive';
  -- SA still a placeholder, unknown and other countries: the ALL row
  assert public.shein_affiliate_url('SA', RAW) like 'https://aff.example/all/ALLCODE?u=https%3A%2F%2Far.shein.com%2F%', 'sa falls to ALL';
  assert public.shein_affiliate_url(null, RAW) like 'https://aff.example/all/ALLCODE?u=%', 'unknown falls to ALL';
  assert public.shein_affiliate_url('FR', RAW) like 'https://aff.example/all/ALLCODE?u=%', 'fr falls to ALL';
  -- only SHEIN pages, https, no spaces tricks
  assert public.shein_affiliate_url('EG', 'https://evil.example/p') is null, 'non-shein host';
  assert public.shein_affiliate_url('EG', 'http://ar.shein.com/p-1.html') is null, 'http';
  assert public.shein_affiliate_url('EG', 'https://shein.com.evil.example/p') is null, 'lookalike host';
  assert public.shein_affiliate_url('EG', null) is null, 'null url';
  -- an inactive row does not count; ALL gone = no link
  update public.zad_shein_affiliate_config set is_active = false where country = 'EG';
  assert public.shein_affiliate_url('EG', RAW) like 'https://aff.example/all/%', 'inactive eg row used';
  update public.zad_shein_affiliate_config set is_active = false where country = 'ALL';
  assert public.shein_affiliate_url('EG', RAW) is null, 'no row = no link';
  update public.zad_shein_affiliate_config set is_active = true;
  -- the table refuses a half-built template
  begin
    update public.zad_shein_affiliate_config set link_template = 'http://aff.example/{url}' where country = 'SA';
    raise exception 'http template kept';
  exception when check_violation then null; end;
  begin
    update public.zad_shein_affiliate_config set link_template = 'https://aff.example/{whatever}' where country = 'SA';
    raise exception 'unknown placeholder kept';
  exception when check_violation then null; end;
  begin
    update public.zad_shein_affiliate_config set link_template = 'https://aff.example/fixed' where country = 'SA';
    raise exception 'template without placeholder kept';
  exception when check_violation then null; end;

  -- picks: a product with only a raw_url gets the composed link (per the customer's country); an onelink offer wins
  insert into public.zad_users (id, country) values (eg, 'EG'), (sa, 'SA'), (fr, 'FR'), (nul, null);
  update public.zad_shein_products set is_active = false;
  insert into public.zad_shein_products (title, country, trending_rank, raw_url) values ('بحث فستان', 'ALL', 1, RAW);
  insert into public.zad_shein_products (title, country, trending_rank) values ('من غير رابط', 'ALL', 2);
  r := public.zad_shein_picks_for(eg, 8);
  assert jsonb_array_length(r -> 'items') = 1 and (r #>> '{items,0,web_url}') like 'https://aff.example/go?c=EGCODE&u=https%3A%2F%2Far.shein.com%2F%', 'eg composed: ' || r::text;
  assert (r #>> '{items,0,app_url}') = (r #>> '{items,0,web_url}'), 'app_url follows';
  assert (public.zad_shein_picks_for(fr, 8) #>> '{items,0,web_url}') like 'https://aff.example/all/ALLCODE?u=%', 'fr composed from ALL';
  assert (public.zad_shein_picks_for(nul, 8) #>> '{items,0,web_url}') like 'https://aff.example/all/ALLCODE?u=%', 'unknown composed from ALL';
  update public.zad_shein_affiliate_config set store_code = 'REPLACE_ME', link_template = 'REPLACE_ME';
  assert public.zad_shein_picks_for(eg, 8) -> 'items' = '[]'::jsonb, 'placeholder config leaks no item';
  update public.zad_shein_affiliate_config set store_code = 'EGCODE', link_template = 'https://aff.example/go?c={store_code}&u={url}' where country = 'EG';
  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries)
    values ('لوحة', 'https://onelink.shein.com/60/boardlink', '4559428113', array['ALL']);
  assert (public.zad_shein_picks_for(eg, 8) #>> '{items,0,web_url}') like 'https://onelink.shein.com/60/boardlink%', 'onelink keeps priority';
end $$;
rollback;
\echo shein_affiliate_config_test: all checks passed

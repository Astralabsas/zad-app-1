-- 20261231830000: Gulf + Turkey seeds and the widened country check. Scratch only:
--   scratch_scaffold ; 20261112090000_shein_gulf_offers ; 20261231820000 ; 20261231830000 ; this
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
begin;
do $$
declare c text;
begin
  foreach c in array array['AE', 'KW', 'QA', 'BH', 'OM', 'TR', 'EG', 'SA'] loop
    assert exists (select 1 from public.zad_popular_stores where country = c and is_active), c || ' has no stores';
  end loop;
  assert (select count(*) from public.zad_popular_stores where country = 'TR') = 6, 'TR seed';
  assert (select count(*) from public.zad_popular_stores where country = 'EG') = 5, 'EG seed changed';
  assert not exists (select 1 from public.zad_popular_stores where url ~ '[?#]'), 'seed url carries a parameter';
  assert not exists (select 1 from public.zad_popular_stores where country in ('KW','QA','BH','OM') and store_key in ('amazon','noon')), 'uncertain store seeded';
  insert into public.zad_trending_pages (country, source, kind, handle, name, url) values ('TR', 'tiktok', 'hashtag', 'indirim', 'indirim', 'https://www.tiktok.com/tag/indirim');
  begin
    insert into public.zad_popular_stores (country, store_key, name, url) values ('US', 'a1', 'x', 'https://x.example.com/');
    assert false, 'US accepted';
  exception when check_violation then null; end;
  begin
    insert into public.zad_trending_pages (country, source, kind, handle, name, url) values ('US', 'tiktok', 'hashtag', 'abc', 'abc', 'https://x.example.com/');
    assert false, 'US trending accepted';
  exception when check_violation then null; end;
end $$;
rollback;

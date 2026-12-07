-- zad_popular_stores / zad_trending_pages (20261231820000). Scratch only:
--   psql < scratch_scaffold.sql ; psql < 20261112090000_shein_gulf_offers.sql ; psql < 20261231820000_popular_stores_trending.sql ; psql < this
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

begin;
do $$
declare t text;
begin
  foreach t in array array['zad_popular_stores', 'zad_trending_pages'] loop
    assert (select relrowsecurity from pg_class where oid = ('public.' || t)::regclass), t || ' rls off';
    assert has_table_privilege('authenticated', 'public.' || t, 'select'), t || ' customers cannot read';
    assert not has_table_privilege('authenticated', 'public.' || t, 'insert'), t || ' customers insert';
    assert not has_table_privilege('authenticated', 'public.' || t, 'update'), t || ' customers update';
    assert not has_table_privilege('authenticated', 'public.' || t, 'delete'), t || ' customers delete';
    assert not has_table_privilege('anon', 'public.' || t, 'select'), t || ' anon reads';
    assert has_table_privilege('service_role', 'public.' || t, 'insert'), t || ' service cannot write';
  end loop;
  assert (select count(*) from public.zad_popular_stores where country = 'EG') = 5, 'EG seed';
  assert (select count(*) from public.zad_popular_stores where country = 'SA') = 4, 'SA seed';
  assert not exists (select 1 from public.zad_popular_stores where url ~ '[?#]'), 'seed url carries a parameter';
  assert (select count(*) from public.zad_popular_stores where affiliate_network = 'shein') = 2, 'shein rows';
  assert (select url from public.zad_popular_stores where country = 'EG' and store_key = 'amazon') = 'https://www.amazon.eg/', 'amazon eg';
  -- seed is idempotent
  insert into public.zad_popular_stores (country, store_key, name, url) values ('EG', 'amazon', 'x', 'https://x.example.com/')
    on conflict (country, store_key) do nothing;
  assert (select name from public.zad_popular_stores where country = 'EG' and store_key = 'amazon') = 'Amazon', 'seed overwritten';
  -- country and url shape
  begin
    insert into public.zad_popular_stores (country, store_key, name, url) values ('TR', 'a1', 'x', 'https://x.example.com/');
    assert false, 'TR accepted';
  exception when check_violation then null; end;
  begin
    insert into public.zad_popular_stores (country, store_key, name, url) values ('EG', 'a2', 'x', 'https://x.example.com/?tag=1');
    assert false, 'query param accepted';
  exception when check_violation then null; end;
  begin
    insert into public.zad_trending_pages (country, source, kind, handle, name, url) values ('EG', 'facebook', 'hashtag', 'abc', 'abc', 'https://x.example.com/');
    assert false, 'source accepted';
  exception when check_violation then null; end;
  insert into public.zad_trending_pages (country, source, kind, handle, name, url) values ('SA', 'tiktok', 'hashtag', 'عروض', 'عروض', 'https://www.tiktok.com/tag/x');
  begin
    insert into public.zad_trending_pages (country, source, kind, handle, name, url) values ('SA', 'tiktok', 'hashtag', 'عروض', 'عروض', 'https://www.tiktok.com/tag/x');
    assert false, 'duplicate accepted';
  exception when unique_violation then null; end;
end $$;
rollback;

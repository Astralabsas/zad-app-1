-- The freshness gate on the deals page (migration 20261202190000), on a scratch database:
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/deals_scaffold.sql
--   psql < supabase/sql/tests/store_deals_search_scaffold.sql
--   psql < supabase/sql/tests/deal_reports_scaffold.sql
--   psql < supabase/sql/tests/deals_freshness_scaffold.sql
--   psql < supabase/migrations/20261025234500_deals.sql
--   psql < supabase/migrations/20261026013500_store_deals_search.sql
--   psql < supabase/migrations/20261026171500_deal_seed_stores.sql
--   psql < supabase/migrations/20261026183500_deal_buttons.sql
--   psql < supabase/migrations/20261103170000_deal_reports.sql
--   psql < supabase/migrations/20261103210000_deals_automatic.sql
--   psql < supabase/migrations/20261104210000_deal_codes_and_more_stores.sql
--   psql < supabase/migrations/20261104223000_my_deals_page.sql
--   psql < supabase/migrations/20261106101700_deal_page_previews.sql
--   psql < supabase/migrations/20261202190000_my_deals_freshness_gate.sql
--   psql < supabase/sql/tests/deals_freshness_test.sql
--
-- Raises on the first failed check; each passing one prints "ok:".

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
\o /dev/null
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.fresh(p_item text, p_kind text, p_url text, p_until timestamptz default null) returns boolean
language sql as $$ select public.zad_deal_fresh(p_item, p_kind, p_url, p_until, '2026-12-02 12:00:00+00') $$;

-- The rule itself.
select pg_temp.check(not pg_temp.fresh('بطاطس زنجر', 'search', 'https://arabicmenu.net/kfc-egypt-menu'), 'the live bad row: unknown site, no end date');
select pg_temp.check(pg_temp.fresh('زيت', 'search', 'https://www.talabat.com/egypt/kfc'), 'a subdomain of a known app');
select pg_temp.check(pg_temp.fresh('زيت', 'search', 'https://Carrefouregypt.com:443/ar/p/1?img=2020'), 'a store domain; the query is not read');
select pg_temp.check(not pg_temp.fresh('زيت', 'search', 'https://eviltalabat.com/x'), 'a lookalike domain');
select pg_temp.check(not pg_temp.fresh('زيت', 'search', 'https://talabat.com.evil.net/x'), 'a trusted name as a subdomain of another site');
select pg_temp.check(not pg_temp.fresh('زيت', 'search', 'https://talabat.com@evil.net/x'), 'userinfo');
select pg_temp.check(not pg_temp.fresh('زيت', 'search', 'https://talabat.com:8443/x'), 'another port');
select pg_temp.check(not pg_temp.fresh('زيت', 'search', 'http://talabat.com/x'), 'not https');
select pg_temp.check(not pg_temp.fresh('زيت', 'youtube', 'https://youtube.com/watch'), 'youtube is not trusted on its own');
select pg_temp.check(not pg_temp.fresh('زيت', 'tiktok', null), 'no link, untrusted kind');
select pg_temp.check(pg_temp.fresh('زيت', k, null), 'trusted kind: ' || k)
  from unnest(array['flyer', 'partner', 'receipt', 'email', 'instagram']) k;
select pg_temp.check(pg_temp.fresh('زيت', 'search', 'https://example.com/a', '2026-12-02 00:00:00+00'), 'ends today');
select pg_temp.check(not pg_temp.fresh('زيت', 'flyer', 'https://example.com/a', '2026-12-01 23:00:00+00'), 'ended yesterday, even from a flyer');
select pg_temp.check(not pg_temp.fresh('عرض رمضان 2024', 'flyer', null, '2027-01-01'), 'old year in the name beats everything');
select pg_temp.check(not pg_temp.fresh('عروض ٢٠٢٣', 'partner', null), 'old year in Arabic digits');
select pg_temp.check(not pg_temp.fresh('زيت', 'search', 'https://talabat.com/offers-2024', '2027-01-01'), 'old year in the path');
select pg_temp.check(not pg_temp.fresh('زيت', 'search', 'https://talabat.com/%D9%A2%D9%A0%D9%A2%D9%A4', '2027-01-01'), 'old year percent-encoded');
select pg_temp.check(pg_temp.fresh('زيت', 'flyer', 'https://example.com/offers-2024'), 'a trusted source''s path is not read');
select pg_temp.check(pg_temp.fresh('زيت', 'search', 'https://talabat.com/bad%zz'), 'a broken encoding does not fail the read');
select pg_temp.check(pg_temp.fresh('زيت', 'search', 'https://talabat.com/٢٠٢٣%zz'), 'broken encoding: the path is read still encoded, as in TS');
select pg_temp.check(pg_temp.fresh(n, 'flyer', null), 'not a year: ' || n)
  from unnest(array['مكواة 2000 وات', 'باور بانك 2020mAh', 'تلاجة بـ 2024', 'تلاجة 2024 جنيه', 'TV EGP 2024',
                    'السعر: ٢٠٢٤', 'موديل X2024', 'خصم 2024.50', 'عروض 2026', 'عبوة 2015 جم', 'فرن 2009']) n;
select pg_temp.check(not pg_temp.fresh(n, 'flyer', null), 'a year: ' || n)
  from unnest(array['منيو 2025', 'عروض 2024 جملة', 'كتاب 2024', 'مجلة (2023)']) n;

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_deal_fresh(text,text,text,timestamptz,timestamptz)', 'execute'), 'the gate is not callable by users');
select pg_temp.check(has_function_privilege('authenticated', 'public.zad_my_deals()', 'execute')
  and not has_function_privilege('anon', 'public.zad_my_deals()', 'execute'), 'zad_my_deals keeps its grants');

-- Through the page.
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000e1');
insert into public.zad_users (id, currency, country) values ('00000000-0000-0000-0000-0000000000e1', 'EGP', 'EG');
insert into public.zad_deals (country, store, item_name, price, currency, source_kind, source_url, valid_until, confidence, expires_at) values
  ('EG', 'كنتاكي', 'بطاطس زنجر', 13, 'EGP', 'search', 'https://arabicmenu.net/kfc-egypt-menu', null, 0.5, now() + interval '3 days'),
  ('EG', 'طلبات', 'رز', 30, 'EGP', 'search', 'https://www.talabat.com/egypt/rice', null, 0.5, now() + interval '3 days'),
  ('EG', 'كارفور', 'سكر', 31, 'EGP', 'flyer', 'https://example.com/flyer', null, 0.9, now() + interval '3 days'),
  ('EG', 'محل', 'شاي', 40, 'EGP', 'search', 'https://example.com/tea', now() + interval '2 days', 0.5, now() + interval '3 days');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', false);
set role authenticated;
select pg_temp.check((select array_agg(d ->> 'item_name' order by d ->> 'item_name')
    from jsonb_array_elements(public.zad_my_deals() -> 'deals') d) = array['رز', 'سكر', 'شاي'],
  'the page drops only the bad row');
reset role;
select pg_temp.check((select count(*) from public.zad_deals) = 4, 'nothing is deleted');

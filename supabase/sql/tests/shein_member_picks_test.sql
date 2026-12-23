-- zad_shein_member_picks (20261231600000): منتجات العميل نفسه الأول، بلينك لوحة بلده وفئته، وتركيا والطفل فاضيين. Scratch only:
--   scratch_scaffold.sql ; 20261112090000 ; 20261129155000 ; 20261129160000 ; 20261129170000 ; 20261231600000 ; 20261233700000 ; this
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

alter table public.zad_users add column if not exists country text;
create table if not exists public.zad_home_state (
  user_id uuid primary key, state jsonb not null default '{}'::jsonb);
-- the real one is 20261128190000 (visibility matrix); here only the answer matters.
create or replace function public.zad_is_minor_user(p_who uuid) returns boolean language sql stable as
  $$ select p_who = '00000000-0000-0000-0000-000000000001'::uuid $$;

begin;
do $$
declare
  eg uuid := gen_random_uuid(); sa uuid := gen_random_uuid(); tr uuid := gen_random_uuid();
  other uuid := gen_random_uuid(); kid uuid := '00000000-0000-0000-0000-000000000001';
  ALL_ constant text := 'https://onelink.shein.com/60/allall';
  SAHOME constant text := 'https://onelink.shein.com/60/sahome';
  SABEAUTY constant text := 'https://onelink.shein.com/60/sabeauty';
  r jsonb;
begin
  assert not has_table_privilege('authenticated', 'public.zad_shein_member_picks', 'select'), 'customers read picks directly';
  assert not has_table_privilege('anon', 'public.zad_shein_member_picks', 'select'), 'anon reads picks';
  assert (select relrowsecurity from pg_class where oid = 'public.zad_shein_member_picks'::regclass), 'rls off';

  insert into auth.users (id) values (eg), (sa), (tr), (other), (kid);
  insert into public.zad_users (id, country) values (eg, 'EG'), (sa, 'SA'), (tr, 'TR'), (other, 'EG'), (kid, 'EG');

  insert into public.zad_shein_member_picks (user_id, page_url, title, image_url, price, currency, signal, expires_at)
    values (eg, 'https://www.shein.com/a-p-1.html', 'ستارة', 'https://img.ltwebstatic.com/a.jpg', 120, 'EGP', 'shopping', now() + interval '3 days'),
           (eg, 'https://www.shein.com/b-p-2.html', 'منظم', null, null, null, 'trending', now() + interval '3 days'),
           (eg, 'https://www.shein.com/old-p-3.html', 'قديم', null, null, null, 'liked', now() - interval '1 hour'),
           (sa, 'https://www.shein.com/c-p-4.html', 'مفرش', null, null, null, 'needed', now() + interval '3 days'),
           (tr, 'https://www.shein.com/d-p-5.html', 'تركيا', null, null, null, 'liked', now() + interval '3 days'),
           (kid, 'https://www.shein.com/e-p-6.html', 'طفل', null, null, null, 'liked', now() + interval '3 days');

  -- no dashboard link in anyone's country: nothing to earn on, nothing shown (the catalog's seed has no link either)
  assert public.zad_shein_picks_for(eg, 8) -> 'items' = '[]'::jsonb, 'items without a dashboard link: ' || (public.zad_shein_picks_for(eg, 8))::text;

  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries, category)
    values ('عالمي', ALL_, '4559428113', array['ALL'], 'fashion_home');
  r := public.zad_shein_picks_for(eg, 8);
  -- own picks first (shopping before trending), the link is the dashboard offer, never the product page, the expired one is gone
  assert r #>> '{items,0,title}' = 'ستارة', 'first: ' || r::text;
  assert r #>> '{items,0,reason}' = 'needed', 'shopping reads as needed';
  assert r #>> '{items,0,web_url}' = ALL_, 'link is the dashboard offer';
  assert r #>> '{items,1,title}' = 'منظم' and r #>> '{items,1,reason}' = 'trending', 'second: ' || r::text;
  -- the product page is for the server (picture and title, or the off-by-default product link); the link field never is it
  assert r #>> '{items,0,page_url}' = 'https://www.shein.com/a-p-1.html', 'server lost the page: ' || r::text;
  assert (r #>> '{items,0,web_url}') not like '%shein.com/a-p-1%' and (r #>> '{items,0,app_url}') not like '%shein.com/a-p-1%', 'product page as link';
  -- the customer's own call (the app) never sees the page at all
  perform set_config('request.jwt.claims', json_build_object('sub', eg, 'role', 'authenticated')::text, true);
  assert not (public.zad_shein_picks(8)::text like '%page_url%') and not (public.zad_shein_picks(8)::text like '%a-p-1%'), 'page reached the customer';
  assert public.zad_shein_picks(8) #>> '{items,0,title}' = 'ستارة', 'the app lost its picks';
  perform set_config('request.jwt.claims', '', true);
  assert not (r::text like '%قديم%'), 'expired pick shown';
  -- with own picks, the fixed catalog titles do not fill the row
  assert jsonb_array_length(r -> 'items') = 2, 'catalog titles filled the row: ' || r::text;
  -- a member with no picks still sees the catalog
  assert jsonb_array_length(public.zad_shein_picks_for(other, 8) -> 'items') = 5, 'no catalog for a member without picks';
  -- a pick without a picture comes last, whatever its signal
  update public.zad_shein_member_picks set signal = 'shopping' where page_url like '%b-p-2%';
  update public.zad_shein_member_picks set signal = 'trending' where page_url like '%a-p-1%';
  assert public.zad_shein_picks_for(eg, 8) #>> '{items,0,title}' = 'ستارة', 'a pick without a picture came first';

  -- the customer's country wins, then the product's category
  insert into public.zad_affiliate_offers (title, affiliate_url, koc_id, target_countries, category)
    values ('السعودية بيت', SAHOME, '4559428113', array['SA'], 'fashion_home'),
           ('السعودية جمال', SABEAUTY, '4559428113', array['SA'], 'beauty');
  update public.zad_shein_member_picks set category = 'beauty' where user_id = sa;
  assert public.zad_shein_picks_for(sa, 8) #>> '{items,0,web_url}' = SABEAUTY, 'category did not pick the offer';
  update public.zad_shein_member_picks set category = 'fashion_home' where user_id = sa;
  assert public.zad_shein_picks_for(sa, 8) #>> '{items,0,web_url}' = SAHOME or public.zad_shein_picks_for(sa, 8) #>> '{items,0,web_url}' = SABEAUTY, 'sa has its own link';

  -- one member's picks never reach another, even in the same country
  assert not (public.zad_shein_picks_for(other, 8)::text like '%ستارة%'), 'taste leaked to another member';

  -- Turkey and a child account: nothing, whatever is stored
  assert public.zad_shein_picks_for(tr, 8) -> 'items' = '[]'::jsonb, 'turkey got shein';
  assert public.zad_shein_picks_for(kid, 8) -> 'items' = '[]'::jsonb, 'a child got picks';

  -- the limit is overall, not per group
  assert jsonb_array_length(public.zad_shein_picks_for(eg, 1) -> 'items') = 1, 'limit not applied';
  assert jsonb_array_length(public.zad_shein_picks_for(other, 3) -> 'items') = 3, 'limit not applied to the catalog';

  -- deleting the account deletes its picks
  delete from auth.users where id = eg;
  assert not exists (select 1 from public.zad_shein_member_picks where user_id = eg), 'picks survived the account';
end $$;
rollback;
\echo shein_member_picks_test: all checks passed

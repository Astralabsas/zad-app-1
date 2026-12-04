-- E33 7.1: what zad-brain reads (migration 20261205400100), on a scratch database:
--
--   psql < supabase/sql/tests/member_traits_scaffold.sql
--   psql < supabase/migrations/20261205200000_member_traits.sql
--   psql < supabase/migrations/20261205400100_member_traits_for_brain.sql
--   psql < supabase/sql/tests/member_traits_brain_test.sql
--
-- Raises on the first failed check.

\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
\o /dev/null
create function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;

\set dad '''00000000-0000-0000-0000-0000000000d1'''
\set mum '''00000000-0000-0000-0000-0000000000a1'''
\set kid '''00000000-0000-0000-0000-0000000000c1'''
\set solo '''00000000-0000-0000-0000-0000000000e1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set mdad '''00000000-0000-0000-0000-00000000d111'''
\set mmum '''00000000-0000-0000-0000-00000000a111'''
\set mkid '''00000000-0000-0000-0000-00000000c111'''

insert into auth.users values (:dad), (:mum), (:kid), (:solo);
insert into public.zad_users values (:dad), (:mum), (:kid), (:solo);
insert into public.family_groups values (:fam);
insert into public.family_members (id, family_id, user_id, role, alias) values
  (:mdad, :fam, :dad, 'admin', 'بابا'), (:mmum, :fam, :mum, 'member', 'ماما'), (:mkid, :fam, :kid, 'child', 'كريم');
insert into public.zad_subscriptions (user_id, title) values (:mum, 'مجلة ماما'), (:kid, 'لعبة كريم'), (:solo, 'اشتراك لوحده');
insert into public.zad_member_trait_facts (user_id, subject_user_id, subject_member_id, body) values
  (:dad, :kid, :mkid, 'بيحب الكورة'), (:mum, :mum, :mmum, 'سر ماما');

create function pg_temp.brain(p uuid) returns text language sql as $$ select public.zad_member_traits_for_brain(p)::text $$;

set role service_role;
select pg_temp.check(pg_temp.brain(:dad) ~ 'بيحب الكورة' and pg_temp.brain(:dad) !~ 'لعبة كريم', 'minor: typed facts only');
select pg_temp.check(pg_temp.brain(:dad) !~ 'مجلة ماما|سر ماما', 'admin: nothing of an adult before approval');
select pg_temp.check(pg_temp.brain(:mum) ~ 'مجلة ماما' and pg_temp.brain(:mum) !~ 'بيحب الكورة', 'adult: her own, nobody else');
select pg_temp.check(pg_temp.brain(:kid) !~ 'مجلة ماما|سر ماما|لعبة كريم', 'child asking: no inference, no others');
select pg_temp.check(public.zad_member_traits_for_brain(:solo) = '[]'::jsonb, 'no family: nothing');
select pg_temp.check(coalesce(current_setting('request.jwt.claims', true), '') = '', 'identity restored');
reset role;

insert into public.zad_member_trait_consent (user_id, status, approved_member_id) values (:mum, 'approved', :mmum);
set role service_role;
select pg_temp.check(pg_temp.brain(:dad) ~ 'مجلة ماما', 'admin sees her inferred traits after approval');
reset role;

insert into public.zad_member_trait_verdicts (user_id, subject_user_id, trait_key, verdict)
select :mum, :mum, i.trait_key, 'wrong' from public.zad_member_trait_inferred(:mum, :mmum) i;
set role service_role;
select pg_temp.check(pg_temp.brain(:dad) !~ 'مجلة ماما' and pg_temp.brain(:mum) !~ 'مجلة ماما', 'wrong is hidden');
reset role;
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_member_traits_for_brain(uuid)', 'execute')
  and not has_function_privilege('anon', 'public.zad_member_traits_for_brain(uuid)', 'execute'), 'service_role only');

-- E28-1 (migration 20261202110000), on a scratch database, after the household_traits chain:
--   psql < supabase/migrations/20261202110000_trait_decay.sql
--   psql < supabase/sql/tests/trait_decay_test.sql

\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
-- the door writes a refusal here; the scratch chain has no commit_intent migration, so the table stands in
create table if not exists public.zad_guard_events (id bigserial primary key, user_id uuid not null, kind text not null, reason text not null, source text, intent jsonb not null, created_at timestamptz not null default now());
grant select on public.zad_household_members to authenticated;
grant select on public.zad_household_traits to authenticated;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); set role authenticated; end $$;
create or replace function pg_temp.fails(q text) returns boolean language plpgsql as $$
begin execute q; return false; exception when others then return true; end $$;
grant execute on function pg_temp.who(uuid) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
grant execute on function pg_temp.fails(text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set ma '''00000000-0000-0000-0000-00000000aa01'''
\set mb '''00000000-0000-0000-0000-00000000bb01'''

insert into auth.users values (:a), (:b);
insert into public.zad_household_members (id, user_id, display_name, kind) values
  (:ma, :a, 'أنا', 'self'), (:mb, :b, 'بابا', 'self');
\set QUIET 0


-- ── الوزن ──
select pg_temp.check(public.zad_trait_weight('said', now() - interval '400 days') = 1, 'said never decays');
select pg_temp.check(public.zad_trait_weight('inferred', now()) = 1, 'fresh inferred is 1');
select pg_temp.check(public.zad_trait_weight('inferred', now() - interval '60 days') = 0.5, 'inferred halves at 60 days');
select pg_temp.check(public.zad_trait_weight('observed', now() - interval '90 days') = 0.5, 'observed halves at 90 days');
select pg_temp.check(public.zad_trait_weight('observed', now() - interval '60 days') > public.zad_trait_weight('inferred', now() - interval '60 days'), 'observed outlives inferred');
select pg_temp.check(public.zad_trait_weight('inferred', now() + interval '5 days') = 1, 'clock skew never exceeds 1');

-- ── التجديد من الباب ──
reset role;
select pg_temp.check((public.zad_intent_trait(:a, 'trait.set', jsonb_build_object('member_id', :ma, 'trait', 'alone', 'source', 'inferred'), now()) ->> 'ok')::boolean, 'inferred trait opens');
update public.zad_household_traits set last_seen_at = now() - interval '121 days' where member_id = :ma and trait = 'alone';
select pg_temp.check((select faded from public.zad_household_traits_weighted where member_id = :ma and trait = 'alone'), '121 day old inferred is faded');
select pg_temp.check((public.zad_intent_trait(:a, 'trait.set', jsonb_build_object('member_id', :ma, 'trait', 'alone', 'source', 'observed'), now()) -> 'payload' ->> 'reinforced')::boolean, 'repeat from behaviour reinforces');
select pg_temp.check(not (select faded from public.zad_household_traits_weighted where member_id = :ma and trait = 'alone'), 'reinforced trait is not faded');
select pg_temp.check((select source from public.zad_household_traits where member_id = :ma and trait = 'alone') = 'observed', 'observed upgrades inferred');
select pg_temp.check((select count(*) from public.zad_household_traits where member_id = :ma and trait = 'alone' and ends_on is null) = 1, 'still one open row');

-- القاله العميل مابيتجدّدش بالسلوك
select pg_temp.check((public.zad_intent_trait(:a, 'trait.set', jsonb_build_object('member_id', :ma, 'trait', 'elder', 'source', 'said'), now()) ->> 'ok')::boolean, 'said trait opens');
select pg_temp.check(public.zad_intent_trait(:a, 'trait.set', jsonb_build_object('member_id', :ma, 'trait', 'elder', 'source', 'inferred'), now()) ->> 'reason' = 'trait_already_open', 'behaviour cannot refresh a said trait');
select pg_temp.check((select source from public.zad_household_traits where member_id = :ma and trait = 'elder') = 'said', 'said stays said');

-- ── RLS: الـview بتحترم المالك ──
select pg_temp.who(:b);
select pg_temp.check((select count(*) from public.zad_household_traits_weighted where member_id = :ma) = 0, 'other user sees none');
select pg_temp.who(:a);
select pg_temp.check((select count(*) from public.zad_household_traits_weighted where member_id = :ma) = 2, 'owner sees own open traits');
reset role;

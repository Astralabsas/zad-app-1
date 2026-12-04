-- شركاء العيلة + نطاق pantry (20261130110000), on a scratch database:
--   scratch_scaffold, worlds_scaffold, family_partners_scaffold, 20261001130000, 20261130110000, 20261130130000, then this file.
-- Raises on the first failed check; each passing one prints "ok:".
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set c '''00000000-0000-0000-0000-0000000000c1'''
\set o '''00000000-0000-0000-0000-0000000000e1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set fam2 '''00000000-0000-0000-0000-0000000000f2'''

-- a, b, c = one family. o = another family. b has Telegram bound, c has an unbound (pending) binding.
insert into auth.users values (:a), (:b), (:c), (:o);
insert into public.family_groups (id) values (:fam), (:fam2);
insert into public.family_members (family_id, user_id, role, alias) values
  (:fam, :a, 'admin', 'الأب'), (:fam, :b, 'member', 'بسمة'), (:fam, :c, 'member', 'جمال'), (:fam2, :o, 'admin', 'غريب');
insert into public.telegram_bindings (user_id, chat_id, bound_at) values (:b, 111, now()), (:c, 222, null);
insert into public.zad_customer_profile (user_id, household_role) values (:b, 'mother');
\set QUIET 0

-- partners: the other members of the same family only
select pg_temp.check((select count(*) from public.zad_family_partners(:a)) = 2, 'a sees exactly two partners');
select pg_temp.check(not exists (select 1 from public.zad_family_partners(:a) where user_id = :a), 'a is not their own partner');
select pg_temp.check(not exists (select 1 from public.zad_family_partners(:a) where user_id = :o), 'a member of another family never shows');
select pg_temp.check((select count(*) from public.zad_family_partners(:o)) = 0, 'o alone in a family has no partners');
select pg_temp.check((select count(*) from public.zad_family_partners(null)) = 0, 'null user has no partners');
select pg_temp.check((select chat_id from public.zad_family_partners(:a) where user_id = :b) = 111, 'bound telegram chat is returned');
select pg_temp.check((select chat_id from public.zad_family_partners(:a) where user_id = :c) is null, 'an unbound binding gives no chat_id');
select pg_temp.check((select alias from public.zad_family_partners(:a) where user_id = :b) = 'بسمة', 'alias is returned');

select pg_temp.check((select household_role from public.zad_family_partners(:a) where user_id = :b) = 'mother', 'household_role comes from the profile');
select pg_temp.check((select household_role from public.zad_family_partners(:a) where user_id = :c) is null, 'a partner with no profile row still shows, role null');
select pg_temp.check((select count(*) from public.zad_family_partners(:a)) = 2, 'the left join does not duplicate or drop partners');

-- the function is for the server only
select pg_temp.check(not has_function_privilege('anon', 'public.zad_family_partners(uuid)', 'execute'), 'anon cannot call it');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_family_partners(uuid)', 'execute'), 'authenticated cannot call it');
select pg_temp.check(has_function_privilege('service_role', 'public.zad_family_partners(uuid)', 'execute'), 'service_role can call it');

-- pantry scope: b owns the pantry; a asks. Not granted until b says yes; other family never.
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status) values (:fam, :b, :a, 'pantry', 'pending');
select pg_temp.check(not public.zad_family_share_granted(:a, :b, 'pantry'), 'pending pantry is not granted');
update public.zad_family_shares set status = 'granted', decided_at = now() where owner_id = :b and viewer_id = :a and scope = 'pantry';
select pg_temp.check(public.zad_family_share_granted(:a, :b, 'pantry'), 'granted pantry opens a to b');
select pg_temp.check(not public.zad_family_share_granted(:b, :a, 'pantry'), 'consent is one way');
select pg_temp.check(not public.zad_family_share_granted(:c, :b, 'pantry'), 'c, who was never granted, is not allowed');
select pg_temp.check(not public.zad_family_share_granted(:o, :b, 'pantry'), 'another family is not allowed');
select pg_temp.check(not public.zad_family_share_granted(:a, :c, 'pantry'), 'granted by b says nothing about c');

-- the scope list still rejects nonsense and keeps the old scopes
do $$ begin
  begin
    insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 'bogus', 'pending');
    raise exception 'FAIL: bogus scope accepted';
  exception when check_violation then raise notice 'ok: unknown scope is rejected'; end;
end $$;
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status) values (:fam, :c, :a, 'medicines', 'pending');
select pg_temp.check(true, 'old scopes still insert');

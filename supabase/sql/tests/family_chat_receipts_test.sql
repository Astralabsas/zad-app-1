-- شات العيلة: إيصالات القراية و«بيكتب» (20261129210000), on a scratch database:
--   scratch_scaffold, then 20261129210000, then this file.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); set role authenticated; end $$;
create or replace function pg_temp.try(q text) returns text language plpgsql as $$
begin execute q; return ''; exception when others then return sqlerrm; end $$;
grant execute on function pg_temp.who(uuid) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
grant execute on function pg_temp.try(text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set x '''00000000-0000-0000-0000-0000000000e1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set fam2 '''00000000-0000-0000-0000-0000000000f2'''

insert into auth.users values (:a), (:k), (:x);
insert into public.family_groups (id) values (:fam), (:fam2);
insert into public.family_members (family_id, user_id, role, alias) values
  (:fam, :a, 'admin', 'الأب'), (:fam, :k, 'child', 'سلمى'), (:fam2, :x, 'admin', 'غريب');
\set QUIET 0

select pg_temp.who(:a);
select pg_temp.check(pg_temp.try($q$select public.zad_chat_mark_read('00000000-0000-0000-0000-0000000000f1')$q$) = '', 'a member marks read');
select pg_temp.check(pg_temp.try($q$select public.zad_chat_set_typing('00000000-0000-0000-0000-0000000000f1', true)$q$) = '', 'a member sets typing');
select pg_temp.check(pg_temp.try($q$insert into public.family_chat_reads (family_id, user_id) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-0000000000a1')$q$) <> '', 'no direct write to reads');
select pg_temp.check(pg_temp.try($q$insert into public.family_typing_status (family_id, user_id) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-0000000000a1')$q$) <> '', 'no direct write to typing');

-- القاصر (الشات مفتوح له) بيشوف إن الأب بيكتب وإنه قرا، وهو مش في القايمة بتاعته.
select pg_temp.who(:k);
select pg_temp.check(jsonb_array_length(public.zad_chat_state(:fam)->'typing') = 1, 'the child sees the parent typing');
select pg_temp.check(jsonb_array_length(public.zad_chat_state(:fam)->'reads') = 1, 'the child sees the parent read');
select public.zad_chat_mark_read(:fam);
select pg_temp.check(pg_temp.try($q$select public.zad_chat_set_typing('00000000-0000-0000-0000-0000000000f1', true)$q$) = '', 'a child can type');
select pg_temp.who(:a);
select pg_temp.check(jsonb_array_length(public.zad_chat_state(:fam)->'reads') = 1 and jsonb_array_length(public.zad_chat_state(:fam)->'typing') = 1, 'the parent sees the child, never self');
select public.zad_chat_set_typing(:fam, false);
select pg_temp.who(:k);
select pg_temp.check(jsonb_array_length(public.zad_chat_state(:fam)->'typing') = 0, 'typing stops when told');

-- غريب مش من العيلة
select pg_temp.who(:x);
select pg_temp.check(pg_temp.try($q$select public.zad_chat_state('00000000-0000-0000-0000-0000000000f1')$q$) like '%not_a_member%', 'a stranger cannot read the state');
select pg_temp.check(pg_temp.try($q$select public.zad_chat_mark_read('00000000-0000-0000-0000-0000000000f1')$q$) like '%not_a_member%', 'a stranger cannot mark read');
select pg_temp.check(pg_temp.try($q$select public.zad_chat_set_typing('00000000-0000-0000-0000-0000000000f1', true)$q$) like '%not_a_member%', 'a stranger cannot type');
select pg_temp.check((select count(*) from public.family_chat_reads) = 0, 'a stranger sees no reads (RLS)');

-- من غير تسجيل دخول
reset role;
set role anon;
select pg_temp.check(pg_temp.try($q$select public.zad_chat_state('00000000-0000-0000-0000-0000000000f1')$q$) <> '', 'anon cannot call the state');
reset role;

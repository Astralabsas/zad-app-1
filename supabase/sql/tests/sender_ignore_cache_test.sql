-- E28-7 (migration 20261202160000), on a scratch database:
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/migrations/20261202160000_sender_ignore_cache.sql
--   psql < supabase/sql/tests/sender_ignore_cache_test.sql
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;

\set me '''11111111-1111-1111-1111-111111111111'''
\set other '''22222222-2222-2222-2222-222222222222'''
insert into auth.users (id) values (:me), (:other) on conflict do nothing;

-- server (service role): upsert
set role service_role;
insert into public.zad_sender_ignore_cache (user_id, sender_key, ignored_count, other_count, ignore_until)
  values (:me, 'com.example.game', 3, 0, now() + interval '7 days'),
         (:other, 'com.example.game', 1, 0, null);
insert into public.zad_sender_ignore_cache (user_id, sender_key, ignored_count, other_count, ignore_until)
  values (:me, 'com.example.game', 4, 0, now() + interval '7 days')
  on conflict (user_id, sender_key) do update set ignored_count = excluded.ignored_count, ignore_until = excluded.ignore_until;
select pg_temp.check((select count(*) from public.zad_sender_ignore_cache) = 2, 'upsert keeps one row per (user, sender)');
select pg_temp.check((select ignored_count from public.zad_sender_ignore_cache where user_id = :me) = 4, 'upsert updated the count');

-- shared_text is refused by the table itself
do $$ begin
  begin
    insert into public.zad_sender_ignore_cache (user_id, sender_key) values ('11111111-1111-1111-1111-111111111111', 'zad.shared_text');
    raise exception 'shared_text must be refused';
  exception when check_violation then null; end;
end $$;

-- owner reads only their own row
reset role;
set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :me)::text, false);
select pg_temp.check((select count(*) from public.zad_sender_ignore_cache) = 1, 'owner sees only their own row');
select pg_temp.check((select user_id from public.zad_sender_ignore_cache) = :me, 'the row is the owner''s');

-- the client never writes
do $$ begin
  begin insert into public.zad_sender_ignore_cache (user_id, sender_key) values (auth.uid(), 'x'); raise exception 'client insert must be refused';
  exception when insufficient_privilege then null; end;
  begin update public.zad_sender_ignore_cache set ignored_count = 0; raise exception 'client update must be refused';
  exception when insufficient_privilege then null; end;
  begin delete from public.zad_sender_ignore_cache; raise exception 'client delete must be refused';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
set role anon;
do $$ begin
  begin perform 1 from public.zad_sender_ignore_cache; raise exception 'anon read must be refused';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
\echo ALL OK

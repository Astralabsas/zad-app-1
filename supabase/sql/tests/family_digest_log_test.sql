-- P2.8 + E8.2: zad_family_digest_log on a scratch database. Chain: scratch_scaffold.sql, 20261128270000_family_digest_log.sql,
-- 20261201020000_family_digest_text.sql (twice: it must be idempotent), then this file.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
grant execute on function pg_temp.check(boolean, text) to authenticated;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000f1'), ('00000000-0000-0000-0000-0000000000f2') on conflict do nothing;
insert into public.zad_family_digest_log (user_id, digest_date, item_ids, title, body)
  values ('00000000-0000-0000-0000-0000000000f1', '2026-11-28', '{chore:1}', 't1', 'b1'),
         ('00000000-0000-0000-0000-0000000000f2', '2026-11-28', '{chore:2}', 't2', 'b2');
select pg_temp.check((select count(*) from public.zad_family_digest_log) = 2, 'one row per user per day is stored');

do $$ begin
  begin
    insert into public.zad_family_digest_log (user_id, digest_date) values ('00000000-0000-0000-0000-0000000000f1', '2026-11-28');
    raise exception 'FAIL: second digest the same day was accepted';
  exception when unique_violation then raise notice 'ok: the same user cannot get two digests in one day'; end;
end $$;
insert into public.zad_family_digest_log (user_id, digest_date) values ('00000000-0000-0000-0000-0000000000f1', '2026-11-29');
select pg_temp.check((select count(*) from public.zad_family_digest_log) = 3, 'next day is a new digest');

select pg_temp.check((select relrowsecurity from pg_class where oid = 'public.zad_family_digest_log'::regclass), 'RLS is on');
select pg_temp.check(not has_table_privilege('anon', 'public.zad_family_digest_log', 'select'), 'anon cannot read the log');
select pg_temp.check(not has_any_column_privilege('anon', 'public.zad_family_digest_log', 'select'), 'anon cannot read any column');
select pg_temp.check(not has_column_privilege('authenticated', 'public.zad_family_digest_log', 'item_ids', 'select'), 'authenticated cannot read item_ids');
select pg_temp.check(not has_column_privilege('authenticated', 'public.zad_family_digest_log', 'status', 'select'), 'authenticated cannot read status');
select pg_temp.check(not has_table_privilege('authenticated', 'public.zad_family_digest_log', 'insert, update, delete, truncate'), 'authenticated cannot write the log');
select pg_temp.check(not has_any_column_privilege('authenticated', 'public.zad_family_digest_log', 'insert, update'), 'authenticated cannot write any column');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', false);
select pg_temp.check((select count(*) from (select user_id, digest_date, title, body, created_at from public.zad_family_digest_log) r) = 2, 'a user reads own rows');
select pg_temp.check((select count(*) from (select user_id from public.zad_family_digest_log where user_id <> '00000000-0000-0000-0000-0000000000f1') r) = 0, 'a user never sees another member''s row');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f2","role":"authenticated"}', false);
select pg_temp.check((select string_agg(body, ',') from public.zad_family_digest_log) = 'b2', 'the other member reads only their own text');
reset role;

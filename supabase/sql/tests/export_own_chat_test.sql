-- «تصدير بياناتي» + رسايل شات العيلة (migration 20261205400000), on a scratch database:
--
--   psql < supabase/sql/tests/member_traits_scaffold.sql
--   psql < supabase/migrations/20261205200000_member_traits.sql
--   psql < supabase/migrations/20261205400000_export_own_chat.sql
--   psql < supabase/sql/tests/export_own_chat_test.sql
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

\set me '''00000000-0000-0000-0000-0000000000a1'''
\set other '''00000000-0000-0000-0000-0000000000b1'''
\set mme '''00000000-0000-0000-0000-00000000a111'''
\set mother '''00000000-0000-0000-0000-00000000b111'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''

-- 20260912220000_backfill_family_tables.sql
create table public.chat_messages (
  id uuid primary key default gen_random_uuid(), family_id uuid, sender_id text, message text not null,
  created_at timestamptz default now(), message_type text default 'TEXT', metadata text,
  is_pinned boolean default false, reactions text, voice_url text);

insert into auth.users values (:me), (:other);
insert into public.zad_users values (:me), (:other);
insert into public.family_groups values (:fam);
insert into public.family_members (id, family_id, user_id) values (:mme, :fam, :me), (:mother, :fam, :other);
insert into public.chat_messages (family_id, sender_id, message, message_type, metadata, reactions) values
  (:fam, :mme, 'رسالتي', 'TEXT', null, 'تفاعل غيري'),
  (:fam, :me, 'رسالتي القديمة', 'TEXT', null, null),
  (:fam, :mme, 'تصويتي', 'POLL', '{"votes":"صوت غيري"}', null),
  (:fam, :mother, 'رسالة غيري', 'TEXT', null, null),
  (:fam, 'zad_ai', 'رسالة زاد', 'TEXT', null, null);

set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :me, 'role', 'authenticated')::text, false);
create temp table out as select public.zad_export_my_data() -> 'data' as d;
reset role;

select pg_temp.check((select array_agg(x ->> 'message' order by x ->> 'message') = array['تصويتي', 'رسالتي', 'رسالتي القديمة']
  from out, jsonb_array_elements(d -> 'chat_messages') x), 'my own chat messages, and only mine');
select pg_temp.check(not (select d::text ~ 'رسالة غيري|رسالة زاد|تفاعل غيري|صوت غيري' from out), 'nothing of anyone else');

insert into public.chat_messages (family_id, sender_id, message) select :fam, :mme, 'م' || g from generate_series(1, 2005) g;
set role authenticated;
create temp table big as select public.zad_export_my_data() -> 'data' as d;
reset role;
select pg_temp.check((select jsonb_array_length(d -> 'chat_messages') = 2000 and (d -> '_truncated') ? 'chat_messages' from big),
  'capped at 2000 and says so');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_export_my_data()', 'execute'), 'anon cannot call it');

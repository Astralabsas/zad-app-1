-- شات العيلة: قواعد القاصر (20261129130000), on a scratch database:
--   scratch_scaffold, view_rpcs_scaffold, visibility_matrix_scaffold, minor_chat_scaffold,
--   20261001130000, 20261127140000, 20261127150000, 20261128190000, 20261129130000, then this file.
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
-- runs a statement as the current user and returns the error text ('' when it worked)
create or replace function pg_temp.try(q text) returns text language plpgsql as $$
begin execute q; return ''; exception when others then return sqlerrm; end $$;
grant execute on function pg_temp.who(uuid) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
grant execute on function pg_temp.try(text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set fma '''00000000-0000-0000-0000-00000000ee00'''
\set fmk '''00000000-0000-0000-0000-00000000ee01'''

insert into auth.users values (:a), (:k);
insert into public.family_groups (id) values (:fam);
insert into public.family_members (id, family_id, user_id, role, alias) values
  (:fma, :fam, :a, 'admin', 'الأب'), (:fmk, :fam, :k, 'child', 'سلمى');
-- the trigger the live database already has on chat_messages
create trigger zad_chat_messages_guard_trg before insert or update on public.chat_messages
  for each row execute function public.zad_chat_messages_guard();
grant select, insert, update on public.chat_messages to authenticated;
\set QUIET 0

-- ── القاصر ──
select pg_temp.who(:k);
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee01','أهلاً','TEXT')$q$) = '', 'a minor can send a normal message');
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type, metadata) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee01','عايز لعبة','PURCHASE_REQUEST','{"status":"PENDING","amount":50}')$q$) = '', 'a minor can still ask for a purchase');
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type, metadata) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee01','نروح فين؟','POLL','{}')$q$) like '%minor_cannot_start_poll%', 'a minor cannot start a poll');
select pg_temp.check(pg_temp.try(format($q$insert into public.chat_messages (family_id, sender_id, message, message_type) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee01',%L,'TEXT')$q$, repeat('x', 1001))) like '%message_too_long%', 'a minor cannot send more than 1000 characters');
select pg_temp.check(pg_temp.try(format($q$insert into public.chat_messages (family_id, sender_id, message, message_type) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee01',%L,'TEXT')$q$, repeat('x', 1000))) = '', 'exactly 1000 characters is fine');

-- ── البالغ ──
select pg_temp.who(:a);
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type, metadata) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee00','تصويت','POLL','{}')$q$) = '', 'an adult can start a poll');
select pg_temp.check(pg_temp.try($q$update public.chat_messages set is_pinned = true where message = 'أهلاً'$q$) = '', 'an adult can pin');

-- ── القاصر مايثبّتش ──
select pg_temp.who(:k);
select pg_temp.check(pg_temp.try($q$update public.chat_messages set is_pinned = false where message = 'أهلاً'$q$) like '%minor_cannot_pin%', 'a minor cannot change a pin');
select pg_temp.check(pg_temp.try($q$update public.chat_messages set reactions = '[]' where message = 'أهلاً'$q$) = '', 'a minor can still react');
\echo ALL OK

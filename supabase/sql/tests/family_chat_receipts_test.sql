-- شات العيلة: إيصالات، بيكتب، حضور، مرفقات (20261129140000), on a scratch database:
--   scratch_scaffold, view_rpcs_scaffold, visibility_matrix_scaffold, family_roster_scaffold, family_chat_receipts_scaffold,
--   20261001130000, 20261127140000, 20261127150000, 20261128190000, 20261129110000, 20261129140000, then this file.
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
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set c '''00000000-0000-0000-0000-0000000000c1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set o '''00000000-0000-0000-0000-0000000000e1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set fam2 '''00000000-0000-0000-0000-0000000000f2'''
\set fma '''00000000-0000-0000-0000-00000000ee00'''
\set fmb '''00000000-0000-0000-0000-00000000ee02'''
\set fmc '''00000000-0000-0000-0000-00000000ee03'''
\set fmk '''00000000-0000-0000-0000-00000000ee01'''
\set m1 '''00000000-0000-0000-0000-0000000000a9'''
\set m2 '''00000000-0000-0000-0000-0000000000b9'''
\set mk '''00000000-0000-0000-0000-0000000000c9'''

insert into auth.users values (:a), (:b), (:c), (:k), (:o);
insert into public.family_groups (id) values (:fam), (:fam2);
insert into public.family_members (id, family_id, user_id, role, alias, last_seen_at) values
  (:fma, :fam, :a, 'admin', 'الأب', now()), (:fmb, :fam, :b, 'member', 'بسمة', now()),
  (:fmc, :fam, :c, 'member', 'جمال', now() - interval '1 day'), (:fmk, :fam, :k, 'child', 'سلمى', now()),
  (gen_random_uuid(), :fam2, :o, 'admin', 'غريب', now());
insert into public.zad_users (id) values (:a), (:b), (:c), (:k), (:o);
insert into public.chat_messages (id, family_id, sender_id, message, message_type) values
  (:m1, :fam, :fma::text, 'من الأب', 'TEXT'), (:m2, :fam, :fmb::text, 'من بسمة', 'TEXT'), (:mk, :fam, :fmk::text, 'من سلمى', 'TEXT');
-- بسمة بتشارك آخر ظهورها مع الأب (موافقة tasks)
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status, decided_at) values (:fam, :b, :a, 'tasks', 'granted', now());
\set QUIET 0

-- ── RLS: الجدول مقفول على الكتابة المباشرة ──
select pg_temp.who(:b);
select pg_temp.check(pg_temp.try($q$insert into public.zad_family_message_receipts (message_id, user_id, family_id) values ('00000000-0000-0000-0000-0000000000a9','00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000f1')$q$) like '%permission denied%', 'receipts: no direct insert');
select pg_temp.check(pg_temp.try($q$insert into public.family_typing_status (family_id, user_id, is_typing) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-0000000000b1',true)$q$) like '%permission denied%', 'typing: no direct insert');
select pg_temp.check(public.zad_family_chat_mark(:fam, false) ->> 'marked' = '2', 'mark delivered: others'' messages only (not my own)');
select pg_temp.check((select count(*) from public.zad_family_message_receipts) = 2, 'a member reads only their own receipt rows');
select pg_temp.check(pg_temp.try($q$select public.zad_family_chat_mark('00000000-0000-0000-0000-0000000000f2', true)$q$) like '%not_in_family%', 'mark: a family that is not mine is refused');
select pg_temp.check(pg_temp.try($q$select public.zad_family_typing_set('00000000-0000-0000-0000-0000000000f2', true)$q$) like '%not_in_family%', 'typing: a family that is not mine is refused');
select pg_temp.check(pg_temp.try($q$select public.zad_family_chat_state('00000000-0000-0000-0000-0000000000f2')$q$) like '%not_in_family%', 'state: a family that is not mine is refused');

-- ── الأب (ولي أمر) بعت m1: الإيصالات ──
select pg_temp.who(:a);
select pg_temp.check((public.zad_family_chat_state(:fam) -> 'receipts' -> :m1::text ->> 'recipients')::int = 3, 'guardian: recipients = b, c and the child');
select pg_temp.check((public.zad_family_chat_state(:fam) -> 'receipts' -> :m1::text ->> 'delivered')::int = 1 and (public.zad_family_chat_state(:fam) -> 'receipts' -> :m1::text ->> 'read')::int = 0, 'b delivered, nobody read yet');
select pg_temp.who(:b);
select public.zad_family_chat_mark(:fam, true);
select pg_temp.who(:k);
select public.zad_family_chat_mark(:fam, true);
select pg_temp.who(:a);
select pg_temp.check((public.zad_family_chat_state(:fam) -> 'receipts' -> :m1::text ->> 'read')::int = 2, 'guardian sees b and the child read it');
select pg_temp.check(not (public.zad_family_chat_state(:fam) -> 'receipts' ? :m2::text), 'receipts only cover messages I sent');

-- ── بالغ عادي (جمال): الطفل مايظهرش في إيصالاته ──
select pg_temp.who(:a);
select public.zad_family_chat_mark(:fam, true);
select pg_temp.who(:b);
select pg_temp.check((public.zad_family_chat_state(:fam) -> 'receipts' -> :m2::text ->> 'recipients')::int = 2, 'adult: recipients = the other adults only (child hidden)');
select pg_temp.check((public.zad_family_chat_state(:fam) -> 'receipts' -> :m2::text ->> 'read')::int = 1, 'adult: only a read it; the child''s read is not counted');
-- الإيصالات مابتتراجعش: القراية الأولى هي اللي بتفضل
select pg_temp.who(:a);
select public.zad_family_chat_mark(:fam, false);
select pg_temp.check((public.zad_family_chat_state(:fam) -> 'receipts' -> :m1::text ->> 'read')::int = 2, 'a later delivered-only mark never un-reads');

-- ── الحضور ──
select pg_temp.check((select p -> 'last_seen_at' from jsonb_array_elements(public.zad_family_chat_state(:fam) -> 'presence') p where p ->> 'member_id' = :fmk::text) <> 'null'::jsonb, 'presence: guardian sees the child');
select pg_temp.check((select p -> 'last_seen_at' from jsonb_array_elements(public.zad_family_chat_state(:fam) -> 'presence') p where p ->> 'member_id' = :fmb::text) <> 'null'::jsonb, 'presence: adult who shared tasks is visible');
select pg_temp.check((select p -> 'last_seen_at' from jsonb_array_elements(public.zad_family_chat_state(:fam) -> 'presence') p where p ->> 'member_id' = :fmc::text) = 'null'::jsonb, 'presence: adult without consent is null');
select pg_temp.who(:c);
select pg_temp.check((select count(*) from jsonb_array_elements(public.zad_family_chat_state(:fam) -> 'presence') p where p -> 'last_seen_at' <> 'null'::jsonb and p ->> 'member_id' = :fmk::text) = 0, 'presence: a non-guardian adult never sees the child''s presence');
select pg_temp.who(:k);
select pg_temp.check((select count(*) from jsonb_array_elements(public.zad_family_chat_state(:fam) -> 'presence') p where p -> 'last_seen_at' <> 'null'::jsonb) = 0, 'presence: a minor sees nobody''s last seen');

-- ── بيكتب ──
select pg_temp.who(:b);
select public.zad_family_typing_set(:fam, true);
select public.zad_family_typing_set(:fam, true);
select pg_temp.check((select count(*) from public.family_typing_status where user_id = :b) = 1, 'typing: one row per (family, user)');
select pg_temp.who(:a);
select pg_temp.check(public.zad_family_chat_state(:fam) -> 'typing' @> to_jsonb(:fmb::text), 'typing: b is typing for a');
select pg_temp.who(:b);
select pg_temp.check(not (public.zad_family_chat_state(:fam) -> 'typing' @> to_jsonb(:fmb::text)), 'typing: I never see myself');
select public.zad_family_typing_set(:fam, false);
select pg_temp.who(:a);
select pg_temp.check(public.zad_family_chat_state(:fam) -> 'typing' = '[]'::jsonb, 'typing: stopped');
select pg_temp.who(:k);
select public.zad_family_typing_set(:fam, true);
select pg_temp.check((select count(*) from public.family_typing_status where user_id = :k) = 1, 'typing: the child sees their own row');
select pg_temp.who(:a);
select pg_temp.check(public.zad_family_chat_state(:fam) -> 'typing' @> to_jsonb(:fmk::text), 'typing: guardian sees the child typing');
select pg_temp.who(:c);
select pg_temp.check(public.zad_family_chat_state(:fam) -> 'typing' = '[]'::jsonb, 'typing: another adult does not see the child typing');
select pg_temp.check((select count(*) from public.family_typing_status where user_id = :k) = 0, 'typing: RLS hides the child''s row from another adult');
reset role;
update public.family_typing_status set updated_at = now() - interval '1 minute';
select pg_temp.who(:a);
select pg_temp.check(public.zad_family_chat_state(:fam) -> 'typing' = '[]'::jsonb, 'typing: a stale flag (> 8s) is ignored');

-- ── المرفقات ──
select pg_temp.who(:b);
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type, metadata) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee02','صورة','IMAGE','{"path":"00000000-0000-0000-0000-0000000000f1/00000000-0000-0000-0000-0000000000b1/x.jpg","name":"x.jpg","mime":"image/jpeg","size":1000}')$q$) = '', 'attachment: own path in own family is fine');
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type, metadata) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee02','صورة','IMAGE','{"path":"00000000-0000-0000-0000-0000000000f2/00000000-0000-0000-0000-0000000000b1/x.jpg","name":"x.jpg","size":1000}')$q$) like '%invalid_attachment%', 'attachment: another family''s path is refused');
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type, metadata) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee02','صورة','FILE','{"path":"00000000-0000-0000-0000-0000000000f1/00000000-0000-0000-0000-0000000000a1/x.pdf","name":"x.pdf","size":1000}')$q$) like '%invalid_attachment%', 'attachment: someone else''s folder is refused');
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type, metadata) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee02','صورة','FILE','{"path":"00000000-0000-0000-0000-0000000000f1/00000000-0000-0000-0000-0000000000b1/x.pdf","name":"x.pdf","size":99999999}')$q$) like '%invalid_attachment%', 'attachment: over 10 MB is refused');
select pg_temp.check(pg_temp.try($q$insert into public.chat_messages (family_id, sender_id, message, message_type, metadata) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee02','صورة','IMAGE','not json')$q$) like '%invalid_attachment%', 'attachment: broken metadata is refused');
select pg_temp.who(:a);
select pg_temp.check(pg_temp.try($q$update public.chat_messages set metadata = '{}' where message_type = 'IMAGE'$q$) like '%attachments_are_not_edited%', 'attachment: metadata never edited from the app');
select pg_temp.check(pg_temp.try($q$update public.chat_messages set is_pinned = true where message_type = 'IMAGE'$q$) = '', 'attachment: pin and reactions stay open');
\echo ALL OK

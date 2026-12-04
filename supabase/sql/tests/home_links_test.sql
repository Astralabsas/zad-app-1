-- E29: ربط بيتين بموافقة الطرفين من غير دمج. بعد: events_ledger_scaffold، events_ledger، household_traits، member_facts،
-- events_trace_id، family_buttons_scaffold، 20261129050000، home_links_scaffold، 20261203040000.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.as_user(x text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('role', 'authenticated', 'sub', pg_temp.u(x))::text, false) $$;
create sequence pg_temp.n;
-- النداء من زرار التطبيق. بيرجّع reason أو ok.
create function pg_temp.door(x text, p_kind text, p_payload jsonb default '{}') returns text language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.as_user(x);
  r := public.zad_commit_my_intent(p_kind, 'link:' || nextval('pg_temp.n'), p_payload);
  return case when (r ->> 'ok')::boolean then 'ok' else r ->> 'reason' end;
end $$;
create function pg_temp.view(x text) returns jsonb language plpgsql as $$
begin perform pg_temp.as_user(x); return public.zad_home_links(); end $$;
create function pg_temp.code(x text) returns text language sql as $$
  select l ->> 'code' from jsonb_array_elements(pg_temp.view(x) -> 'links') l where l ->> 'status' = 'pending' limit 1 $$;
create function pg_temp.accept(x text, p_code text) returns text language sql as $$
  select pg_temp.door(x, 'family.link_accepted', jsonb_build_object('code', p_code)) $$;
create function pg_temp.revoke_link(x text, p_id uuid) returns text language sql as $$
  select pg_temp.door(x, 'family.link_revoked', jsonb_build_object('link_id', p_id)) $$;

-- البيت ١: أدمن a1، عضو a2، قاصر a3، «أدمن» متسجل طفل a4. البيت ٢: أدمن b1، عضو b2. البيت ٣: أدمن c1. d1 من غير بيت.
-- أسماء محايدة عن قصد: مفيش افتراض لشكل العيلة.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','a2','a3','a4','b1','b2','c1','d1']) x;
insert into public.family_groups (id) select ('f0000000-0000-0000-0000-00000000000' || i)::uuid from generate_series(1, 3) i;
insert into public.family_members (family_id, user_id, role, alias, member_kind)
select ('f0000000-0000-0000-0000-00000000000' || f)::uuid, pg_temp.u(x), r, 'n-' || x, k
  from (values (1, 'a1', 'admin', null), (1, 'a2', 'member', null), (1, 'a3', 'child', 'child'), (1, 'a4', 'admin', 'child'),
               (2, 'b1', 'admin', 'parent'), (2, 'b2', 'member', null), (3, 'c1', 'admin', null)) v(f, x, r, k);

-- مين مايدعيش.
select pg_temp.check(pg_temp.door('a2', 'family.link_invited') = 'admins_only', 'non-admin cannot invite');
select pg_temp.check(pg_temp.door('a3', 'family.link_invited') = 'minor_not_allowed', 'minor cannot invite');
select pg_temp.check(pg_temp.door('a4', 'family.link_invited') = 'admins_only', 'admin marked as a child cannot invite');
select pg_temp.check(pg_temp.door('d1', 'family.link_invited') = 'not_in_family', 'no family');
select pg_temp.check((select count(*) = 0 from public.zad_family_links), 'refusals wrote nothing');

-- دعوة: الكود لأدمن البيت بس، ومش في دفتر الأحداث.
select pg_temp.check(pg_temp.door('a1', 'family.link_invited') = 'ok', 'admin invites');
select pg_temp.check(pg_temp.code('a1') ~ '^LINK-[0-9A-F]{10}$', 'admin reads the code');
select pg_temp.check(pg_temp.code('a2') is null and pg_temp.code('a3') is null, 'member and minor never read the code');
select pg_temp.check(not (pg_temp.view('a2') ->> 'can_manage')::boolean, 'member cannot manage');
select pg_temp.check(jsonb_array_length(pg_temp.view('b1') -> 'links') = 0, 'the other home sees nothing before accepting');
select pg_temp.check((select count(*) = 1 and bool_and(kind = 'family.link_invited' and source = 'manual'
  and payload::text not like '%LINK-%') from public.zad_events), 'one ledger event, without the code');
create temp table c as select pg_temp.code('a1') as code, (select id from public.zad_family_links) as id;

-- القبول: الرفض الأول.
select pg_temp.check(pg_temp.accept('a1', code) = 'self_link', 'self link') from c;
select pg_temp.check(pg_temp.accept('b2', code) = 'admins_only', 'non-admin cannot accept') from c;
select pg_temp.check(pg_temp.accept('a3', code) = 'minor_not_allowed', 'minor cannot accept') from c;
select pg_temp.check(pg_temp.accept('b1', 'LINK-0000000000') = 'invalid_code', 'unknown code');
select pg_temp.check(pg_temp.accept('b1', 'ZAD-AAAAAAAAAA') = 'invalid_code', 'a family join code is not a link code');
select pg_temp.check((select status = 'pending' and other_family_id is null from public.zad_family_links), 'still pending');
-- بيت تاني بيقبل (بمسافات وحروف صغيرة ومن غير البادئة).
select pg_temp.check(pg_temp.accept('b1', ' ' || lower(substr(code, 6)) || ' ') = 'ok', 'accepted') from c;
select pg_temp.check((select status = 'active' and other_family_id = 'f0000000-0000-0000-0000-000000000002' from public.zad_family_links), 'active');
select pg_temp.check(pg_temp.view('a1') -> 'links' -> 0 ->> 'name' = 'n-b1', 'the inviter sees who accepted');
select pg_temp.check(pg_temp.view('b2') -> 'links' -> 0 ->> 'name' = 'n-a1', 'the accepter side sees who invited');
select pg_temp.check(pg_temp.view('a1') -> 'links' -> 0 ->> 'code' is null, 'a used code is not shown');
-- مستعمل مرة واحدة.
select pg_temp.check(pg_temp.accept('c1', code) = 'code_used', 'reused code refused') from c;

-- RLS: أعضاء البيتين بس، ومن غير عمود الكود، ومفيش كتابة مباشرة. والربط مابيفتحش أفراد البيت التاني.
set role authenticated;
select pg_temp.as_user('a3');
select pg_temp.check((select count(id) = 1 from public.zad_family_links), 'member of the inviting home sees the row');
select pg_temp.as_user('b2');
select pg_temp.check((select count(id) = 1 from public.zad_family_links), 'member of the accepting home sees the row');
select pg_temp.check((select count(*) = 2 from public.family_members), 'linking opens no member of the other home');
select pg_temp.as_user('c1');
select pg_temp.check((select count(id) = 0 from public.zad_family_links), 'a third home sees nothing');
do $$ begin
  perform code from public.zad_family_links;
  raise exception 'FAILED: the code column is readable';
exception when insufficient_privilege then null; end $$;
do $$ begin
  update public.zad_family_links set status = 'active';
  raise exception 'FAILED: direct write allowed';
exception when insufficient_privilege then null; end $$;
reset role;

-- بيت واحد يتربط بأكتر من بيت. ونفس البيتين مايتربطوش مرتين، من أي ناحية.
select pg_temp.check(pg_temp.door('a1', 'family.link_invited') = 'ok', 'second invite');
select pg_temp.check(pg_temp.accept('c1', pg_temp.code('a1')) = 'ok', 'a home links to several homes');
select pg_temp.check(jsonb_array_length(pg_temp.view('a1') -> 'links') = 2, 'two linked homes');
select pg_temp.check(jsonb_array_length(pg_temp.view('c1') -> 'links') = 1, 'the third home does not see the first link');
select pg_temp.check(pg_temp.door('b1', 'family.link_invited') = 'ok', 'b invites');
select pg_temp.check(pg_temp.accept('a1', pg_temp.code('b1')) = 'already_linked', 'no double link');

-- الإلغاء.
select pg_temp.check(pg_temp.revoke_link('c1', id) = 'link_not_found', 'a stranger home cannot revoke') from c;
select pg_temp.check(pg_temp.revoke_link('b2', id) = 'admins_only', 'non-admin cannot revoke') from c;
select pg_temp.check(pg_temp.revoke_link('a3', id) = 'minor_not_allowed', 'minor cannot revoke') from c;
select pg_temp.check(pg_temp.door('a1', 'family.link_revoked', '{"link_id":"x"}') = 'link_not_found', 'bad id');
select pg_temp.check(pg_temp.revoke_link('b1', id) = 'ok', 'the accepting side revokes') from c;
select pg_temp.check(pg_temp.revoke_link('a1', id) = 'ok', 'revoking twice is harmless') from c;
select pg_temp.check((select status = 'revoked' and revoked_by = pg_temp.u('b1') from public.zad_family_links, c where zad_family_links.id = c.id), 'revoked once');
select pg_temp.check(jsonb_array_length(pg_temp.view('a1') -> 'links') = 1, 'revoked link disappears');
select pg_temp.check(pg_temp.accept('b1', code) = 'code_used', 'a revoked code stays dead') from c;
select pg_temp.check((select count(*) = 1 from public.zad_events where user_id = pg_temp.u('b1') and kind = 'family.link_revoked'), 'revoke on the ledger');
-- والداعي يقدر يلغي الدعوة المعلّقة.
create temp table p as select id, pg_temp.code('b1') as code from public.zad_family_links where status = 'pending';
select pg_temp.check(pg_temp.revoke_link('b1', id) = 'ok', 'cancel a pending invite') from p;
select pg_temp.check(pg_temp.accept('a1', code) = 'code_used', 'cancelled code') from p;

-- منتهي، أو اللي عمله مابقاش أدمن.
select pg_temp.check(pg_temp.door('b1', 'family.link_invited') = 'ok', 'invite to expire');
create temp table e as select pg_temp.code('b1') as code;
update public.zad_family_links set expires_at = now() - interval '1 minute' where code = (select code from e);
select pg_temp.check(pg_temp.accept('a1', code) = 'code_expired', 'expired code') from e;
select pg_temp.check(pg_temp.code('b1') is null, 'expired code not listed');
select pg_temp.check(pg_temp.door('b1', 'family.link_invited') = 'ok', 'invite before losing admin');
create temp table d as select pg_temp.code('b1') as code;
select set_config('request.jwt.claims', '', false);
update public.family_members set role = 'member' where user_id = pg_temp.u('b1');
select pg_temp.check(pg_temp.accept('a1', code) = 'code_expired', 'inviter is no longer an admin') from d;

-- سقف المعلّقين والمحاولات الغلط.
select pg_temp.check(pg_temp.door('c1', 'family.link_invited') = 'ok', 'cap fill') from generate_series(1, 5);
select pg_temp.check(pg_temp.door('c1', 'family.link_invited') = 'too_many_codes', 'five open codes at most');
select pg_temp.check(pg_temp.accept('c1', 'LINK-FFFFFFFFF' || i) = 'invalid_code', 'guess') from generate_series(0, 9) i;
select pg_temp.check(pg_temp.accept('c1', 'LINK-FFFFFFFFFF') = 'too_many_attempts', 'throttled');

-- حذف بيت بيشيل روابطه.
delete from public.family_groups where id = 'f0000000-0000-0000-0000-000000000003';
select pg_temp.check((select count(*) = 0 from public.zad_family_links where status = 'active'), 'cascade');
select 'home_links: all checks passed';

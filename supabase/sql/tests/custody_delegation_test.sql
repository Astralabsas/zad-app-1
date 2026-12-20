-- E29: التفويض المؤقت. نفس سلسلة custody_schedule_test وبعدها 20261206400000.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.f(n int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.m(x text) returns uuid language sql as $$ select id from public.family_members where user_id = pg_temp.u(x) $$;
create function pg_temp.as_user(x text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('role', 'authenticated', 'sub', pg_temp.u(x))::text, false) $$;
create sequence pg_temp.n;
create function pg_temp.door(x text, p_kind text, p_payload jsonb default '{}') returns text language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.as_user(x);
  r := public.zad_commit_my_intent(p_kind, 'custody:' || nextval('pg_temp.n'), p_payload);
  return case when (r ->> 'ok')::boolean then 'ok' else r ->> 'reason' end;
end $$;
create function pg_temp.view(x text) returns jsonb language plpgsql as $$
begin perform pg_temp.as_user(x); return public.zad_custody_view(); end $$;
create function pg_temp.kid(x text) returns jsonb language sql as $$ select pg_temp.view(x) -> 'children' -> 0 $$;
create function pg_temp.pid(x text) returns uuid language sql as $$ select (pg_temp.kid(x) -> 'pending' ->> 'schedule_id')::uuid $$;
create function pg_temp.link() returns uuid language sql as $$ select id from public.zad_family_links where status = 'active' $$;
create function pg_temp.child() returns uuid language sql as $$
  select child_id from public.zad_custody_schedules where status in ('pending', 'active') limit 1 $$;
create function pg_temp.propose(x text, p_extra jsonb default '{}') returns text language sql as $$
  select pg_temp.door(x, 'family.custody_proposed',
    jsonb_build_object('days', 'oootttt', 'handover', '18:00', 'timezone', 'Africa/Cairo') || p_extra) $$;
create function pg_temp.edit(x text, p_days text) returns text language sql as $$
  select pg_temp.propose(x, jsonb_build_object('child_id', pg_temp.child(), 'days', p_days)) $$;
create function pg_temp.confirm(x text, p_id uuid, p_extra jsonb default '{}') returns text language sql as $$
  select pg_temp.door(x, 'family.custody_confirmed', jsonb_build_object('schedule_id', p_id) || p_extra) $$;
create function pg_temp.decline(x text, p_id uuid) returns text language sql as $$
  select pg_temp.door(x, 'family.custody_declined', jsonb_build_object('schedule_id', p_id)) $$;
create function pg_temp.stop(x text, p_child uuid) returns text language sql as $$
  select pg_temp.door(x, 'family.custody_stopped', jsonb_build_object('child_id', p_child)) $$;
create function pg_temp.link_homes() returns void language plpgsql as $$
begin
  perform pg_temp.door('a1', 'family.link_invited');
  perform pg_temp.door('b1', 'family.link_accepted', jsonb_build_object('code',
    (select code from public.zad_family_links where status = 'pending')));
end $$;

-- البيت ١: أدمن a1 وa5، بالغ a2، طفل بحسابه a3، «أدمن» متسجل طفل a4. البيت ٢: أدمن b1، بالغ b2، طفل بحسابه b3.
-- البيت ٣: أدمن c1. d1 من غير بيت. أسماء محايدة عن قصد.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','a2','a3','a4','a5','b1','b2','b3','c1','d1']) x;
insert into public.family_groups (id) select pg_temp.f(i) from generate_series(1, 3) i;
insert into public.family_members (family_id, user_id, role, alias, member_kind)
select pg_temp.f(f), pg_temp.u(x), r, 'n-' || x, k
  from (values (1, 'a1', 'admin', null), (1, 'a2', 'member', null), (1, 'a3', 'child', 'child'), (1, 'a4', 'admin', 'child'),
               (1, 'a5', 'admin', null), (2, 'b1', 'admin', null), (2, 'b2', 'member', null), (2, 'b3', 'member', 'child'),
               (3, 'c1', 'admin', null)) v(f, x, r, k);
select pg_temp.link_homes();
select pg_temp.check(pg_temp.link() is not null, 'linked');


create function pg_temp.dg(x text) returns jsonb language sql as $$ select pg_temp.kid(x) -> 'delegation' $$;
create function pg_temp.did(x text) returns uuid language sql as $$ select (pg_temp.dg(x) ->> 'delegation_id')::uuid $$;
create function pg_temp.today() returns date language sql as $$ select (now() at time zone 'Africa/Cairo')::date $$;
create function pg_temp.delegate(x text, p_until text default null, p_child uuid default null) returns text language sql as $$
  select pg_temp.door(x, 'family.custody_delegated', jsonb_build_object('child_id', coalesce(p_child, pg_temp.child()),
    'until', coalesce(p_until, (pg_temp.today() + 3)::text))) $$;
create function pg_temp.answer(x text, p_what text, p_id uuid) returns text language sql as $$
  select pg_temp.door(x, 'family.custody_delegation_' || p_what, jsonb_build_object('delegation_id', p_id)) $$;
-- البيت ١ ('a') هو المسؤول دلوقتي: كل الأيام ما عدا يوم بعيد عن النهارده وإمبارح.
create function pg_temp.fresh() returns void language plpgsql as $$
begin
  perform pg_temp.propose('a1', jsonb_build_object('link_id', pg_temp.link(), 'child_member_id', pg_temp.m('a3'),
    'days', 'ooooooooooooot', 'anchor', pg_temp.today() - 5));
  perform pg_temp.confirm('b1', pg_temp.pid('b1'), '{"child_name":"K"}');
  perform pg_temp.check((select count(*) = 1 from public.zad_custody_schedules where status = 'active'), 'fresh schedule');
end $$;
create function pg_temp.live() returns bigint language sql as $$
  select count(*) from public.zad_custody_delegations where status in ('pending', 'active') $$;

select pg_temp.fresh();
-- زرار «ابعت للوالد التاني»: الفلاج family_mesh مقفول افتراضياً، ويتفتح بالصف.
select pg_temp.check(pg_temp.view('a1') -> 'can_message' = 'false'::jsonb, 'can_message is false with no flag row');
insert into public.zad_server_flags (key, enabled) values ('family_mesh', false);
select pg_temp.check(pg_temp.view('a1') -> 'can_message' = 'false'::jsonb, 'can_message is false while the flag is off');
update public.zad_server_flags set enabled = true where key = 'family_mesh';
select pg_temp.check(pg_temp.view('a1') -> 'can_message' = 'true'::jsonb and pg_temp.view('b1') -> 'can_message' = 'true'::jsonb, 'can_message follows the flag');
delete from public.zad_server_flags where key = 'family_mesh';
select pg_temp.fresh();
select pg_temp.check((pg_temp.kid('a1') ->> 'can_delegate')::boolean and not (pg_temp.kid('b1') ->> 'can_delegate')::boolean
  and not (pg_temp.kid('a2') ->> 'can_delegate')::boolean, 'only an admin of the responsible home may delegate');
select pg_temp.check(pg_temp.delegate('b1') = 'not_responsible', 'the other home cannot hand over what it does not hold');
select pg_temp.check(pg_temp.delegate('a2') = 'admins_only', 'non-admin');
select pg_temp.check(pg_temp.delegate('a3') = 'minor_not_allowed', 'child');
select pg_temp.check(pg_temp.delegate('c1') = 'child_not_found', 'third home');
select pg_temp.check(pg_temp.delegate('a1', (pg_temp.today() - 1)::text) = 'until_invalid'
  and pg_temp.delegate('a1', (pg_temp.today() + 401)::text) = 'until_invalid'
  and pg_temp.delegate('a1', 'soon-ish') = 'until_invalid', 'the end date');
select pg_temp.check(pg_temp.live() = 0, 'refusals wrote nothing');

-- عرض، وضغطة تانية، ومحتاج البيت التاني.
select pg_temp.check(pg_temp.delegate('a1') = 'ok' and pg_temp.delegate('a1') = 'ok', 'offered twice');
select pg_temp.check((select count(*) = 1 and bool_and(status = 'pending') from public.zad_custody_delegations), 'one offer');
create temp table d as select pg_temp.did('b1') as id;
select pg_temp.check(pg_temp.dg('b1') ->> 'status' = 'pending' and (pg_temp.dg('b1') ->> 'ours')::boolean
  and not (pg_temp.dg('b1') ->> 'mine')::boolean and (pg_temp.dg('a1') ->> 'mine')::boolean, 'both admins see it');
select pg_temp.check(pg_temp.dg('a2') = 'null' and pg_temp.dg('b2') = 'null', 'a pending offer is for admins');
select pg_temp.check(pg_temp.answer('a1', 'accepted', id) = 'own_proposal'
  and pg_temp.answer('a5', 'accepted', id) = 'own_proposal'
  and pg_temp.answer('a1', 'declined', id) = 'own_proposal', 'one home alone cannot') from d;
select pg_temp.check(pg_temp.answer('b2', 'accepted', id) = 'admins_only'
  and pg_temp.answer('b3', 'accepted', id) = 'admins_only'
  and pg_temp.answer('c1', 'accepted', id) = 'delegation_not_found'
  and pg_temp.answer('c1', 'stopped', id) = 'delegation_not_found', 'who cannot answer') from d;
-- تراجع قبل القبول.
select pg_temp.check(pg_temp.answer('a1', 'stopped', id) = 'ok' and pg_temp.answer('a1', 'stopped', id) = 'ok', 'undo, twice') from d;
select pg_temp.check(pg_temp.answer('b1', 'accepted', id) = 'stale_version', 'a withdrawn offer stays dead') from d;
-- رفض.
select pg_temp.check(pg_temp.delegate('a1') = 'ok', 'offered again');
select pg_temp.check(pg_temp.answer('b1', 'declined', pg_temp.did('b1')) = 'ok' and pg_temp.live() = 0, 'declined');
-- قبول.
select pg_temp.check(pg_temp.delegate('a1') = 'ok', 'offered once more');
update d set id = pg_temp.did('b1');
select pg_temp.check(pg_temp.answer('b1', 'accepted', id) = 'ok' and pg_temp.answer('b1', 'accepted', id) = 'ok', 'accepted, twice') from d;
select pg_temp.check((select ends_at = (pg_temp.today() + 4)::timestamp at time zone 'Africa/Cairo'
  from public.zad_custody_delegations where id = d.id), 'until the end of the chosen day, in the schedule zone') from d;
select pg_temp.check(pg_temp.dg(x) ->> 'status' = 'active', 'adults of both homes see it: ' || x) from unnest(array['a1','a2','b1','b2']) x;
select pg_temp.check((pg_temp.dg('b2') ->> 'ours')::boolean and not (pg_temp.dg('a2') ->> 'ours')::boolean, 'mirrored');
select pg_temp.check(pg_temp.view('a3') -> 'children' = '[]'::jsonb and pg_temp.view('b3') -> 'children' = '[]'::jsonb, 'children see nothing');
select pg_temp.check(not (pg_temp.kid('a1') ->> 'can_delegate')::boolean and pg_temp.delegate('a1') = 'delegation_active', 'one at a time');
select pg_temp.check((select bool_and(payload::text not like '%"K"%') from public.zad_events), 'no name in the ledger');

-- تعديل الجدول المعتمد مابيوقفش التفويض.
-- (بنفس المرساة، عشان المسؤول دلوقتي مايتغيرش مع ساعة التشغيل.)
select pg_temp.check(pg_temp.propose('a1', jsonb_build_object('child_id', pg_temp.child(), 'days', 'oooooooooooott',
  'anchor', pg_temp.today() - 5)) = 'ok' and pg_temp.confirm('b1', pg_temp.pid('b1')) = 'ok', 'edit approved');
select pg_temp.check(pg_temp.dg('a1') ->> 'status' = 'active', 'still delegated');

-- التصدير.
select pg_temp.as_user('b1');
select pg_temp.check(jsonb_array_length(public.zad_export_my_data() -> 'data' -> 'custody_delegations') = 3
  and (public.zad_export_my_data() -> 'data' -> 'custody_delegations')::text not like '%a0000000%', 'exported, no ids of people');
select pg_temp.as_user('a3');
select pg_temp.check(not (public.zad_export_my_data() -> 'data') ? 'custody_delegations', 'a child exports none');

-- مقفول.
set role authenticated;
do $$
declare q text;
begin
  foreach q in array array[
    'select 1 from public.zad_custody_delegations',
    'update public.zad_custody_delegations set status = ''active''',
    'select public.zad_intent_custody_delegation(gen_random_uuid(), ''family.custody_delegation_stopped'', ''{}'')'] loop
    begin
      execute q;
      raise exception 'FAILED: allowed: %', q;
    exception when insufficient_privilege then null; end;
  end loop;
end $$;
reset role;

-- أي طرف ينهي لوحده.
select pg_temp.check(pg_temp.answer('b1', 'stopped', id) = 'ok' and pg_temp.live() = 0, 'the receiver ends it') from d;
select pg_temp.check(pg_temp.dg('a1') = 'null' and (pg_temp.kid('a1') ->> 'can_delegate')::boolean, 'back to the schedule');

-- انتهى ميعاده: مابيظهرش، ومابيتقبلش، ومابيمنعش عرض جديد.
select pg_temp.check(pg_temp.delegate('a1') = 'ok', 'offer that will lapse');
update d set id = pg_temp.did('b1');
update public.zad_custody_delegations set ends_at = now() - interval '1 minute' where id in (select id from d);
select pg_temp.check(pg_temp.dg('b1') = 'null', 'lapsed: hidden');
select pg_temp.check(pg_temp.answer('b1', 'accepted', id) = 'stale_version', 'lapsed: not accepted') from d;
select pg_temp.check(pg_temp.delegate('a1') = 'ok' and pg_temp.answer('b1', 'accepted', pg_temp.did('b1')) = 'ok', 'lapsed: a new one');
update public.zad_custody_delegations set ends_at = now() - interval '1 minute' where status = 'active';
select pg_temp.check(pg_temp.delegate('a1') = 'ok', 'an expired active one frees the child');
select pg_temp.check((select count(*) = 1 from public.zad_custody_delegations where status = 'pending'), 'the new offer');

-- التسليم عدّى قبل القبول: العرض قديم.
update d set id = pg_temp.did('b1');
update public.zad_custody_schedules set days = 'bbbbbbbbbbbbba', anchor_date = pg_temp.today() - 5 where status = 'active';
select pg_temp.check(pg_temp.answer('b1', 'accepted', id) = 'stale_version', 'no longer the responsible home') from d;
update public.zad_custody_schedules set days = 'aaaaaaaaaaaaab' where status = 'active';

-- إيقاف الجدول بيوقف التفويض.
select pg_temp.check(pg_temp.answer('b1', 'accepted', id) = 'ok', 'accepted') from d;
select pg_temp.check(pg_temp.stop('b1', pg_temp.child()) = 'ok' and pg_temp.live() = 0, 'stopping the schedule ends it');
select pg_temp.check(pg_temp.delegate('a1', null, (select child_id from public.zad_custody_delegations limit 1)) = 'no_schedule',
  'no schedule, no delegation');

-- اللي عرض أو قبل (غير مسؤولين الجدول) خرج.
select pg_temp.fresh();
select pg_temp.check(pg_temp.delegate('a5') = 'ok' and pg_temp.answer('b1', 'accepted', pg_temp.did('b1')) = 'ok', 'delegated by a5');
select set_config('request.jwt.claims', '', false);
delete from public.family_members where user_id = pg_temp.u('a5');
select pg_temp.check(pg_temp.live() = 0 and (select count(*) = 1 from public.zad_custody_delegations where stopped_reason = 'admin_left')
  and (select count(*) = 1 from public.zad_custody_schedules where status = 'active'), 'the delegator leaving ends only the delegation');
delete from auth.users where id = pg_temp.u('a5');
select pg_temp.check((select count(*) = 0 from public.zad_custody_delegations where proposed_by = pg_temp.u('a5')), 'account deletion unnames');

-- فك الربط.
select pg_temp.check(pg_temp.delegate('a1') = 'ok' and pg_temp.answer('b1', 'accepted', pg_temp.did('b1')) = 'ok', 'delegated');
select pg_temp.check(pg_temp.door('b1', 'family.link_revoked', jsonb_build_object('link_id', pg_temp.link())) = 'ok', 'unlink');
select pg_temp.check(pg_temp.live() = 0 and (select count(*) >= 1 from public.zad_custody_delegations where stopped_reason = 'unlinked'),
  'unlinking ends it');

delete from public.family_groups where id = pg_temp.f(2);
select pg_temp.check((select count(*) = 0 from public.zad_custody_delegations), 'cascade');
select 'custody_delegation: all checks passed';

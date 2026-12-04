-- E29: جدول إقامة طفل بين بيتين مربوطين. بعد: events_ledger_scaffold، events_ledger، household_traits، member_facts،
-- events_trace_id، family_buttons_scaffold، 20261129050000، home_links_scaffold، 20261203040000، home_link_medicines_scaffold،
-- 20261203180000، custody_scaffold، 20261206000000.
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

-- مين مايقترحش.
create temp table l as select jsonb_build_object('link_id', pg_temp.link(), 'child_name', 'K') as p;
select pg_temp.check(pg_temp.propose('a2', p) = 'admins_only', 'non-admin cannot propose') from l;
select pg_temp.check(pg_temp.propose('a3', p) = 'minor_not_allowed', 'child cannot propose') from l;
select pg_temp.check(pg_temp.propose('a4', p) = 'admins_only', 'member marked child cannot propose') from l;
select pg_temp.check(pg_temp.propose('d1', p) = 'not_in_family', 'no family') from l;
select pg_temp.check(pg_temp.propose('c1', p) = 'link_not_found', 'third home cannot propose') from l;
-- الشكل.
select pg_temp.check(pg_temp.propose('a1', p || '{"days":"ooo"}') = 'days_invalid', 'cycle length') from l;
select pg_temp.check(pg_temp.propose('a1', p || '{"days":"ooooooo"}') = 'one_sided', 'no handover at all') from l;
select pg_temp.check(pg_temp.propose('a1', p || '{"handover":"24:00"}') = 'time_invalid', 'time') from l;
select pg_temp.check(pg_temp.propose('a1', p || '{"timezone":"Mars/Base"}') = 'timezone_invalid', 'timezone') from l;
select pg_temp.check(pg_temp.propose('a1', p || '{"anchor":"2001-01-01"}') = 'anchor_invalid', 'anchor') from l;
select pg_temp.check(pg_temp.propose('a1', p - 'child_name') = 'child_required', 'a child is required') from l;
select pg_temp.check(pg_temp.propose('a1', p || jsonb_build_object('child_member_id', pg_temp.m('b3'))) = 'child_not_found',
  'a child account of the other home is not mine') from l;
select pg_temp.check(pg_temp.propose('a1', p || jsonb_build_object('child_member_id', pg_temp.m('a2'))) = 'child_not_found',
  'an adult is not a child') from l;
select pg_temp.check((select count(*) = 0 from public.zad_custody_children), 'refusals wrote nothing');

-- اقتراح، وضغطة تانية.
select pg_temp.check(pg_temp.propose('a1', p) = 'ok', 'proposed') from l;
select pg_temp.check(pg_temp.propose('a1', p) = 'ok', 'pressed again') from l;
select pg_temp.check((select count(*) = 1 and bool_and(status = 'pending' and version = 1) from public.zad_custody_schedules), 'one version');
select pg_temp.check((select count(*) = 1 from public.zad_custody_children), 'one child');
select pg_temp.check((select bool_and(payload::text not like '%child_name%') from public.zad_events), 'no name in the ledger');
create temp table s as select pg_temp.pid('b1') as id;

-- طرف واحد مايقدرش يفعّل.
select pg_temp.check(pg_temp.confirm('a1', id) = 'own_proposal', 'proposer cannot approve') from s;
select pg_temp.check(pg_temp.confirm('a5', id) = 'own_proposal', 'another admin of the same home cannot approve') from s;
select pg_temp.check(pg_temp.decline('a1', id) = 'own_proposal', 'nor decline') from s;
select pg_temp.check(pg_temp.confirm('b2', id) = 'admins_only', 'non-admin cannot approve') from s;
select pg_temp.check(pg_temp.confirm('b3', id) = 'admins_only', 'member marked child cannot approve') from s;
select pg_temp.check(pg_temp.confirm('c1', id) = 'schedule_not_found', 'third home cannot approve') from s;
select pg_temp.check(pg_temp.stop('c1', pg_temp.child()) = 'child_not_found', 'third home cannot stop');
select pg_temp.check(jsonb_array_length(pg_temp.view('c1') -> 'children') = 0, 'third home sees nothing');
select pg_temp.check(pg_temp.kid('a1') -> 'active' = 'null' and (pg_temp.kid('a1') -> 'pending' ->> 'mine')::boolean, 'a sees its pending');
select pg_temp.check(not (pg_temp.kid('b1') -> 'pending' ->> 'mine')::boolean and pg_temp.kid('b1') -> 'pending' ->> 'days' = 'tttoooo'
  and (pg_temp.kid('b1') ->> 'needs_child')::boolean and pg_temp.kid('b1') ->> 'child_name' = 'K', 'b sees it mirrored');
select pg_temp.check(jsonb_array_length(pg_temp.view('a2') -> 'children') = 0, 'a pending version is for admins');

-- الموافقة: الطفل من ناحية بيتي.
select pg_temp.check(pg_temp.confirm('b1', id) = 'child_required', 'the other side picks its child') from s;
select pg_temp.check(pg_temp.confirm('b1', id, jsonb_build_object('child_member_id', pg_temp.m('a3'))) = 'child_not_found',
  'not the other home''s account') from s;
select pg_temp.check((select status = 'pending' from public.zad_custody_schedules), 'still pending');
select pg_temp.check(pg_temp.confirm('b1', id, jsonb_build_object('child_member_id', pg_temp.m('b3'))) = 'ok', 'approved') from s;
select pg_temp.check(pg_temp.confirm('b1', id) = 'ok', 'approving twice is harmless') from s;
select pg_temp.check((select count(*) = 1 and bool_and(status = 'active' and decided_by = pg_temp.u('b1'))
  from public.zad_custody_schedules), 'one active');
select pg_temp.check(pg_temp.decline('b1', id) = 'stale_version', 'an approved version cannot be declined') from s;
select pg_temp.check(pg_temp.kid('a1') ->> 'child_name' = 'K' and pg_temp.kid('b1') ->> 'child_name' = 'n-b3',
  'each home keeps its own identity of the child');
select pg_temp.check(pg_temp.kid('a1') ->> 'home_name' = 'n-b1' and pg_temp.kid('b1') ->> 'home_name' = 'n-a1', 'home names');
select pg_temp.check(pg_temp.kid('a2') -> 'active' ->> 'today' in ('ours', 'theirs') and pg_temp.kid('a2') -> 'pending' = 'null',
  'adults of both homes see the approved one');
select pg_temp.check((pg_temp.kid('a1') -> 'active' ->> 'today') <> (pg_temp.kid('b1') -> 'active' ->> 'today')
  and pg_temp.kid('a1') -> 'active' ->> 'next' = pg_temp.kid('b1') -> 'active' ->> 'next'
  and pg_temp.kid('a1') -> 'active' ->> 'next' like '%T18:00', 'mirrored today, same next handover');
select pg_temp.check(pg_temp.view(x) = '{"can_manage": false, "links": [], "my_children": [], "children": []}'::jsonb,
  'children and marked children see nothing: ' || x) from unnest(array['a3', 'a4', 'b3']) x;

-- مقفول: مفيش قراية ولا كتابة مباشرة، والدوال الداخلية مش للعميل.
set role authenticated;
do $$
declare q text;
begin
  foreach q in array array[
    'select 1 from public.zad_custody_children', 'select 1 from public.zad_custody_schedules',
    'update public.zad_custody_schedules set status = ''active''',
    'delete from public.zad_custody_children',
    'select * from public.zad_custody_at(gen_random_uuid(), now())',
    'select public.zad_custody_version(gen_random_uuid(), ''a'', now())',
    'select public.zad_intent_custody(gen_random_uuid(), ''family.custody_stopped'', ''{}'')'] loop
    begin
      execute q;
      raise exception 'FAILED: allowed: %', q;
    exception when insufficient_privilege then null; end;
  end loop;
end $$;
reset role;

-- التعديل: المعلّق جنب المعتمد، والنسخة القديمة من المعلّق ماتتوافقش.
select pg_temp.check(pg_temp.edit('a1', 'otttttt') = 'ok', 'edit');
create temp table v2 as select pg_temp.pid('b1') as id;
select pg_temp.check(pg_temp.kid('a1') -> 'active' ->> 'days' = 'oootttt' and pg_temp.kid('a1') -> 'pending' ->> 'days' = 'otttttt',
  'the approved version keeps working while the edit waits');
select pg_temp.check(pg_temp.edit('a1', 'oottttt') = 'ok', 'edit again');
select pg_temp.check(pg_temp.confirm('b1', id) = 'stale_version', 'approving a replaced version is refused') from v2;
select pg_temp.check(pg_temp.confirm('b1', pg_temp.pid('b1')) = 'ok', 'approve the latest');
select pg_temp.check(pg_temp.kid('a1') -> 'active' ->> 'days' = 'oottttt' and pg_temp.kid('a1') -> 'pending' = 'null', 'switched');
select pg_temp.check((select count(*) = 1 from public.zad_custody_schedules where status = 'active'), 'one active version');
select pg_temp.check(pg_temp.confirm('b1', id) = 'stale_version', 'the first version is old too') from s;
-- تعديل من البيت التاني، ورفض.
select pg_temp.check(pg_temp.edit('b1', 'oooottt') = 'ok', 'the other side edits');
select pg_temp.check(pg_temp.confirm('b1', pg_temp.pid('a1')) = 'own_proposal', 'still not its own');
create temp table v4 as select pg_temp.pid('a1') as id;
select pg_temp.check(pg_temp.decline('a1', id) = 'ok', 'declined') from v4;
select pg_temp.check(pg_temp.decline('a1', id) = 'ok', 'declining twice is harmless') from v4;
select pg_temp.check(pg_temp.confirm('a1', id) = 'stale_version', 'declined cannot be approved') from v4;
select pg_temp.check(pg_temp.kid('a1') -> 'active' ->> 'days' = 'oottttt', 'decline leaves the approved one');
select pg_temp.check(pg_temp.edit('b1', 'oooottt') = 'ok' and pg_temp.confirm('a1', pg_temp.pid('a1')) = 'ok',
  'the approving home needs no child pick the second time');

-- التصدير: بعين بيت العميل، ومفيش حاجة للطفل ولا لبيت تالت.
select pg_temp.as_user('a1');
select pg_temp.check(jsonb_array_length(public.zad_export_my_data() -> 'data' -> 'custody_schedules') = 5, 'a exports the versions');
select pg_temp.check((public.zad_export_my_data() -> 'data' -> 'custody_schedules')::text not like '%n-b3%'
  and (public.zad_export_my_data() -> 'data' -> 'custody_schedules')::text not like '%a0000000%', 'nothing of the other home');
select pg_temp.as_user('a3');
select pg_temp.check(not (public.zad_export_my_data() -> 'data') ? 'custody_schedules', 'a child exports none');
select pg_temp.as_user('c1');
select pg_temp.check(not (public.zad_export_my_data() -> 'data') ? 'custody_schedules', 'a third home exports none');

-- أي طرف يوقف لوحده.
create temp table ch as select pg_temp.child() as id;
select pg_temp.check(pg_temp.stop('a3', id) = 'minor_not_allowed' and pg_temp.stop('a2', id) = 'admins_only', 'who cannot stop') from ch;
select pg_temp.check(pg_temp.edit('a1', 'otttttt') = 'ok', 'a pending edit before stopping');
create temp table v6 as select pg_temp.pid('b1') as id;
select pg_temp.check(pg_temp.stop('b1', id) = 'ok' and pg_temp.stop('b1', id) = 'ok', 'one side stops, twice') from ch;
select pg_temp.check((select count(*) = 0 from public.zad_custody_schedules where status in ('pending', 'active')), 'nothing live');
select pg_temp.check(pg_temp.confirm('b1', id) = 'stale_version', 'a stopped version stays dead') from v6;
select pg_temp.check(jsonb_array_length(pg_temp.view('a1') -> 'children') = 0, 'gone from both');
select pg_temp.check(pg_temp.propose('a1', jsonb_build_object('child_id', id)) = 'child_not_found', 'a stopped child is not edited') from ch;

-- فك الربط بيوقف.
select pg_temp.check(pg_temp.propose('a1', p) = 'ok', 'propose again') from l;
select pg_temp.check(pg_temp.confirm('b1', pg_temp.pid('b1'), '{"child_name":"Q"}') = 'ok', 'named by the other home');
select pg_temp.check(pg_temp.door('b1', 'family.link_revoked', jsonb_build_object('link_id', pg_temp.link())) = 'ok', 'unlink');
select pg_temp.check((select count(*) = 1 from public.zad_custody_schedules where stopped_reason = 'unlinked' and status = 'stopped')
  and (select count(*) = 0 from public.zad_custody_schedules where status in ('pending', 'active')), 'unlink stops');
select pg_temp.check(jsonb_array_length(pg_temp.view('a1') -> 'children') = 0, 'unlinked: gone');
select pg_temp.check(pg_temp.propose('a1', p) = 'link_not_found', 'a revoked link takes no proposal') from l;

-- خروج المسؤول.
select pg_temp.link_homes();
create temp table l2 as select jsonb_build_object('link_id', pg_temp.link(), 'child_member_id', pg_temp.m('a3')) as p;
select pg_temp.check(pg_temp.propose('a5', p) = 'ok', 'proposed with a child account') from l2;
select pg_temp.check(pg_temp.confirm('b1', pg_temp.pid('b1'), '{"child_name":"R"}') = 'ok', 'approved');
select set_config('request.jwt.claims', '', false);
delete from public.family_members where user_id = pg_temp.u('a2');
select pg_temp.check((select count(*) = 1 from public.zad_custody_schedules where status = 'active'), 'someone else leaving changes nothing');
delete from public.family_members where user_id = pg_temp.u('a5');
select pg_temp.check((select count(*) = 1 from public.zad_custody_schedules where stopped_reason = 'admin_left')
  and (select count(*) = 0 from public.zad_custody_schedules where status = 'active'), 'the responsible admin leaving stops it');
delete from auth.users where id = pg_temp.u('a5');
select pg_temp.check((select count(*) = 0 from public.zad_custody_schedules where proposed_by = pg_temp.u('a5')), 'account deletion unnames');
-- والمسؤول اللي وافق، والطفل صاحب الحساب.
select pg_temp.check(pg_temp.propose('a1', p) = 'ok' and pg_temp.confirm('b1', pg_temp.pid('b1'), '{"child_name":"R"}') = 'ok', 'again') from l2;
delete from public.family_members where user_id = pg_temp.u('a3');
select pg_temp.check((select count(*) = 1 from public.zad_custody_schedules where stopped_reason = 'child_left'), 'the child leaving stops it');
select pg_temp.check(pg_temp.propose('a1', jsonb_build_object('link_id', pg_temp.link(), 'child_name', 'S')) = 'ok'
  and pg_temp.confirm('b1', pg_temp.pid('b1'), '{"child_name":"S2"}') = 'ok', 'one more');
select set_config('request.jwt.claims', '', false);
delete from public.family_members where user_id = pg_temp.u('b1');
select pg_temp.check((select count(*) = 0 from public.zad_custody_schedules where status = 'active'), 'the approver leaving stops it');

-- اليوم والتسليم الجاي: عند دقيقة التسليم، وبمنطقة الجدول، ودورة الأسبوعين.
create temp table t as select id from public.zad_custody_schedules order by created_at desc limit 1;
create function pg_temp.at(p_at timestamptz) returns text language sql as $$
  select w.side || ' ' || w.next_side || ' ' || to_char(w.next_at at time zone 'UTC', 'MM-DD HH24:MI')
    from t, lateral public.zad_custody_at(t.id, p_at) w $$;
update public.zad_custody_schedules set days = 'aaabbbb', anchor_date = '2027-01-02', handover_time = '18:00',
  timezone = 'Africa/Cairo' where id in (select id from t);
select pg_temp.check(pg_temp.at('2027-01-05 15:59Z') = 'a b 01-05 16:00', 'a minute before the handover: ' || pg_temp.at('2027-01-05 15:59Z'));
select pg_temp.check(pg_temp.at('2027-01-05 16:00Z') = 'b a 01-09 16:00', 'at the handover minute: ' || pg_temp.at('2027-01-05 16:00Z'));
select pg_temp.check(pg_temp.at('2027-01-09 00:00Z') = 'b a 01-09 16:00', 'after midnight it is still the previous day');
select pg_temp.check(pg_temp.at('2027-01-01 10:00Z') = 'b a 01-02 16:00', 'before the anchor: ' || pg_temp.at('2027-01-01 10:00Z'));
update public.zad_custody_schedules set timezone = 'Asia/Riyadh' where id in (select id from t);
select pg_temp.check(pg_temp.at('2027-01-05 15:59Z') = 'b a 01-09 15:00', 'Riyadh handed over an hour earlier: ' || pg_temp.at('2027-01-05 15:59Z'));
update public.zad_custody_schedules set timezone = 'America/Toronto' where id in (select id from t);
select pg_temp.check(pg_temp.at('2027-01-05 16:00Z') = 'a b 01-05 23:00', 'Toronto has not handed over yet: ' || pg_temp.at('2027-01-05 16:00Z'));
update public.zad_custody_schedules set days = 'aaaaaaabbbbbbb', timezone = 'Africa/Cairo' where id in (select id from t);
select pg_temp.check(pg_temp.at('2027-01-08 12:00Z') = 'a b 01-09 16:00', 'week one: ' || pg_temp.at('2027-01-08 12:00Z'));
select pg_temp.check(pg_temp.at('2027-01-12 12:00Z') = 'b a 01-16 16:00', 'week two: ' || pg_temp.at('2027-01-12 12:00Z'));
select pg_temp.check(pg_temp.at('2027-01-19 12:00Z') = 'a b 01-23 16:00', 'the cycle repeats: ' || pg_temp.at('2027-01-19 12:00Z'));
select pg_temp.check(public.zad_custody_version(id, 'b', '2027-01-26 12:00Z') ->> 'cycle_start' = '2027-01-16'
  and public.zad_custody_version(id, 'b', '2027-01-26 12:00Z') ->> 'days' = 'tttttttooooooo', 'current cycle, mirrored') from t;

-- حذف بيت بيشيل الجداول.
delete from public.family_groups where id = pg_temp.f(2);
select pg_temp.check((select count(*) = 0 from public.zad_custody_children)
  and (select count(*) = 0 from public.zad_custody_schedules), 'cascade');
select 'custody_schedule: all checks passed';

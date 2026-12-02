-- E29-2 (أ): التأكيد لكل مرة وربط الفرد، من الباب بصفة auth.uid().
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

-- الباك-فيل: الاسم المطابق لفرد واحد بس.
select pg_temp.check((select family_member_id = 'e2000000-0000-0000-0000-000000000002' from zad_appointments where title = 'مطابق'), 'exact name linked');
select pg_temp.check((select count(*) = 0 from zad_appointments where title in ('مكرر الاسم', 'جزء من الاسم', 'عيلة تانية') and family_member_id is not null), 'no guessing');

select set_config('request.jwt.claims', '{"role":"authenticated","sub":"e1111111-0000-0000-0000-000000000001"}', false);
select set_config('request.jwt.claim.sub', 'e1111111-0000-0000-0000-000000000001', false);

-- الفرد من الباب: من عيلتي بس.
select pg_temp.check((zad_commit_my_intent('appointment.added', 'o:add', jsonb_build_object('item_id', 'e3000000-0000-0000-0000-000000000010',
  'title', 'جلسة', 'kind', 'medical', 'recurrence', 'weekly', 'starts_at', now() + interval '2 days',
  'family_member_id', 'e2000000-0000-0000-0000-000000000002')) ->> 'ok')::boolean, 'add with member');
select pg_temp.check((select family_member_id = 'e2000000-0000-0000-0000-000000000002' from zad_appointments where id = 'e3000000-0000-0000-0000-000000000010'), 'member stored');
select pg_temp.check(zad_commit_my_intent('appointment.added', 'o:add2', jsonb_build_object('title', 'جلسة تانية', 'starts_at', now() + interval '2 days',
  'family_member_id', 'e2000000-0000-0000-0000-000000000009')) ->> 'reason' = 'member_not_in_family', 'foreign member refused on add');
select pg_temp.check(zad_commit_my_intent('appointment.updated', 'o:up1', '{"item_id":"e3000000-0000-0000-0000-000000000010","patch":{"family_member_id":"e2000000-0000-0000-0000-000000000009"}}') ->> 'reason' = 'member_not_in_family', 'foreign member refused on update');
select pg_temp.check((zad_commit_my_intent('appointment.updated', 'o:up2', '{"item_id":"e3000000-0000-0000-0000-000000000010","patch":{"family_member_id":null}}') ->> 'ok')::boolean, 'unlink');
select pg_temp.check((select family_member_id is null from zad_appointments where id = 'e3000000-0000-0000-0000-000000000010'), 'unlinked');

-- تأكيد المرة الحالية: صف واحد، ومرتين من غير تكرار، والميعاد زي ما هو.
create temp table before as select * from zad_appointments where id = 'e3000000-0000-0000-0000-000000000010';
select pg_temp.check((zad_commit_my_intent('appointment.occurrence_confirmed', 'o:c1', '{"item_id":"e3000000-0000-0000-0000-000000000010"}') ->> 'ok')::boolean, 'confirm current');
select pg_temp.check((zad_commit_my_intent('appointment.occurrence_confirmed', 'o:c2', jsonb_build_object('item_id', 'e3000000-0000-0000-0000-000000000010',
  'occurrence_at', (select starts_at from before))) ->> 'ok')::boolean, 'confirm again');
select pg_temp.check((select count(*) = 1 from zad_appointment_confirmations), 'one row');
select pg_temp.check((select a.status = 'upcoming' and a.starts_at = b.starts_at and a.recurrence = 'weekly' from zad_appointments a join before b using (id)), 'series untouched');

-- مرة قديمة: معروفة من تذكيرها بس.
select pg_temp.check(zad_commit_my_intent('appointment.occurrence_confirmed', 'o:c3', jsonb_build_object('item_id', 'e3000000-0000-0000-0000-000000000010',
  'occurrence_at', now() - interval '1 hour')) ->> 'reason' = 'occurrence_unknown', 'made-up occurrence refused');
insert into zad_voice_moments (user_id, moment, facts, dedupe_key) values ('e1111111-0000-0000-0000-000000000001', 'appointment_soon',
  jsonb_build_object('appointment_id', 'e3000000-0000-0000-0000-000000000010', 'starts_at', date_trunc('second', now()) - interval '1 hour'), 'soon:1');
-- «تم» من غير وقت: المرة اللي لسه فاتت، مش اللي جاية.
select pg_temp.check((zad_commit_my_intent('appointment.occurrence_confirmed', 'o:c4', '{"item_id":"e3000000-0000-0000-0000-000000000010"}') ->> 'ok')::boolean, 'confirm from the button');
select pg_temp.check(exists (select 1 from zad_appointment_confirmations c, zad_voice_moments r
  where r.dedupe_key = 'soon:1' and c.occurrence_at = (r.facts ->> 'starts_at')::timestamptz), 'the reminded occurrence');

-- المرة الواحدة والملغي وميعاد غيري.
select pg_temp.check(zad_commit_my_intent('appointment.occurrence_confirmed', 'o:c5', '{"item_id":"e3000000-0000-0000-0000-000000000001"}') ->> 'reason' = 'not_recurring', 'once refused');
update zad_appointments set status = 'cancelled' where id = 'e3000000-0000-0000-0000-000000000010';
select pg_temp.check(zad_commit_my_intent('appointment.occurrence_confirmed', 'o:c6', '{"item_id":"e3000000-0000-0000-0000-000000000010"}') ->> 'reason' = 'appt_not_upcoming', 'cancelled refused');
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"e1111111-0000-0000-0000-000000000002"}', false);
select set_config('request.jwt.claim.sub', 'e1111111-0000-0000-0000-000000000002', false);
select pg_temp.check(zad_commit_my_intent('appointment.occurrence_confirmed', 'o:c7', '{"item_id":"e3000000-0000-0000-0000-000000000010"}') ->> 'reason' = 'item_not_found', 'not mine');

-- RLS: صاحبه بس بيقرا، ومحدش بيكتب مباشرة.
grant usage on schema auth to authenticated;
set role authenticated;
select pg_temp.check((select count(*) = 0 from zad_appointment_confirmations), 'other user sees nothing');
select set_config('request.jwt.claim.sub', 'e1111111-0000-0000-0000-000000000001', false);
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"e1111111-0000-0000-0000-000000000001"}', false);
select pg_temp.check((select count(*) = 2 from zad_appointment_confirmations), 'owner reads own');
reset role;
select pg_temp.check(not has_table_privilege('authenticated', 'zad_appointment_confirmations', 'insert'), 'no direct insert');
select 'appointment_occurrence_test ok';

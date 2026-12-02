-- E29-2 (ب): المتكرر الطبي. بعد سلسلة urgent_unconfirmed + 20261028030000 + 20261202220000 + 20261202230000 + 20261202230100.
-- بيستعمل دالة الكرون الحقيقية اللي بتنقل starts_at للمرة الجاية.
\set ON_ERROR_STOP on
create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
alter table public.zad_appointments add column updated_at timestamptz not null default now() - interval '3 days',
  add column remind_minutes_before integer not null default 30, add column place_label text;
insert into auth.users values ('a0000000-0000-0000-0000-0000000000a1'), ('a0000000-0000-0000-0000-0000000000b2');
insert into family_members (id, family_id, user_id, alias, role, member_kind) values
  ('10000000-0000-0000-0000-0000000000a1', 'f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'ماما', 'member', 'parent'),
  ('10000000-0000-0000-0000-0000000000b2', 'f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000b2', 'بابا', 'member', 'spouse'),
  ('10000000-0000-0000-0000-0000000000d4', 'f0000000-0000-0000-0000-000000000001', null, 'يوسف', 'child', 'child');
insert into zad_family_shares values ('f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'a0000000-0000-0000-0000-0000000000b2', 'tasks', 'granted');
create function pg_temp.appt(p_min int, p_rec text default 'weekly') returns void language sql as $$
  insert into public.zad_appointments (id, user_id, title, starts_at, recurrence, for_person, family_member_id)
  values ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'جلسة',
          date_trunc('second', now()) - make_interval(mins => p_min), p_rec, 'الصغير', '10000000-0000-0000-0000-0000000000d4');
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select user_id, 'appointment_soon', jsonb_build_object('appointment_id', id, 'starts_at', starts_at), 'soon:' || id from public.zad_appointments $$;
create function pg_temp.occ() returns timestamptz language sql as $$
  select (facts ->> 'starts_at')::timestamptz from zad_voice_moments where dedupe_key like 'soon:%' $$;
create function pg_temp.confirm() returns void language sql as $$
  insert into zad_appointment_confirmations (appointment_id, occurrence_at, user_id)
  values ('c0000000-0000-0000-0000-000000000001', pg_temp.occ(), 'a0000000-0000-0000-0000-0000000000a1') $$;

-- وقت المرة: سؤال واحد.
begin;
select pg_temp.appt(5);
select pg_temp.check(zad_enqueue_appointment_went_check() = 1, 'recurring: asked');
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'once per occurrence');
select pg_temp.check((select facts ->> 'recurrence' = 'weekly' from zad_voice_moments where moment = 'appointment_went_check'), 'recurrence in facts');
rollback;

-- الصف اتنقل للمرة الجاية (كرون حقيقي) قبل +١٥: السؤال والتصعيد لسه عن المرة اللي فاتت.
begin;
select pg_temp.appt(20);
select zad_enqueue_appointment_moments();
select pg_temp.check((select starts_at > now() and status = 'upcoming' from zad_appointments), 'cron advanced the series');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 1, 'advanced: escalates the past occurrence');
select pg_temp.check((select (facts ->> 'starts_at')::timestamptz = pg_temp.occ() and facts ->> 'subject_name' = 'يوسف' from zad_voice_moments where moment = 'urgent_appointment_unconfirmed'), 'occurrence and member name');
select pg_temp.check((select dedupe_key = 'urgent_appt:c0000000-0000-0000-0000-000000000001:' || floor(extract(epoch from pg_temp.occ()))::bigint from zad_voice_moments where moment = 'urgent_appointment_unconfirmed'), 'key per occurrence');
select pg_temp.check((select zad_urgent_still_relevant(user_id, moment, facts) from zad_voice_moments where moment = 'urgent_appointment_unconfirmed'), 'relevant at send time');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'no second time');
select pg_temp.confirm();
select pg_temp.check((select not zad_urgent_still_relevant(user_id, moment, facts) from zad_voice_moments where moment = 'urgent_appointment_unconfirmed'), 'confirmed before sending: dropped');
select pg_temp.check((select status = 'upcoming' from zad_appointments), 'series still on');
rollback;

-- متأكدة: ولا سؤال ولا تصعيد.
begin;
select pg_temp.appt(5);
select pg_temp.confirm();
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'confirmed: not asked');
rollback;
begin;
select pg_temp.appt(20);
select pg_temp.confirm();
select zad_enqueue_appointment_moments();
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'confirmed: not escalated');
rollback;

-- السلسلة اتعدلت لوقت تاني: المرة القديمة مش قايمة.
begin;
select pg_temp.appt(20);
update zad_appointments set starts_at = now() + interval '3 days 7 minutes';
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'rescheduled: nothing');
rollback;
-- «كل ساعة» برا الاتنين (مايسألش ويصعّد كل ساعة)، والمرة الواحدة المتقفلة ولا حاجة.
begin;
select pg_temp.appt(20, 'hourly');
select zad_enqueue_appointment_moments();
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'hourly: not escalated');
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'hourly: not asked');
rollback;
begin;
select pg_temp.appt(20, 'once');
update zad_appointments set status = 'done';
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'once done: nothing');
rollback;
select pg_temp.check(not has_function_privilege('authenticated', 'zad_appointment_occurrence_open(uuid,uuid,timestamptz)', 'execute'), 'not callable by clients');
select 'appointment_recurring_test ok';

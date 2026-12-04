-- E29-1: «عاجل» ماتأكدش في ١٥ دقيقة ⇒ إخطار للطرف المربوط التاني مرة واحدة، والمسؤولية ماتتنقلش.
-- كل حالة جوه معاملة واحدة عشان now() ثابت (فرق الدقيقة بين ١٤ و١٥ مايرعشش).
\set ON_ERROR_STOP on
create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create function pg_temp.hhmm(p_min int) returns text language sql as $$ select to_char((now() - make_interval(mins => p_min)) at time zone 'UTC', 'HH24:MI') $$;
create function pg_temp.urgent() returns bigint language sql as $$ select count(*) from public.zad_voice_moments where moment like 'urgent%' $$;
create function pg_temp.reset() returns void language sql as $$
  delete from public.zad_voice_moments; delete from public.zad_pharmacy_items; delete from public.zad_pharmacy_doses;
  delete from public.zad_dose_log; delete from public.zad_dose_snoozes; delete from public.zad_appointments;
  delete from public.zad_family_shares; $$;

-- mom (a1) المسؤولة، dad (b2) الطرف التاني، uncle (c3) بالغ تالت، kid (d4) قاصر بحساب، lonely (e5) من غير عيلة.
insert into family_members (id, family_id, user_id, alias, role, member_kind, created_at) values
  ('10000000-0000-0000-0000-0000000000a1', 'f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'ماما', 'member', 'parent', now() - interval '9 days'),
  ('10000000-0000-0000-0000-0000000000c3', 'f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000c3', 'خالو', 'admin', 'relative', now() - interval '8 days'),
  ('10000000-0000-0000-0000-0000000000b2', 'f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000b2', 'بابا', 'member', 'spouse', now() - interval '7 days'),
  ('10000000-0000-0000-0000-0000000000d4', 'f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000d4', 'يوسف', 'child', 'child', now() - interval '6 days');
insert into zad_household_members (user_id, display_name, kind) values ('a0000000-0000-0000-0000-0000000000e5', 'ليلى', 'child'),
  ('a0000000-0000-0000-0000-0000000000a1', 'سلمى', 'child');

create function pg_temp.med(p_min int, p_name text default 'أوجمنتين') returns uuid language sql as $$
  insert into public.zad_pharmacy_items (user_id, name, dose_times, family_member_id)
  values ('a0000000-0000-0000-0000-0000000000a1', p_name, pg_temp.hhmm(p_min), '10000000-0000-0000-0000-0000000000d4') returning id $$;

-- ١) ١٤ دقيقة: ولا حاجة.
begin;
select pg_temp.med(14);
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, '14 minutes: nothing');
rollback;

-- ٢) ١٥ دقيقة: إخطار واحد للطرف التاني بس (الزوج قبل الأدمن القريب)، ومرة واحدة، والمسؤولية مكانها.
begin;
select pg_temp.med(15), pg_temp.med(15, 'بنادول');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 1, '15 minutes: one for the whole slot');
select pg_temp.check((select user_id = 'a0000000-0000-0000-0000-0000000000b2' from zad_voice_moments where moment = 'urgent_dose_unconfirmed'), 'the other partner only');
select pg_temp.check((select facts ->> 'subject_name' = 'يوسف' and facts ->> 'primary_name' = 'ماما' and jsonb_array_length(facts -> 'item_ids') = 2 from zad_voice_moments), 'facts');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'no second time');
select pg_temp.check((select bool_and(user_id = 'a0000000-0000-0000-0000-0000000000a1' and family_member_id = '10000000-0000-0000-0000-0000000000d4') from zad_pharmacy_items), 'assignee unchanged');
select pg_temp.check((select zad_urgent_still_relevant(user_id, moment, facts) from zad_voice_moments), 'still relevant while unconfirmed');
-- الأفضلية اتغيرت (الزوج رفض): مايتبعتش لحد تاني على نفس الحدث.
insert into zad_family_shares values ('f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'a0000000-0000-0000-0000-0000000000b2', 'medicines', 'revoked');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'never a second recipient for the same event');
select pg_temp.check((select not zad_urgent_still_relevant(user_id, moment, facts) from zad_voice_moments), 'revoked before sending: dropped');
delete from zad_family_shares;
insert into zad_dose_log (user_id, pharmacy_item_id, taken_at) select user_id, id, now() from zad_pharmacy_items;
select pg_temp.check((select not zad_urgent_still_relevant(user_id, moment, facts) from zad_voice_moments), 'confirmed before sending: dropped');
rollback;

-- ٣) متأكدة (اتاخدت / اتخطت / تأجيل شغال): ولا حاجة.
begin;
select pg_temp.med(20);
insert into zad_pharmacy_doses (user_id, item_id, scheduled_at, taken_at, status) select user_id, id, now() - interval '20 minutes', now(), 'taken' from zad_pharmacy_items;
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'taken: nothing');
update zad_pharmacy_doses set status = 'skipped', taken_at = null;
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'skipped: nothing');
delete from zad_pharmacy_doses;
insert into zad_dose_snoozes select user_id, id, (((now() - interval '20 minutes') at time zone 'UTC')::date + dose_times::time) at time zone 'UTC', now() + interval '10 minutes' from zad_pharmacy_items;
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'active snooze: nothing');
rollback;

-- ٤) رفض الخصوصية: الدوا خاص ⇒ ولا حاجة. الزوج مرفوض ⇒ البالغ المسموح اللي بعده، ولو الاتنين مرفوضين ⇒ ولا حاجة.
begin;
select pg_temp.med(20);
update zad_pharmacy_items set is_private = true;
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'private medicine: nothing');
update zad_pharmacy_items set is_private = false;
insert into zad_family_shares values
  ('f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'a0000000-0000-0000-0000-0000000000b2', 'medicines', 'declined'),
  ('f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'a0000000-0000-0000-0000-0000000000c3', 'medicines', 'revoked');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'every other adult refused: nothing (the minor is never told)');
delete from zad_family_shares where viewer_id = 'a0000000-0000-0000-0000-0000000000c3';
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 1, 'the refusing partner is skipped');
select pg_temp.check((select user_id = 'a0000000-0000-0000-0000-0000000000c3' from zad_voice_moments), 'next permitted adult');
rollback;

-- ٥) مفيش طرف مربوط، دوا بالغ، واسم مش معروف: ولا حاجة. فرد بيت طفل باسمه: إخطار.
begin;
insert into zad_pharmacy_items (user_id, name, dose_times, for_person) values
  ('a0000000-0000-0000-0000-0000000000e5', 'دوا', pg_temp.hhmm(20), 'ليلى'),
  ('a0000000-0000-0000-0000-0000000000a1', 'ضغط', pg_temp.hhmm(20), null),
  ('a0000000-0000-0000-0000-0000000000a1', 'دوا حد', pg_temp.hhmm(20), 'حمادة');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'no linked adult / adult medicine / unknown name: nothing');
insert into zad_pharmacy_items (user_id, name, dose_times, for_person) values ('a0000000-0000-0000-0000-0000000000a1', 'شراب', pg_temp.hhmm(20), 'سلمى');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 1, 'household child by name');
rollback;

-- ٦) اللي اتبلّغ عاجل مايتكررش من دالة المسؤول ولا من تريجر العيلة.
begin;
select pg_temp.med(50);
insert into zad_household_members (user_id, display_name, kind, linked_user_id, guardian_member_id)
  values ('a0000000-0000-0000-0000-0000000000b2', 'أنا', 'self', null, null);
insert into zad_household_members (user_id, display_name, kind, linked_user_id)
  values ('a0000000-0000-0000-0000-0000000000b2', 'ماما', 'spouse', 'a0000000-0000-0000-0000-0000000000a1');
insert into zad_family_shares values ('f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'a0000000-0000-0000-0000-0000000000b2', 'medicines', 'granted');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 1, 'urgent sent');
select pg_temp.check(zad_enqueue_guardian_missed_doses() = 0, 'guardian alert not repeated');
insert into zad_voice_moments (user_id, moment, facts, dedupe_key)
  select 'a0000000-0000-0000-0000-0000000000a1', 'dose_missed', jsonb_build_object('item_ids', jsonb_build_array(id), 'scheduled_at', now() - interval '50 minutes'), 'dm' from zad_pharmacy_items;
select pg_temp.check((select count(*) from zad_voice_moments where moment = 'family_dose_missed') = 0, 'family fanout not repeated');
-- دوا بالغ (من غير إخطار عاجل): دالة المسؤول وتريجر العيلة لسه شغالين زي الأول.
insert into zad_users values ('a0000000-0000-0000-0000-0000000000a1', 'EG');
insert into zad_pharmacy_items (user_id, name, dose_times) values ('a0000000-0000-0000-0000-0000000000a1', 'ضغط', pg_temp.hhmm(60));
select pg_temp.check(zad_enqueue_guardian_missed_doses() = 1, 'guardian alert still works for other medicines');
insert into zad_voice_moments (user_id, moment, facts, dedupe_key)
  select 'a0000000-0000-0000-0000-0000000000a1', 'dose_missed', jsonb_build_object('item_ids', jsonb_build_array(gen_random_uuid()), 'scheduled_at', now() - interval '50 minutes'), 'dm2';
select pg_temp.check((select count(*) from zad_voice_moments where moment = 'family_dose_missed') = 1, 'family fanout still works for other medicines');
rollback;

-- ٧) ميعاد طبي: موافقة tasks شرط، ١٤ لأ، ١٥ أيوه، مرة واحدة، و«تم» يقفل.
create function pg_temp.appt(p_min int) returns void language sql as $$
  insert into public.zad_appointments (user_id, title, starts_at, for_person)
  values ('a0000000-0000-0000-0000-0000000000a1', 'دكتور الأطفال', now() - make_interval(mins => p_min), 'يوسف');
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select user_id, 'appointment_soon', jsonb_build_object('appointment_id', id, 'starts_at', starts_at), 'soon:' || id from public.zad_appointments $$;
create function pg_temp.grant_tasks() returns void language sql as $$
  insert into public.zad_family_shares values ('f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000a1', 'a0000000-0000-0000-0000-0000000000b2', 'tasks', 'granted') $$;

begin;
select pg_temp.appt(20);
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'no tasks consent: nothing');
rollback;
begin;
select pg_temp.grant_tasks();
select pg_temp.appt(14);
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'appointment 14 minutes: nothing');
rollback;
begin;
select pg_temp.grant_tasks();
select pg_temp.appt(15);
update zad_appointments set status = 'done';
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'appointment confirmed: nothing');
update zad_appointments set status = 'upcoming';
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 1, 'appointment 15 minutes: one');
select pg_temp.check((select user_id = 'a0000000-0000-0000-0000-0000000000b2' from zad_voice_moments where moment = 'urgent_appointment_unconfirmed'), 'to the other partner');
select pg_temp.check(zad_enqueue_urgent_unconfirmed() = 0, 'appointment: no second time');
select pg_temp.check((select user_id = 'a0000000-0000-0000-0000-0000000000a1' and status = 'upcoming' from zad_appointments), 'appointment owner and status unchanged');
update zad_appointments set status = 'cancelled';
select pg_temp.check((select not zad_urgent_still_relevant(user_id, moment, facts) from zad_voice_moments where moment = 'urgent_appointment_unconfirmed'), 'cancelled before sending: dropped');
rollback;

select pg_temp.check(not has_function_privilege('authenticated', 'zad_enqueue_urgent_unconfirmed()', 'execute'), 'authenticated cannot enqueue');
select pg_temp.check(not has_function_privilege('authenticated', 'zad_urgent_still_relevant(uuid, text, jsonb)', 'execute'), 'authenticated cannot probe');
select pg_temp.check(has_function_privilege('service_role', 'zad_urgent_still_relevant(uuid, text, jsonb)', 'execute'), 'service_role can');
select 'urgent_unconfirmed_test ok';

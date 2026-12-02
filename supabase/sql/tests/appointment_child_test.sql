-- E29-3: ميعاد القاصر الطبي. بعد سلسلة appointment_recurring_test + appointment_child_scaffold + 20261203000000.
\set ON_ERROR_STOP on
create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
alter table public.zad_appointments add column updated_at timestamptz not null default now() - interval '3 days',
  add column remind_minutes_before integer not null default 30, add column place_label text;

-- ماما a1 (admin)، بابا b2 (spouse)، خالو c3 (دعا الطفل)، يوسف d4 وسلمى d5 قاصرين، غريب e6 في عيلة تانية.
insert into auth.users select ('a0000000-0000-0000-0000-0000000000' || x)::uuid from unnest(array['a1','b2','c3','d4','d5','e6']) x;
insert into family_members (family_id, user_id, alias, role, member_kind, created_at, invited_by)
select ('f0000000-0000-0000-0000-00000000000' || f)::uuid, ('a0000000-0000-0000-0000-0000000000' || u)::uuid, n, r, k,
       now() - make_interval(days => d), case when i is null then null else ('a0000000-0000-0000-0000-0000000000' || i)::uuid end
  from (values (1, 'a1', 'ماما', 'admin', 'parent', 9, null), (1, 'b2', 'بابا', 'member', 'spouse', 8, null),
               (1, 'c3', 'خالو', 'member', 'relative', 7, null), (1, 'd4', 'يوسف', 'child', 'child', 6, 'c3'),
               (1, 'd5', 'سلمى', 'child', 'child', 5, 'a1'), (2, 'e6', 'غريب', 'admin', 'parent', 9, null)) v(f, u, n, r, k, d, i);

create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.appt(p_min int, p_rec text default 'once', p_kind text default 'medical') returns void language sql as $$
  insert into public.zad_appointments (id, user_id, title, kind, starts_at, recurrence)
  values ('c0000000-0000-0000-0000-000000000001', pg_temp.u('d4'), 'دكتور', p_kind, date_trunc('second', now()) - make_interval(mins => p_min), p_rec);
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select user_id, 'appointment_soon', jsonb_build_object('appointment_id', id, 'starts_at', starts_at), 'soon:' || id from public.zad_appointments;
$$;
create function pg_temp.occ() returns timestamptz language sql as $$
  select (facts ->> 'starts_at')::timestamptz from public.zad_voice_moments where moment = 'appointment_soon' $$;
create function pg_temp.confirm(p_who text, p_at timestamptz default pg_temp.occ()) returns text language sql as $$
  select coalesce(r ->> 'reason', 'ok') from public.zad_intent_appointment(pg_temp.u(p_who), 'appointment.occurrence_confirmed',
    jsonb_build_object('item_id', 'c0000000-0000-0000-0000-000000000001', 'occurrence_at', p_at), now()) r $$;
create function pg_temp.asked(p_moment text) returns uuid language sql as $$
  select user_id from public.zad_voice_moments where moment = p_moment $$;
create function pg_temp.relevant(p_moment text) returns boolean language sql as $$
  select public.zad_urgent_still_relevant(user_id, moment, facts) from public.zad_voice_moments where moment = p_moment $$;

-- المسؤول = اللي دعاه (حتى لو فيه أب وأم)، والبديل بالترتيب. invited_by فاضي/غريب/قاصر = الترتيب نفسه.
select pg_temp.check(zad_child_adults(pg_temp.u('d4')) = array[pg_temp.u('c3'), pg_temp.u('a1')], 'inviter first, then the backup ordering');
begin;
update family_members set invited_by = null where user_id = pg_temp.u('d4');
select pg_temp.check(zad_child_adults(pg_temp.u('d4')) = array[pg_temp.u('a1'), pg_temp.u('b2')], 'no inviter: backup ordering');
update family_members set invited_by = pg_temp.u('d5') where user_id = pg_temp.u('d4');
select pg_temp.check(zad_child_adults(pg_temp.u('d4')) = array[pg_temp.u('a1'), pg_temp.u('b2')], 'minor inviter ignored');
update family_members set invited_by = pg_temp.u('e6') where user_id = pg_temp.u('d4');
select pg_temp.check(zad_child_adults(pg_temp.u('d4')) = array[pg_temp.u('a1'), pg_temp.u('b2')], 'outside inviter ignored');
rollback;
select pg_temp.check(zad_child_adults(pg_temp.u('a1')) = '{}', 'adult owner: none');

-- وقت الميعاد: سؤال للمسؤول بس، مرة واحدة، ومن غير موافقة مشاركة؛ والبالغين زي ما هم.
begin;
select pg_temp.appt(5);
select pg_temp.check(zad_enqueue_child_appointments() = 1, 'asked');
select pg_temp.check(zad_enqueue_child_appointments() = 0, 'once');
select pg_temp.check(pg_temp.asked('child_appointment_check') = pg_temp.u('c3'), 'the inviter');
select pg_temp.check((select facts ->> 'child_name' = 'يوسف' and (facts ->> 'starts_at')::timestamptz = pg_temp.occ() from zad_voice_moments where moment = 'child_appointment_check'), 'facts');
select pg_temp.check(pg_temp.relevant('child_appointment_check'), 'relevant');
select pg_temp.check(zad_enqueue_appointment_went_check() + zad_enqueue_urgent_unconfirmed() = 0, 'adult paths skip the minor');
select pg_temp.check(pg_temp.confirm('d5') = 'item_not_found', 'sibling minor refused');
select pg_temp.check(pg_temp.confirm('e6') = 'item_not_found', 'other family refused');
select pg_temp.check(pg_temp.confirm('b2') = 'item_not_found', 'third adult refused');
select pg_temp.check(pg_temp.confirm('c3', null) = 'occurrence_unknown', 'needs the occurrence');
select pg_temp.check(pg_temp.confirm('c3', now() - interval '1 day') = 'occurrence_unknown', 'made-up occurrence refused');
select pg_temp.check((select zad_intent_appointment(pg_temp.u('c3'), 'appointment.updated',
  '{"item_id":"c0000000-0000-0000-0000-000000000001","patch":{"status":"done"}}', now()) ->> 'reason' = 'item_not_found'), 'cannot edit');
select pg_temp.check((select zad_intent_appointment(pg_temp.u('c3'), 'appointment.deleted',
  '{"item_id":"c0000000-0000-0000-0000-000000000001"}', now()) ->> 'reason' = 'item_not_found'), 'cannot delete');
create temp table before on commit drop as select * from zad_appointments;
select pg_temp.check(pg_temp.confirm('c3') = 'ok', 'responsible confirms a one-time one');
select pg_temp.check((select user_id = pg_temp.u('c3') from zad_appointment_confirmations), 'confirmation row');
select pg_temp.check((select a.status = b.status and a.starts_at = b.starts_at and a.updated_at = b.updated_at from zad_appointments a join before b using (id)), 'appointment untouched');
select pg_temp.check(not pg_temp.relevant('child_appointment_check'), 'confirmed: dropped');
rollback;

-- ١٥ دقيقة: إخطار واحد للبديل، باسم المسؤول؛ ومش للقاصر.
begin;
select pg_temp.appt(14);
select pg_temp.check(zad_enqueue_child_appointments() = 1 and pg_temp.asked('urgent_child_appointment_unconfirmed') is null, '14 minutes: only the question');
rollback;
begin;
select pg_temp.appt(20);
select pg_temp.check(zad_enqueue_child_appointments() = 1, 'escalated');
select pg_temp.check(zad_enqueue_child_appointments() = 0, 'once only');
select pg_temp.check(pg_temp.asked('urgent_child_appointment_unconfirmed') = pg_temp.u('a1'), 'one other adult');
select pg_temp.check((select facts ->> 'primary_name' = 'خالو' from zad_voice_moments where moment = 'urgent_child_appointment_unconfirmed'), 'names the responsible');
select pg_temp.check(pg_temp.relevant('urgent_child_appointment_unconfirmed'), 'relevant');
select pg_temp.check((zad_child_adults(pg_temp.u('d4')))[1] = pg_temp.u('c3'), 'responsibility did not move');
update zad_appointments set status = 'done';
select pg_temp.check(not pg_temp.relevant('urgent_child_appointment_unconfirmed'), 'child pressed done: dropped');
select pg_temp.check(pg_temp.confirm('a1') = 'ok', 'backup may confirm, also after done');
rollback;
begin;
select pg_temp.appt(20, 'weekly');
select pg_temp.check(pg_temp.confirm('c3') = 'ok', 'recurring');
select pg_temp.check(zad_enqueue_child_appointments() = 0, 'confirmed: not escalated');
select pg_temp.check((select status = 'upcoming' and recurrence = 'weekly' from zad_appointments), 'series still on');
rollback;
begin;
select pg_temp.appt(20);
select zad_enqueue_child_appointments();
update family_members set role = 'member', member_kind = 'relative' where user_id = pg_temp.u('d4');
select pg_temp.check(not pg_temp.relevant('urgent_child_appointment_unconfirmed'), 'no longer a minor: dropped');
select pg_temp.check(pg_temp.confirm('c3') = 'item_not_found', 'no longer a minor: refused');
rollback;
begin;
select pg_temp.appt(5, 'hourly');
select pg_temp.check(zad_enqueue_child_appointments() = 0, 'hourly: nothing');
select pg_temp.check(pg_temp.confirm('c3') = 'item_not_found', 'hourly: refused');
rollback;
begin;
select pg_temp.appt(5, 'once', 'personal');
select pg_temp.check(zad_enqueue_child_appointments() = 0, 'not medical: nothing');
select pg_temp.check(pg_temp.confirm('c3') = 'item_not_found', 'not medical: refused');
rollback;
begin;
select pg_temp.appt(-60);
select pg_temp.check(pg_temp.confirm('c3') = 'occurrence_unknown', 'not before its time');
rollback;

select pg_temp.check(not has_function_privilege('authenticated', 'zad_child_adults(uuid)', 'execute'), 'adults helper is internal');
select pg_temp.check(not has_function_privilege('authenticated', 'zad_child_appointment_open(uuid,uuid,timestamptz)', 'execute'), 'open helper is internal');
select pg_temp.check(not has_function_privilege('authenticated', 'zad_enqueue_child_appointments()', 'execute'), 'enqueue is cron only');
select 'appointment_child_test ok';

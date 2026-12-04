-- E29: «تم» على المتكرر = تأكيد المرة بس. بعد سلسلة appointment_occurrence_test + 20261203010000.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"e1111111-0000-0000-0000-000000000001"}', false);
select set_config('request.jwt.claim.sub', 'e1111111-0000-0000-0000-000000000001', false);

insert into zad_appointments (id, user_id, title, starts_at, recurrence)
select ('e4000000-0000-0000-0000-00000000000' || n)::uuid, 'e1111111-0000-0000-0000-000000000001', 'تم ' || n,
       now() + interval '1 day', case when n = 3 then 'once' else 'weekly' end
  from generate_series(1, 4) n;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('e4000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.confirms(n int) returns bigint language sql as $$
  select count(*) from public.zad_appointment_confirmations where appointment_id = pg_temp.id(n) $$;
create function pg_temp.status(n int) returns text language sql as $$
  select status from public.zad_appointments where id = pg_temp.id(n) $$;

-- الباب: الحالة زي ما هي، وباقي الـpatch بيتكتب، وفيه تأكيد للمرة الحالية.
select pg_temp.check((zad_commit_my_intent('appointment.updated', 'rd:1',
  jsonb_build_object('item_id', pg_temp.id(1), 'patch', '{"status":"done","title":"اسم جديد"}'::jsonb)) ->> 'ok')::boolean, 'door ok');
select pg_temp.check((select status = 'upcoming' and title = 'اسم جديد' and recurrence = 'weekly' from zad_appointments where id = pg_temp.id(1)), 'series kept, title applied');
select pg_temp.check((select count(*) = 1 and bool_and(c.occurrence_at = a.starts_at and c.user_id = a.user_id)
  from zad_appointment_confirmations c join zad_appointments a on a.id = c.appointment_id where a.id = pg_temp.id(1)), 'current occurrence');

-- كتابة مباشرة (نسخة قديمة): المرة اللي اتبعتلها تذكير، والإعادة بعد ما الكرون ينقل الصف مابتأكدش اللي بعدها.
insert into zad_voice_moments (user_id, moment, facts, dedupe_key)
values ('e1111111-0000-0000-0000-000000000001', 'appointment_soon',
        jsonb_build_object('appointment_id', pg_temp.id(2), 'starts_at', now() - interval '5 minutes'), 'rd:soon');
update zad_appointments set status = 'done' where id = pg_temp.id(2);
update zad_appointments set status = 'done' where id = pg_temp.id(2);
select pg_temp.check(pg_temp.status(2) = 'upcoming' and pg_temp.confirms(2) = 1, 'direct write converted once');
select pg_temp.check((select occurrence_at < now() from zad_appointment_confirmations where appointment_id = pg_temp.id(2)), 'the reminded one');
delete from zad_voice_moments where dedupe_key = 'rd:soon';
update zad_appointments set status = 'done' where id = pg_temp.id(2);
select pg_temp.check(pg_temp.status(2) = 'upcoming' and pg_temp.confirms(2) = 1, 'retry never confirms a future one');

-- رجوع (undo) = كتابة upcoming: بيعدّي.
update zad_appointments set status = 'upcoming', title = 'تم 1' where id = pg_temp.id(1);
select pg_temp.check(pg_temp.status(1) = 'upcoming', 'restore ok');

-- المرة الواحدة و cancelled والمسح زي ما هم.
update zad_appointments set status = 'done' where id = pg_temp.id(3);
select pg_temp.check(pg_temp.status(3) = 'done' and pg_temp.confirms(3) = 0, 'once still ends');
update zad_appointments set status = 'cancelled' where id = pg_temp.id(4);
select pg_temp.check(pg_temp.status(4) = 'cancelled' and pg_temp.confirms(4) = 0, 'cancel ends the series');
delete from zad_appointments where id = pg_temp.id(1);
select pg_temp.check(pg_temp.status(1) is null and pg_temp.confirms(1) = 0, 'delete');

-- «رحت الموعد؟» (20261202220000). بعد urgent_unconfirmed_scaffold + 20261128140000 + 20261202210000 + 20261202220000.
-- كل حالة جوه معاملة واحدة عشان now() ثابت.
\set ON_ERROR_STOP on
create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create function pg_temp.appt(p_min int, p_owner uuid default 'a0000000-0000-0000-0000-0000000000a1') returns void language sql as $$
  insert into public.zad_appointments (user_id, title, starts_at) values (p_owner, 'دكتور', now() - make_interval(mins => p_min));
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select user_id, 'appointment_soon', jsonb_build_object('appointment_id', id, 'starts_at', starts_at), 'soon:' || id from public.zad_appointments $$;

begin;
select pg_temp.appt(0);
select pg_temp.check(zad_enqueue_appointment_went_check() = 1, 'at starts_at: one');
select pg_temp.check((select user_id = 'a0000000-0000-0000-0000-0000000000a1' from zad_voice_moments where moment = 'appointment_went_check'), 'to the owner');
select pg_temp.check((select facts ? 'appointment_id' and facts ? 'starts_at' from zad_voice_moments where moment = 'appointment_went_check'), 'facts');
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'once only');
select pg_temp.check((select status = 'upcoming' from zad_appointments), 'appointment untouched');
rollback;
begin;
select pg_temp.appt(-1);
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'before starts_at: nothing');
rollback;
begin;
select pg_temp.appt(15);
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'window over: nothing');
rollback;
begin;
select pg_temp.appt(5);
update zad_appointments set status = 'done';
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'done: nothing');
update zad_appointments set status = 'upcoming', kind = 'work';
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'not medical: nothing');
update zad_appointments set kind = 'medical', recurrence = 'weekly';
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'recurring: nothing');
rollback;
begin;
insert into family_members (family_id, user_id, role) values ('f0000000-0000-0000-0000-000000000009', 'a0000000-0000-0000-0000-000000000099', 'child');
select pg_temp.appt(5, 'a0000000-0000-0000-0000-000000000099');
select pg_temp.check(zad_enqueue_appointment_went_check() = 0, 'minor owner: nothing');
rollback;

select pg_temp.check(not has_function_privilege('authenticated', 'zad_enqueue_appointment_went_check()', 'execute'), 'authenticated cannot enqueue');
select pg_temp.check(has_function_privilege('service_role', 'zad_enqueue_appointment_went_check()', 'execute'), 'service_role can');
select 'appointment_went_check_test ok';

-- 20261233500000: switching a notification kind off deletes that kind's reads for that user only.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('bbbbbbbb-0000-0000-0000-00000000000b');
insert into public.zad_notification_switches (user_id, kind, enabled) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'appointment', true),
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'trip', true),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'appointment', true);
insert into public.zad_notification_reads (user_id, kind, extracted) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'appointment', '{}'),
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'trip', '{}'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'appointment', '{}');

-- on -> on deletes nothing
update public.zad_notification_switches set enabled = true where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
select pg_temp.check((select count(*) from public.zad_notification_reads) = 3, 'on to on deletes nothing');

-- appointment off: only that user's appointment reads go
update public.zad_notification_switches set enabled = false
  where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and kind = 'appointment';
select pg_temp.check(not exists (select 1 from public.zad_notification_reads where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and kind = 'appointment'), 'appointment reads deleted');
select pg_temp.check(exists (select 1 from public.zad_notification_reads where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and kind = 'trip'), 'trip reads stay');
select pg_temp.check(exists (select 1 from public.zad_notification_reads where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b'), 'other user untouched');

-- deleting an enabled switch row deletes its reads too
delete from public.zad_notification_switches where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and kind = 'trip';
select pg_temp.check((select count(*) from public.zad_notification_reads) = 1, 'row delete clears trip reads, other user stays');

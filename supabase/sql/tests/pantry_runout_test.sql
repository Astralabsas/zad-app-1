-- تعريف واحد لـ«فاضل كام يوم» (20261231910000): العقل/البوت (zad_pantry_runout_for) بيشوفوا نفس أرقام التطبيق.
\set ON_ERROR_STOP on
\set me '''11111111-1111-1111-1111-111111111111'''
\set other '''22222222-2222-2222-2222-222222222222'''

insert into auth.users values (:me), (:other);
insert into public.zad_users (id, country) values (:me, 'SA'), (:other, 'SA');
insert into public.zad_inventory (id, user_id, item_name, quantity, unit, rate_override_per_day) values
  ('00000000-0000-0000-0000-000000000001', :me, 'رز', 6, null, 2),
  ('00000000-0000-0000-0000-000000000002', :me, 'سكر', 6, null, null),
  ('00000000-0000-0000-0000-000000000003', :me, 'لبن', 3, 'لتر', null),
  ('00000000-0000-0000-0000-000000000004', :me, 'عصير', 20, null, null),
  ('00000000-0000-0000-0000-000000000009', :other, 'زيت', 1, null, null);
update public.zad_inventory set opened_at = now() - interval '4 days'
 where id = '00000000-0000-0000-0000-000000000004';
insert into public.zad_consumption values
  (:me, 'رز', 1, 3, true, now()), (:me, 'سكر', 0.5, 3, true, now()), (:me, 'عصير', 1, 3, true, now()),
  (:other, 'زيت', 1, 3, true, now()), (:other, 'سكر', 100, 3, true, now());

set role service_role;
do $$
declare r record; n int;
begin
  select * into r from public.zad_pantry_runout_for('11111111-1111-1111-1111-111111111111') where item_name = 'رز';
  if r.days_left is distinct from 3.0 or r.confidence <> 'known' then raise exception 'override wins: % %', r.days_left, r.confidence; end if;
  select * into r from public.zad_pantry_runout_for('11111111-1111-1111-1111-111111111111') where item_name = 'سكر';
  if r.days_left is distinct from 12.0 or r.confidence <> 'known' then raise exception 'measured rate: % %', r.days_left, r.confidence; end if;
  select * into r from public.zad_pantry_runout_for('11111111-1111-1111-1111-111111111111') where item_name = 'لبن';
  if r.days_left is null or r.confidence <> 'prior' then raise exception 'prior: % %', r.days_left, r.confidence; end if;
  select * into r from public.zad_pantry_runout_for('11111111-1111-1111-1111-111111111111') where item_name = 'عصير';
  if r.days_left is null or r.days_left > 2 or r.confidence <> 'opened' then raise exception 'opened cap: % %', r.days_left, r.confidence; end if;
  select count(*) into n from public.zad_pantry_runout_for('11111111-1111-1111-1111-111111111111') where item_name = 'زيت';
  if n <> 0 then raise exception 'another household leaked'; end if;
end $$;
reset role;

set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :me)::text, false);
do $$
declare n int; bad int;
begin
  begin
    perform * from public.zad_pantry_runout_for('22222222-2222-2222-2222-222222222222');
    raise exception 'authenticated called the service entry';
  exception when insufficient_privilege then null;
  end;
  select count(*), count(*) filter (where item_name = 'زيت') into n, bad from public.zad_pantry_learning();
  if n <> 4 or bad <> 0 then raise exception 'card rows %, leaked %', n, bad; end if;
  if (select days_left from public.zad_pantry_learning() where item_name = 'رز') is distinct from 3.0 then
    raise exception 'the card and the service entry disagree';
  end if;
end $$;

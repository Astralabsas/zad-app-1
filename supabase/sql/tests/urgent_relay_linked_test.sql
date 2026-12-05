-- بند ٥: إخطار البيت المربوط. Scratch only. Order: the urgent_relay_test chain up to 20261203190000, then
--   urgent_relay_linked_scaffold.sql ; 20261227000000_urgent_relay_linked_home.sql ; this file.
\set ON_ERROR_STOP on
create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.f(x int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || x)::uuid $$;
create function pg_temp.tz(p_hour int) returns text language sql as $$
  select 'Etc/GMT' || case when n >= 0 then '-' else '+' end || abs(n)
    from (select case when d > 14 then d - 24 else d end as n
            from (select mod(p_hour - extract(hour from now() at time zone 'UTC')::int + 24, 24) as d) a) b $$;

-- بيت ١: ماما a1 (المسؤولة، نايمة) ويوسف d4 (قاصر). بيت ٢: بابا b2 (أدمن، صاحي) وعمو c3 (مش أدمن).
insert into auth.users select pg_temp.u(x) from unnest(array['a1','b2','c3','d4']) x;
insert into public.family_members (family_id, user_id, alias, role, member_kind)
values (pg_temp.f(1), pg_temp.u('a1'), 'ماما', 'admin', 'parent'), (pg_temp.f(1), pg_temp.u('d4'), 'يوسف', 'child', 'child'),
       (pg_temp.f(2), pg_temp.u('b2'), 'بابا', 'admin', 'parent'), (pg_temp.f(2), pg_temp.u('c3'), 'عمو', 'member', 'relative');
insert into public.zad_users (id) select pg_temp.u(x) from unnest(array['a1','b2','c3','d4']) x;
update public.zad_users set country = pg_temp.tz(14);
update public.zad_users set country = pg_temp.tz(3) where id = pg_temp.u('a1');
insert into public.zad_urgent_relay_consent (user_id, enabled) values (pg_temp.u('a1'), true);

create function pg_temp.child_alert() returns uuid language sql as $$
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  values (pg_temp.u('a1'), 'urgent_child_appointment_unconfirmed',
    jsonb_build_object('child_user_id', pg_temp.u('d4'), 'appointment_id', gen_random_uuid(), 'starts_at', now(),
      'child_name', 'يوسف', 'primary_name', 'ماما', 'title', 'دكتور سري'), 'urgent_child_appt:1')
  returning id $$;

create temp table m as select pg_temp.child_alert() as id;
select pg_temp.check(public.zad_urgent_relay((select id from m)) is null, 'no link, nothing');

create temp table l as
  with x as (insert into public.zad_family_links (family_id, other_family_id, invited_by, accepted_by)
             values (pg_temp.f(1), pg_temp.f(2), pg_temp.u('a1'), pg_temp.u('b2')) returning id)
  select id from x;
select pg_temp.check(public.zad_urgent_relay((select id from m)) is null, 'a link alone opens nothing');

insert into public.zad_custody_children (link_id, family_a, family_b, a_member_id, b_name)
select (select id from l), pg_temp.f(1), pg_temp.f(2), m.id, 'جو' from public.family_members m where m.user_id = pg_temp.u('d4');
insert into public.zad_custody_schedules (child_id, status) select id, 'pending' from public.zad_custody_children;
select pg_temp.check(public.zad_urgent_relay((select id from m)) is null, 'a pending schedule is not consent');
update public.zad_custody_schedules set status = 'active';

select pg_temp.check(public.zad_urgent_relay((select id from m)) = pg_temp.u('b2'), 'the other home admin, once');
select pg_temp.check(public.zad_urgent_relay((select id from m)) is null, 'once');
select pg_temp.check((select user_id = pg_temp.u('a1') and facts ->> 'title' = 'دكتور سري'
  from public.zad_voice_moments where id = (select id from m)), 'the responsible keeps her alert untouched');
select pg_temp.check((select facts ->> 'child_name' = 'جو' and not facts ? 'title' and not facts ? 'primary_name'
    and not facts ? 'relayed_from_name' and facts ->> 'linked' = (select id::text from l)
  from public.zad_voice_moments where facts ? 'linked'), 'the notice only, in the viewer home''s words');
update public.zad_family_links set status = 'revoked';
select pg_temp.check(not public.zad_urgent_relay_relevant(user_id, moment, facts), 'revoked before sending')
  from public.zad_voice_moments where facts ? 'linked';
update public.zad_family_links set status = 'active';

-- ميعاد ماما نفسها: الربط مابيفتحوش أبداً.
delete from public.zad_voice_moments;
insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
values (pg_temp.u('a1'), 'urgent_appointment_unconfirmed',
  jsonb_build_object('owner_user_id', pg_temp.u('d4'), 'appointment_id', gen_random_uuid(), 'starts_at', now()), 'urgent_appt:1');
select pg_temp.check(public.zad_urgent_relay(id) is null, 'adult appointments never cross') from public.zad_voice_moments;

-- جرعة: بالمشاركة بالاسم بس.
delete from public.zad_voice_moments;
create temp table p as
  with x as (insert into public.zad_pharmacy_items (user_id, name) values (pg_temp.u('a1'), 'شراب') returning id)
  select id from x;
insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
select pg_temp.u('a1'), 'urgent_dose_unconfirmed', jsonb_build_object('patient_user_id', pg_temp.u('a1'),
  'primary_name', 'ماما', 'subject_name', 'يوسف', 'medicine_name', 'شراب', 'item_ids', jsonb_build_array((select id from p))), 'urgent_dose:1';
select pg_temp.check(public.zad_urgent_relay(id) is null, 'no medicine share, no notice') from public.zad_voice_moments;
insert into public.zad_home_link_med_shares select (select id from l), pg_temp.u('a1'), pg_temp.u('c3'), pg_temp.f(1), pg_temp.f(2);
select pg_temp.check(public.zad_urgent_relay(id) = pg_temp.u('c3'), 'only the named viewer') from public.zad_voice_moments;
select pg_temp.check((select not facts ? 'primary_name' from public.zad_voice_moments where facts ? 'linked'), 'no other-home names');
\echo urgent_relay_linked_test: all checks passed

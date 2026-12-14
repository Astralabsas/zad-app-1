-- 3.1هـ: pharmacy.item_saved / quantity_confirmed / dose_snoozed من الباب. بعد سلسلة visibility_matrix + 20261232110000. Scratch بس.
-- الباب بيتنادى عبر zad_intent_pharmacy (الغلاف مش في السلسلة دي)، والتكرار بـid الصف نفسه (client_event_id بتراجعه zad_commit_intent).
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
create table if not exists public.zad_dose_snoozes (
  user_id uuid not null, item_id uuid not null references public.zad_pharmacy_items(id) on delete cascade,
  scheduled_at timestamptz not null, snooze_until timestamptz not null, primary key (user_id, item_id, scheduled_at));
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set o '''00000000-0000-0000-0000-0000000000e1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set i1 '''d0000000-0000-0000-0000-000000000001'''
\set i2 '''d0000000-0000-0000-0000-000000000002'''
\set ik '''d0000000-0000-0000-0000-0000000000a9'''

-- a وb في نفس العيلة (a admin)، k قاصر فيها، o غريب.
insert into auth.users values (:a), (:b), (:k), (:o);
insert into public.family_groups (id) values (:fam);
insert into public.family_members (family_id, user_id, role) values (:fam, :a, 'admin'), (:fam, :b, 'member'), (:fam, :k, 'child');
insert into public.zad_pharmacy_items (id, user_id, name, remaining_quantity, dose_carry) values (:i2, :b, 'دوا ب', 7, 0.5);

-- إضافة بـid العميل، ونفس الـid تاني = صف واحد.
select pg_temp.check((public.zad_intent_pharmacy(:a, 'pharmacy.item_saved', jsonb_build_object('id', :i1::text, 'user_id', :a::text, 'name', 'بنادول',
  'dosage', '500', 'category', 'مسكن', 'unit', 'قرص', 'dose_times', '08:00,20:00', 'daily_dose_count', 2, 'price', 12.5, 'is_recurring', true), now()) ->> 'ok')::boolean, 'add ok');
select pg_temp.check((public.zad_intent_pharmacy(:a, 'pharmacy.item_saved', jsonb_build_object('id', :i1::text, 'name', 'بنادول', 'dosage', '1000'), now()) ->> 'ok')::boolean, 'same id again ok');
select pg_temp.check((select count(*) = 1 and bool_and(user_id = :a and dosage = '1000' and daily_dose_count = 2 and price = 12.5 and is_recurring and dose_times = '08:00,20:00')
  from public.zad_pharmacy_items where id = :i1), 'one row; fields not sent kept');
-- تعديل كامل: الأعمدة المبعوتة بس، والـnull الصريح بيمسح العمود الاختياري.
select pg_temp.check((public.zad_intent_pharmacy(:a, 'pharmacy.item_saved', jsonb_build_object('id', :i1::text, 'name', 'بنادول إكسترا', 'dosage', null,
  'daily_dose_count', 3, 'price', null), now()) ->> 'ok')::boolean, 'full edit ok');
select pg_temp.check((select name = 'بنادول إكسترا' and dosage is null and daily_dose_count = 3 and price = 12.5 from public.zad_pharmacy_items where id = :i1), 'edit applied, price kept');

-- مرفوض: دوا حد تاني (حتى في نفس العيلة)، user_id تاني، اسم فاضي، id مش uuid.
select pg_temp.check(public.zad_intent_pharmacy(:a, 'pharmacy.item_saved', jsonb_build_object('id', :i2::text, 'name', 'سرقة'), now()) ->> 'reason' = 'item_not_found', 'another member row refused');
select pg_temp.check((select name = 'دوا ب' from public.zad_pharmacy_items where id = :i2), 'another member row untouched');
select pg_temp.check(public.zad_intent_pharmacy(:o, 'pharmacy.item_saved', jsonb_build_object('id', :i1::text, 'name', 'x'), now()) ->> 'reason' = 'item_not_found', 'other family refused');
select pg_temp.check(public.zad_intent_pharmacy(:a, 'pharmacy.item_saved', jsonb_build_object('id', gen_random_uuid()::text, 'user_id', :b::text, 'name', 'لـب'), now()) ->> 'reason' = 'member_not_granted', 'cannot add for another user');
select pg_temp.check(not exists (select 1 from public.zad_pharmacy_items where name = 'لـب'), 'nothing written for another user');
select pg_temp.check(public.zad_intent_pharmacy(:a, 'pharmacy.item_saved', jsonb_build_object('id', gen_random_uuid()::text, 'name', ' '), now()) ->> 'reason' = 'name_invalid', 'name required');
select pg_temp.check(public.zad_intent_pharmacy(:a, 'pharmacy.item_saved', jsonb_build_object('id', 'x', 'name', 'زيت'), now()) ->> 'reason' = 'item_id_invalid', 'id must be uuid');

-- الطفل: مايعملش حاجة من الباب (إضافة، تعديل، تأكيد كمية، تأجيل) حتى على صفه هو.
reset role;
insert into public.zad_pharmacy_items (id, user_id, name, remaining_quantity) values (:ik, :k, 'فيتامين', 4);
select pg_temp.check(public.zad_intent_pharmacy(:k, 'pharmacy.item_saved', jsonb_build_object('id', gen_random_uuid()::text, 'name', 'دوا قاصر'), now()) ->> 'reason' = 'member_not_granted', 'child cannot add');
select pg_temp.check(public.zad_intent_pharmacy(:k, 'pharmacy.item_saved', jsonb_build_object('id', :ik::text, 'name', 'غيّرت'), now()) ->> 'reason' = 'member_not_granted', 'child cannot edit even its own');
select pg_temp.check(public.zad_intent_pharmacy(:k, 'pharmacy.quantity_confirmed', jsonb_build_object('item_id', :ik::text, 'quantity', 99), now()) ->> 'reason' = 'member_not_granted', 'child cannot confirm a count');
select pg_temp.check((public.zad_intent_pharmacy(:k, 'pharmacy.dose_snoozed', jsonb_build_object('item_id', :ik::text, 'scheduled_at', '2026-12-14T08:00:00Z', 'minutes', 15), now()) ->> 'ok')::boolean, 'child can snooze its own dose');
select pg_temp.check((select count(*) = 1 from public.zad_dose_snoozes where item_id = :ik and user_id = :k), 'child snooze row written');
insert into public.zad_pharmacy_items (id, user_id, name) values ('d0000000-0000-0000-0000-0000000000b9', :a, 'دوا الأب');
select pg_temp.check(public.zad_intent_pharmacy(:k, 'pharmacy.dose_snoozed', jsonb_build_object('item_id', 'd0000000-0000-0000-0000-0000000000b9', 'scheduled_at', now(), 'minutes', 15), now()) ->> 'reason' = 'item_not_found', 'child cannot snooze another member''s dose');
select pg_temp.check((select name = 'فيتامين' and remaining_quantity = 4 from public.zad_pharmacy_items where id = :ik), 'child row untouched');
-- وولي الأمر مايكتبش على دوا الطفل ولا على دوا ب من غير موافقة.
select pg_temp.check(public.zad_intent_pharmacy(:a, 'pharmacy.quantity_confirmed', jsonb_build_object('item_id', :ik::text, 'quantity', 1), now()) ->> 'reason' = 'item_not_found', 'guardian cannot confirm the child''s count');

-- تأكيد الكمية: صفه بس، بيصفّر dose_carry.
update public.zad_pharmacy_items set dose_carry = 0.5 where id = :i1;
select pg_temp.check((public.zad_intent_pharmacy(:a, 'pharmacy.quantity_confirmed', jsonb_build_object('item_id', :i1::text, 'quantity', 30, 'at', '2026-12-14T10:00:00Z'), now()) ->> 'ok')::boolean, 'confirm ok');
select pg_temp.check((select remaining_quantity = 30 and dose_carry = 0 and qty_confirmed_at = '2026-12-14T10:00:00Z' from public.zad_pharmacy_items where id = :i1), 'count, carry and stamp set');
select pg_temp.check(public.zad_intent_pharmacy(:a, 'pharmacy.quantity_confirmed', jsonb_build_object('item_id', :i2::text, 'quantity', 1), now()) ->> 'reason' = 'item_not_found', 'cannot confirm another member''s count');
select pg_temp.check(public.zad_intent_pharmacy(:a, 'pharmacy.quantity_confirmed', jsonb_build_object('item_id', :i1::text, 'quantity', -1), now()) ->> 'reason' = 'qty_invalid', 'quantity not negative');
select pg_temp.check((select remaining_quantity = 7 and dose_carry = 0.5 from public.zad_pharmacy_items where id = :i2), 'other member count untouched');

-- التأجيل (النوع الموجود): صفه بس، ونفس الخانة = صف واحد.
select pg_temp.check((public.zad_intent_pharmacy(:a, 'pharmacy.dose_snoozed', jsonb_build_object('item_id', :i1::text, 'scheduled_at', '2026-12-14T08:00:00Z', 'minutes', 15), now()) ->> 'ok')::boolean, 'snooze ok');
select pg_temp.check((public.zad_intent_pharmacy(:a, 'pharmacy.dose_snoozed', jsonb_build_object('item_id', :i1::text, 'scheduled_at', '2026-12-14T08:00:00Z', 'minutes', 30), now()) ->> 'ok')::boolean, 'snooze again ok');
select pg_temp.check((select count(*) = 1 and bool_and(snooze_until > now() + interval '29 minutes') from public.zad_dose_snoozes where item_id = :i1), 'one snooze row, latest wins');
select pg_temp.check(public.zad_intent_pharmacy(:a, 'pharmacy.dose_snoozed', jsonb_build_object('item_id', :i2::text, 'scheduled_at', '2026-12-14T08:00:00Z', 'minutes', 15), now()) ->> 'reason' = 'item_not_found', 'cannot snooze another member''s dose');

-- دالة العميل مقفولة على السيرفر نفسه.
set role service_role;
do $$ begin
  perform zad_intent_pharmacy_client('00000000-0000-0000-0000-0000000000a1', 'pharmacy.item_saved', '{}'::jsonb, now());
  raise exception 'FAILED: service_role can call zad_intent_pharmacy_client';
exception when insufficient_privilege then null;
end $$;
reset role;

select 'pharmacy_door: all checks passed';

-- دوا بيتمسح يفضل في التاريخ، الكورس بيخلص، ومسح الحساب مابيسيبش حاجة. بعد سلسلة تست باب الصيدلية.
\set ON_ERROR_STOP on
begin;
insert into auth.users values ('99999999-9999-9999-9999-999999999999');
insert into zad_pharmacy_items (id, user_id, name, course_ends_on) values
  ('10000000-0000-0000-0000-000000000001', '99999999-9999-9999-9999-999999999999', 'مضاد', current_date - 2),
  ('10000000-0000-0000-0000-000000000002', '99999999-9999-9999-9999-999999999999', 'كورس شغال', current_date + 5),
  ('10000000-0000-0000-0000-000000000003', '99999999-9999-9999-9999-999999999999', 'ضغط', null);
delete from zad_pharmacy_items where id = '10000000-0000-0000-0000-000000000003';
select zad_end_medicine_courses();
do $$ begin
  assert (select stop_reason from zad_medicine_history where name = 'ضغط') = 'stopped', 'delete keeps a history row';
  assert (select stop_reason from zad_medicine_history where name = 'مضاد') = 'course_ended', 'ended course';
  assert (select count(*) from zad_pharmacy_items where user_id = '99999999-9999-9999-9999-999999999999') = 1, 'running course stays';
end $$;
-- restore: رجوع الصف بيشيل نسخته.
insert into zad_pharmacy_items (id, user_id, name) values ('10000000-0000-0000-0000-000000000003', '99999999-9999-9999-9999-999999999999', 'ضغط');
do $$ begin assert not exists (select 1 from zad_medicine_history where name = 'ضغط'), 'restore removes history'; end $$;
-- الباب بيكتب course_ends_on.
insert into zad_users values ('99999999-9999-9999-9999-999999999999', 'س');
do $$ declare r jsonb; begin
  r := zad_commit_intent(jsonb_build_object('user_id', '99999999-9999-9999-9999-999999999999', 'kind', 'pharmacy.updated',
    'client_event_id', 'course-1', 'payload', jsonb_build_object('item_id', '10000000-0000-0000-0000-000000000003',
    'patch', jsonb_build_object('course_ends_on', '2030-01-01'))));
  assert (r ->> 'ok')::boolean, r::text;
  assert (select course_ends_on from zad_pharmacy_items where id = '10000000-0000-0000-0000-000000000003') = '2030-01-01';
end $$;
-- undo لإضافة، وحساب بقى purged: النسخة بتختفي.
delete from zad_pharmacy_items where id = '10000000-0000-0000-0000-000000000002';
insert into agent_actions (target_table, target_id) values ('zad_pharmacy_items', '10000000-0000-0000-0000-000000000002');
update agent_actions set undone_at = now();
do $$ begin assert not exists (select 1 from zad_medicine_history where name = 'كورس شغال'), 'undone add leaves no history'; end $$;
insert into zad_account_deletions values ('99999999-9999-9999-9999-999999999999', 'pending');
update zad_account_deletions set status = 'purged';
do $$ begin assert (select count(*) from zad_medicine_history) = 0, 'purged account keeps no history'; end $$;
delete from zad_pharmacy_items where id = '10000000-0000-0000-0000-000000000003';
insert into zad_pharmacy_items (id, user_id, name) values ('10000000-0000-0000-0000-000000000004', '99999999-9999-9999-9999-999999999999', 'x');
-- مسح الحساب: لا المسح نفسه بيتنسخ، ومسح auth.users بياخد القديم معاه.
select set_config('zad.delete_context', 'account_purge', true);
delete from zad_pharmacy_items where user_id = '99999999-9999-9999-9999-999999999999';
do $$ begin assert (select count(*) from zad_medicine_history) = 1, 'purge writes no history'; end $$;
delete from auth.users where id = '99999999-9999-9999-9999-999999999999';
do $$ begin assert (select count(*) from zad_medicine_history) = 0, 'auth delete cascades'; end $$;
rollback;

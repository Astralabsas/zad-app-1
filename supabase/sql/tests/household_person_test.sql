-- v2 1.2: household.person_added / person_removed من الباب. السلسلة في edge-functions.yml.
\set ON_ERROR_STOP on
grant select on public.zad_household_members to authenticated;

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

-- أب وطفلة بحساب في عيلة واحدة، وغريب لوحده.
insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000c'),
  ('aaaaaaaa-0000-0000-0000-00000000000d');
insert into public.zad_users (id, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'بابا'),
  ('aaaaaaaa-0000-0000-0000-00000000000c', 'سارة'), ('aaaaaaaa-0000-0000-0000-00000000000d', 'غريب');
insert into public.family_groups (id) values ('f0000000-0000-0000-0000-00000000000f');
insert into public.family_members (id, family_id, user_id, role, alias) values
  ('a1000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-00000000000f', 'aaaaaaaa-0000-0000-0000-00000000000a', 'admin', 'بابا'),
  ('a1000000-0000-0000-0000-000000000003', 'f0000000-0000-0000-0000-00000000000f', 'aaaaaaaa-0000-0000-0000-00000000000c', 'child', 'سارة');

select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-0000-0000-0000-00000000000a"}', false);

-- إضافة بالعمر
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:1',
  '{"name":"  يوسف ","relation":"son","age":7}') ->> 'ok')::boolean, 'adds a son by age');
select pg_temp.check((select kind = 'child' and relation = 'son' and birth_year = extract(year from now())::int - 7
    and linked_user_id is null and not synced_from_family
  from public.zad_household_members where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and display_name = 'يوسف'), 'row shape');
select pg_temp.check((select source = 'manual' and payload::text not like '%يوسف%' and not payload ? 'birth_year' and not payload ? 'age'
  from public.zad_events where client_event_id = 'hp:1'), 'ledger holds no name or age');
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:1',
  '{"name":"يوسف","relation":"son","age":7}') ->> 'duplicate')::boolean, 'replay is duplicate');
-- بسنة الميلاد، بالغ
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:2',
  '{"name":"أمينة","relation":"mother","birth_year":1955}') ->> 'ok')::boolean, 'adds by birth year');
select pg_temp.check((select kind = 'adult' from public.zad_household_members where display_name = 'أمينة'), 'adult from age');

-- رفض: من غير تخمين
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:3',
  '{"name":"علي","relation":"son"}') ->> 'reason') = 'age_invalid', 'age is required');
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:4',
  '{"name":"علي","age":4}') ->> 'reason') = 'relation_invalid', 'relation is required');
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:5',
  '{"name":" ","relation":"son","age":4}') ->> 'reason') = 'person_name_invalid', 'name is required');
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:6',
  '{"name":"علي","relation":"son","age":130}') ->> 'reason') = 'age_invalid', 'age range');
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:7',
  '{"name":"امينه","relation":"mother","age":60}') ->> 'reason') = 'person_exists', 'same name is not written twice');
-- صف مزامنة العيلة (سارة) مايتكررش ومايتمسحش من هنا
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:8',
  '{"name":"سارة","relation":"daughter","age":9}') ->> 'reason') = 'person_exists', 'family person not duplicated');
select pg_temp.check((public.zad_commit_my_intent('household.person_removed', 'hp:9', jsonb_build_object('member_id',
  (select id from public.zad_household_members where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and synced_from_family))) ->> 'reason')
  = 'person_from_family', 'family person not removable here');
select pg_temp.check((public.zad_commit_my_intent('household.person_removed', 'hp:10', jsonb_build_object('member_id',
  public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000a'))) ->> 'reason') = 'member_not_found', 'self not removable');
select pg_temp.check((public.zad_commit_my_intent('household.person_removed', 'hp:11',
  '{"member_id":"nope"}') ->> 'reason') = 'member_not_found', 'bad id');

-- غريب مايمسحش فرد بيت تاني
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-0000-0000-0000-00000000000d"}', false);
select pg_temp.check((public.zad_commit_my_intent('household.person_removed', 'hp:12', jsonb_build_object('member_id',
  (select id from public.zad_household_members where display_name = 'يوسف'))) ->> 'reason') = 'member_not_found', 'other home reads as missing');

-- حساب الطفل مايضيفش
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-0000-0000-0000-00000000000c"}', false);
select pg_temp.check((public.zad_commit_my_intent('household.person_added', 'hp:13',
  '{"name":"علي","relation":"brother","age":4}') ->> 'reason') = 'child_account', 'child account refused');

-- المسح بيمسح الاسم والعمر
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-0000-0000-0000-00000000000a"}', false);
select set_config('t.yousef', (select id::text from public.zad_household_members where display_name = 'يوسف'), false);
select pg_temp.check((public.zad_commit_my_intent('household.person_removed', 'hp:14',
  jsonb_build_object('member_id', current_setting('t.yousef'))) ->> 'ok')::boolean, 'removes');
select pg_temp.check((select archived_at is not null and display_name = 'فرد سابق' and birth_year is null and relation is null
  from public.zad_household_members where id = current_setting('t.yousef')::uuid), 'scrubbed');

-- العقل (service) من نفس الباب بمصدر model
select set_config('request.jwt.claims', '{}', false);
select pg_temp.check((public.zad_commit_intent('{"user_id":"aaaaaaaa-0000-0000-0000-00000000000d","kind":"household.person_added","client_event_id":"hp:15","source":"manual","payload":{"name":"ليلى","relation":"spouse","age":30}}') ->> 'ok')::boolean, 'server door');

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_intent_household(uuid, text, jsonb, timestamptz)', 'execute'), 'domain function closed');
select pg_temp.check(not has_table_privilege('authenticated', 'public.zad_household_members', 'insert'), 'no direct insert');

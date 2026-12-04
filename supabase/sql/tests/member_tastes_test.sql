-- E33 7.9 (20261209000200). أ = أدمن، ب = بالغ بحساب، ج = طفل من غير حساب، د = برّه العيلة.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.as_user(p text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false) $$;
create function pg_temp.set_taste(p_member uuid, p_item text, p_liked boolean) returns jsonb language sql as $$
  select public.zad_commit_my_intent('trait.taste_set', gen_random_uuid()::text,
    jsonb_strip_nulls(jsonb_build_object('family_member_id', p_member, 'item', p_item, 'liked', p_liked))) $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000b'),
  ('aaaaaaaa-0000-0000-0000-00000000000d');
insert into public.family_groups values ('bbbbbbbb-0000-0000-0000-000000000001');
insert into public.family_members (id, family_id, user_id, role) values
  ('cccccccc-0000-0000-0000-00000000000a', 'bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000a', 'admin'),
  ('cccccccc-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000b', 'member'),
  ('cccccccc-0000-0000-0000-00000000000c', 'bbbbbbbb-0000-0000-0000-000000000001', null, 'child');

select pg_temp.check(not has_table_privilege('authenticated', 'public.zad_member_tastes', 'select,insert,update,delete'), 'table closed');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_household_tastes(uuid)', 'execute'), 'household list is server only');

set role authenticated;
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((pg_temp.set_taste(null, 'سبانخ', false) ->> 'ok')::boolean, 'own');
select pg_temp.check((pg_temp.set_taste(null, 'سبانخ', false) ->> 'ok')::boolean, 'same again updates');
select pg_temp.check(jsonb_array_length(public.zad_member_tastes() -> 'tastes') = 1, 'one row');

select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
-- ذوق البالغ مايتشافش ولا يتكتب من الأدمن.
select pg_temp.check(public.zad_member_tastes('cccccccc-0000-0000-0000-00000000000b') ->> 'reason' = 'not_allowed', 'adult is private');
select pg_temp.check(pg_temp.set_taste('cccccccc-0000-0000-0000-00000000000b', 'بامية', true) ->> 'reason' = 'not_allowed', 'no write for adult');
-- الطفل: الأدمن بيكتب ويشوف.
select pg_temp.check((pg_temp.set_taste('cccccccc-0000-0000-0000-00000000000c', 'ملوخية', true) ->> 'ok')::boolean, 'child by holder');
select pg_temp.check(public.zad_member_tastes('cccccccc-0000-0000-0000-00000000000c') -> 'tastes' -> 0 ->> 'item' = 'ملوخية', 'child shown');

select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000d');
select pg_temp.check(public.zad_member_tastes('cccccccc-0000-0000-0000-00000000000c') ->> 'reason' = 'not_allowed', 'outsider');
reset role;

select pg_temp.check(public.zad_household_tastes('aaaaaaaa-0000-0000-0000-00000000000a')
  = '{"likes": ["ملوخية"], "dislikes": ["سبانخ"]}'::jsonb, 'household list, no names');
select pg_temp.check(public.zad_household_tastes('aaaaaaaa-0000-0000-0000-00000000000d')
  = '{"likes": [], "dislikes": []}'::jsonb, 'another home sees nothing');

-- كلامه في الشات: السيرفر من غير JWT، عن نفسه بس.
select set_config('request.jwt.claims', '', false);
select pg_temp.check((public.zad_intent_taste('aaaaaaaa-0000-0000-0000-00000000000d', 'trait.taste_set',
  '{"item": "سمك", "liked": false, "source": "said"}') ->> 'ok')::boolean, 'said, no family');
select pg_temp.check(public.zad_intent_taste('aaaaaaaa-0000-0000-0000-00000000000a', 'trait.taste_set',
  '{"item": "سمك", "liked": false, "family_member_id": "cccccccc-0000-0000-0000-00000000000c"}') ->> 'reason' = 'not_allowed', 'others need the app');

set role authenticated;
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((public.zad_commit_my_intent('trait.taste_remove', 'rm1',
  jsonb_build_object('taste_id', public.zad_member_tastes() -> 'tastes' -> 0 ->> 'id')) ->> 'ok')::boolean, 'remove own');
select pg_temp.check(jsonb_array_length(public.zad_member_tastes() -> 'tastes') = 0, 'gone');
reset role;
select 'member_tastes_test: ok';

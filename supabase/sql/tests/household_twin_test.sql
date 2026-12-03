-- E33-1 (20261203050000): zad_household_twin. بعد سلسلة household_privacy + المايجريشن.
-- أ = صاحب البيت، ب = حساب تاني، ج = قاصر.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.fails(q text) returns boolean language plpgsql as $$
begin execute q; return false; exception when others then return true; end $$;
create function pg_temp.as_user(p text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false) $$;
create function pg_temp.row_of(p_key text, p_days int, p_last date, p_conf numeric) returns jsonb language sql as $$
  select jsonb_build_object('trait', 'staple', 'key', p_key, 'evidence_count', 5, 'window_days', 240, 'confidence', p_conf,
    'value', jsonb_build_object('item', p_key, 'cycle_days', p_days, 'first_bought', p_last - 30, 'last_bought', p_last)) $$;
create function pg_temp.verdict(p_id uuid, p_verdict text, p_cid text) returns jsonb language sql as $$
  select public.zad_commit_my_intent('trait.verdict', p_cid, jsonb_build_object('twin_id', p_id, 'verdict', p_verdict)) $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000b'),
  ('aaaaaaaa-0000-0000-0000-00000000000c');
insert into public.zad_users (id, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'أ'),
  ('aaaaaaaa-0000-0000-0000-00000000000b', 'ب'), ('aaaaaaaa-0000-0000-0000-00000000000c', 'ج');
insert into public.family_groups (id) values ('bbbbbbbb-0000-0000-0000-000000000001');
insert into public.family_members (family_id, user_id, role) values
  ('bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000c', 'child');

-- الذبول: دورة ٧ أيام. جوه الدورة = كاملة، دورتين بعدها = نص، تلاتة = ربع.
select pg_temp.check(public.zad_twin_weight(0.8, current_date - 7, 7) = 0.8, 'inside the cycle');
select pg_temp.check(public.zad_twin_weight(0.8, current_date - 14, 7) = 0.4, 'one cycle overdue');
select pg_temp.check(public.zad_twin_weight(0.8, current_date - 21, 7) = 0.2, 'two cycles overdue');

-- العميل مايكتبش في الجدول ولا يندَه كاتب العامل.
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_twin_write_staples(uuid, jsonb)', 'execute'), 'writer is server only');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_twin_apply_verdict(uuid, jsonb)', 'execute'), 'apply is behind the door');
select pg_temp.check(not has_table_privilege('authenticated', 'public.zad_household_twin', 'insert,update,delete'), 'no client writes');
select pg_temp.check(not has_table_privilege('authenticated', 'public.zad_twin_verdict_counts', 'select'), 'the measure is server only');

select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', jsonb_build_array(
  pg_temp.row_of('لبن', 7, current_date - 7, 1), pg_temp.row_of('رز', 30, current_date - 5, 0.5),
  pg_temp.row_of('شاي', 7, current_date - 40, 1), pg_temp.row_of('سكر', 30, current_date - 5, 0.8)));
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000b', jsonb_build_array(pg_temp.row_of('عيش', 2, current_date, 1)));
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000c', jsonb_build_array(pg_temp.row_of('لبن', 7, current_date, 1)));
select pg_temp.check((select count(*) from public.zad_household_twin where user_id = 'aaaaaaaa-0000-0000-0000-00000000000c') = 0, 'a minor gets no traits');

create temp table ids as select key, id from public.zad_household_twin where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
grant select on ids to authenticated;

set role authenticated;
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
-- بيشوف سماته بس، والباهتة (شاي) متستخبية.
select pg_temp.check((select string_agg(item, ',' order by item) from public.zad_my_staples) = 'رز,سكر,لبن', 'own, not faded');
select pg_temp.check((select confidence_pct = 100 and evidence_count = 5 and window_days = 240 and cycle_days = 7
  and last_bought = current_date - 7 and computed_at is not null and verdict is null from public.zad_my_staples where item = 'لبن'), 'why');
-- «صح» و«غلط» من الباب.
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'رز'), 'right', 'v1') ->> 'ok')::boolean, 'right');
select pg_temp.check((select verdict from public.zad_my_staples where item = 'رز') = 'right', 'right shown');
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'لبن'), 'wrong', 'v2') ->> 'ok')::boolean, 'wrong');
select pg_temp.check(not exists (select 1 from public.zad_my_staples where item = 'لبن'), 'wrong is gone');
select pg_temp.check(pg_temp.verdict((select id from ids where key = 'لبن'), 'right', 'v3') ->> 'reason' = 'twin_marked_wrong', 'wrong is final');
select pg_temp.check(pg_temp.verdict((select id from ids where key = 'سكر'), 'maybe', 'v4') ->> 'reason' = 'bad_verdict', 'verdict values');
select pg_temp.check(pg_temp.verdict(null, 'wrong', 'v5') ->> 'reason' = 'twin_not_found', 'no row');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((select count(*) from public.zad_my_staples) = 1, 'another account sees only its own');
select pg_temp.check(pg_temp.verdict((select id from ids where key = 'سكر'), 'wrong', 'v6') ->> 'reason' = 'twin_not_found', 'not another account''s');
reset role;
select set_config('request.jwt.claims', '', false);

-- العامل تاني: «غلط» مابتتكتبش ولا بتتمسح، و«صح» بتتحدّث أرقامها وتفضل «صح»، واللي دليله راح ومالوش رأي بيتمسح.
create temp table before_wrong as select * from public.zad_household_twin where key = 'لبن' and user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', jsonb_build_array(
  pg_temp.row_of('لبن', 3, current_date, 0.9), pg_temp.row_of('رز', 20, current_date, 0.75)));
select pg_temp.check((select to_jsonb(t) from public.zad_household_twin t join before_wrong b using (id))
  = (select to_jsonb(b) from before_wrong b), 'wrong is never rewritten');
select pg_temp.check((select value ->> 'cycle_days' = '20' and user_override ->> 'verdict' = 'right'
  from public.zad_household_twin where key = 'رز'), 'right survives a refresh');
select pg_temp.check((select string_agg(key, ',' order by key) from public.zad_household_twin
  where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a') = 'رز,لبن', 'no evidence, no trait');
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', '[]'::jsonb);
select pg_temp.check((select count(*) from public.zad_household_twin where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a') = 2, 'verdicts are kept');
select pg_temp.check(pg_temp.fails($q$select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', null)$q$), 'null is not empty');

-- القياس.
select pg_temp.check((select right_count = 1 and wrong_count = 1 from public.zad_twin_verdict_counts where trait = 'staple'), 'right vs wrong');
-- مسح الحساب بيمسح السمات.
select pg_temp.check((select count(*) from pg_constraint where conrelid = 'public.zad_household_twin'::regclass
  and contype = 'f' and confrelid = 'auth.users'::regclass and confdeltype = 'c') = 1, 'cascades with the account');
\echo household_twin_test: all checks passed

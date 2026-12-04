-- E33-1 (20261203050000 + 20261203090000): zad_household_twin. بعد سلسلة household_privacy + المايجريشنين.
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
select pg_temp.check(pg_temp.verdict((select id from ids where key = 'لبن'), 'right', 'v3') ->> 'reason' = 'twin_marked_wrong', 'muted: clear it first');
select pg_temp.check(pg_temp.verdict((select id from ids where key = 'سكر'), 'maybe', 'v4') ->> 'reason' = 'bad_verdict', 'verdict values');
select pg_temp.check(pg_temp.verdict(null, 'wrong', 'v5') ->> 'reason' = 'twin_not_found', 'no row');
-- المكتومة معروضة بتاريخ رجوعها، وتكرار «غلط» مابيطوّلش ولا بيتعد مرتين.
select pg_temp.check((select count(*) = 1 and bool_and(m.item = 'لبن'
    and m.muted_until = (t.user_override ->> 'at')::timestamptz + interval '30 days' and m.muted_until > now() + interval '29 days')
  from public.zad_my_muted_staples m join public.zad_household_twin t using (id)), 'muted for 30 days');
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'لبن'), 'wrong', 'v2b') ->> 'ok')::boolean, 'wrong again');
-- التراجع: بترجع فوراً، ومابتتعدش.
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'لبن'), 'clear', 'c1') ->> 'ok')::boolean, 'undo');
select pg_temp.check(exists (select 1 from public.zad_my_staples where item = 'لبن' and verdict is null), 'back at once');
select pg_temp.check((select count(*) from public.zad_my_muted_staples) = 0, 'not muted any more');
select pg_temp.check((select wrong_times = 0 and user_override is null from public.zad_household_twin
  where key = 'لبن' and user_id = auth.uid()), 'an undone tap is not counted');
-- «تراجع» على «صح» مابيشيلهاش.
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'رز'), 'clear', 'c2') ->> 'ok')::boolean, 'clear on right');
select pg_temp.check((select verdict from public.zad_my_staples where item = 'رز') = 'right', 'right stays');
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'لبن'), 'wrong', 'v2c') ->> 'ok')::boolean, 'wrong after undo');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((select count(*) from public.zad_my_staples) = 1, 'another account sees only its own');
select pg_temp.check((select count(*) from public.zad_my_muted_staples) = 0, 'nor another account''s muted');
select pg_temp.check(pg_temp.verdict((select id from ids where key = 'لبن'), 'clear', 'c3') ->> 'reason' = 'twin_not_found', 'nor clear it');
select pg_temp.check(pg_temp.verdict((select id from ids where key = 'سكر'), 'wrong', 'v6') ->> 'reason' = 'twin_not_found', 'not another account''s');
reset role;
select set_config('request.jwt.claims', '', false);

-- العامل تاني: المكتومة أرقامها بتتحدّث ورأي العميل زي ما هو وتفضل متستخبية، و«صح» تفضل «صح»، واللي دليله راح ومالوش رأي بيتمسح.
create temp table before_wrong as select * from public.zad_household_twin where key = 'لبن' and user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', jsonb_build_array(
  pg_temp.row_of('لبن', 3, current_date, 0.9), pg_temp.row_of('رز', 20, current_date, 0.75)));
select pg_temp.check((select t.user_override = b.user_override and t.wrong_times = 1 and t.value ->> 'cycle_days' = '3'
  from public.zad_household_twin t join before_wrong b using (id)), 'a muted trait is refreshed, the verdict kept');
select pg_temp.check(not exists (select 1 from public.zad_my_staples where key = 'لبن' and user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 'still hidden');
select pg_temp.check((select value ->> 'cycle_days' = '20' and user_override ->> 'verdict' = 'right'
  from public.zad_household_twin where key = 'رز'), 'right survives a refresh');
select pg_temp.check((select string_agg(key, ',' order by key) from public.zad_household_twin
  where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a') = 'رز,لبن', 'no evidence, no trait');
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', '[]'::jsonb);
select pg_temp.check((select count(*) from public.zad_household_twin where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a') = 2, 'verdicts are kept');
select pg_temp.check(pg_temp.fails($q$select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', null)$q$), 'null is not empty');

-- المدة خلصت (٣١ يوم): من غير استنتاج جديد بعدها مابترجعش، ومعاه بترجع من غير رأي.
update public.zad_household_twin
   set user_override = user_override || jsonb_build_object('at', now() - interval '31 days'),
       computed_at = now() - interval '2 days'
 where key = 'لبن' and user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
set role authenticated;
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((select count(*) from public.zad_my_muted_staples) = 0, 'the mute is over');
select pg_temp.check(not exists (select 1 from public.zad_my_staples where item = 'لبن'), 'old inference does not come back');
reset role;
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', jsonb_build_array(pg_temp.row_of('لبن', 7, current_date, 0.9)));
set role authenticated;
select pg_temp.check(exists (select 1 from public.zad_my_staples where item = 'لبن' and verdict is null), 'fresh inference shows it again');
reset role;
select pg_temp.check((select wrong_count = 1 from public.zad_twin_verdict_counts where trait = 'staple'), 'an expired wrong still counts');
-- «غلط» تانية بعد المدة = كتم جديد ومرة تانية في القياس. وتراجعها بيشيلها هي بس.
set role authenticated;
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'لبن'), 'wrong', 'w2') ->> 'ok')::boolean, 'wrong a second time');
select pg_temp.check((select count(*) from public.zad_my_muted_staples) = 1, 'muted again');
reset role;
select pg_temp.check((select wrong_count = 2 from public.zad_twin_verdict_counts where trait = 'staple'), 'two wrongs');
set role authenticated;
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'لبن'), 'clear', 'c4') ->> 'ok')::boolean, 'undo the second');
reset role;
select set_config('request.jwt.claims', '', false);
-- اللي اتقال عليه «غلط» قبل كده مابيتمسحش من العامل.
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', '[]'::jsonb);
select pg_temp.check((select count(*) from public.zad_household_twin where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a') = 2, 'the history is kept');

-- القياس.
select pg_temp.check((select right_count = 1 and wrong_count = 1 from public.zad_twin_verdict_counts where trait = 'staple'), 'right vs wrong');
-- مسح الحساب بيمسح السمات.
select pg_temp.check((select count(*) from pg_constraint where conrelid = 'public.zad_household_twin'::regclass
  and contype = 'f' and confrelid = 'auth.users'::regclass and confdeltype = 'c') = 1, 'cascades with the account');
\echo household_twin_test: all checks passed

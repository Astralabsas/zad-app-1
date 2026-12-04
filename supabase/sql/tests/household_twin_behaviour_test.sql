-- E33-2 (20261203130000): سمات السلوك في zad_household_twin. بعد سلسلة household_twin + المايجريشن.
-- أ = صاحب البيت، ب = حساب تاني، ج = قاصر.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.fails(q text) returns boolean language plpgsql as $$
begin execute q; return false; exception when others then return true; end $$;
create function pg_temp.as_user(p text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false) $$;
create function pg_temp.row_of(p_trait text, p_key text, p_cycle int, p_last date, p_conf numeric) returns jsonb language sql as $$
  select jsonb_build_object('trait', p_trait, 'key', p_key, 'evidence_count', 5, 'window_days', 90, 'confidence', p_conf,
    'value', jsonb_build_object('mode', p_key, 'cycle_days', p_cycle, 'last_seen', p_last)) $$;
create function pg_temp.write(p_user text, p_traits text[], p_rows jsonb) returns void language sql as $$
  select public.zad_twin_write_traits(('aaaaaaaa-0000-0000-0000-00000000000' || p_user)::uuid, p_traits, p_rows) $$;
create function pg_temp.verdict(p_id uuid, p_verdict text, p_cid text) returns jsonb language sql as $$
  select public.zad_commit_my_intent('trait.verdict', p_cid, jsonb_build_object('twin_id', p_id, 'verdict', p_verdict)) $$;
create function pg_temp.keys() returns text language sql as $$
  select coalesce(string_agg(trait || ':' || key, ',' order by trait, key), '') from public.zad_household_twin
   where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000b'),
  ('aaaaaaaa-0000-0000-0000-00000000000c');
insert into public.zad_users (id, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'أ'),
  ('aaaaaaaa-0000-0000-0000-00000000000b', 'ب'), ('aaaaaaaa-0000-0000-0000-00000000000c', 'ج');
insert into public.family_groups (id) values ('bbbbbbbb-0000-0000-0000-000000000001');
insert into public.family_members (family_id, user_id, role) values
  ('bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000c', 'child');

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_twin_write_traits(uuid, text[], jsonb)', 'execute'), 'writer is server only');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_twin_write_traits(uuid, text[], jsonb)', 'execute'), 'nor anon');
select pg_temp.check(not has_table_privilege('anon', 'public.zad_my_traits', 'select'), 'anon reads nothing');

-- صفوف غلط مابتتكتبش: نوع برّه القايمة، أو صف نوعه مش من اللي اتبعتوا، أو من غير تاريخ، أو staple.
select pg_temp.check(pg_temp.fails($q$select pg_temp.write('a', array['staple'], '[]')$q$), 'staples have their own writer');
select pg_temp.check(pg_temp.fails($q$select pg_temp.write('a', array['transport'],
  jsonb_build_array(pg_temp.row_of('commitment', 'x', 35, current_date, 1)))$q$), 'row outside the named kinds');
select pg_temp.check(pg_temp.fails($q$select pg_temp.write('a', array['transport'],
  jsonb_build_array(pg_temp.row_of('transport', 'x', 35, null, 1)))$q$), 'no last_seen');
select pg_temp.check(pg_temp.fails($q$select pg_temp.write('a', array['transport'], null)$q$), 'null is not empty');

-- staple موجودة من كاتبها: كاتب السلوك مايلمسهاش.
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', jsonb_build_array(jsonb_build_object(
  'key', 'لبن', 'evidence_count', 5, 'window_days', 240, 'confidence', 1,
  'value', jsonb_build_object('item', 'لبن', 'cycle_days', 7, 'last_bought', current_date))));
select pg_temp.write('a', array['transport', 'commitment', 'weekly_rhythm'], jsonb_build_array(
  pg_temp.row_of('transport', 'fuel', 14, current_date - 14, 0.8),
  pg_temp.row_of('transport', 'ride', 14, current_date - 60, 1),
  pg_temp.row_of('commitment', 'نت', 35, current_date, 1),
  pg_temp.row_of('weekly_rhythm', 'd5', 14, current_date, 0.8)));
select pg_temp.write('b', array['transport'], jsonb_build_array(pg_temp.row_of('transport', 'transit', 14, current_date, 1)));
select pg_temp.write('c', array['transport'], jsonb_build_array(pg_temp.row_of('transport', 'fuel', 14, current_date, 1)));
select pg_temp.check((select count(*) from public.zad_household_twin where user_id = 'aaaaaaaa-0000-0000-0000-00000000000c') = 0, 'a minor gets no traits');

create temp table ids as select key, id from public.zad_household_twin where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
grant select on ids to authenticated;

set role authenticated;
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
-- سماته بس، والباهتة (ride) متستخبية، والأساسيات ليها الـview بتاعها.
select pg_temp.check((select string_agg(key, ',' order by key) from public.zad_my_traits) = 'd5,fuel,نت', 'own, not faded, no staples');
select pg_temp.check((select confidence_pct = 80 and evidence_count = 5 and window_days = 90 and last_seen = current_date - 14
  and verdict is null from public.zad_my_traits where key = 'fuel'), 'why');
select pg_temp.check((select count(*) from public.zad_my_staples) = 1, 'staples untouched');
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'نت'), 'right', 'b1') ->> 'ok')::boolean, 'right');
select pg_temp.check((pg_temp.verdict((select id from ids where key = 'fuel'), 'wrong', 'b2') ->> 'ok')::boolean, 'wrong');
select pg_temp.check((select string_agg(key, ',' order by key) from public.zad_my_traits) = 'd5,نت', 'wrong is gone');
select pg_temp.check((select count(*) = 1 and bool_and(trait = 'transport' and key = 'fuel' and muted_until > now() + interval '29 days')
  from public.zad_my_muted_traits), 'muted for 30 days');
select pg_temp.check((select count(*) from public.zad_my_muted_staples) = 0, 'not among the muted staples');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((select string_agg(key, ',') from public.zad_my_traits) = 'transit', 'another account sees only its own');
select pg_temp.check((select count(*) from public.zad_my_muted_traits) = 0, 'nor another account''s muted');
select pg_temp.check(pg_temp.verdict((select id from ids where key = 'd5'), 'wrong', 'b3') ->> 'reason' = 'twin_not_found', 'not another account''s');
reset role;
select set_config('request.jwt.claims', '', false);

-- العامل تاني: الأنواع المذكورة بس. اللي مصدره ماتقراش (weekly_rhythm) مايتلمسش، و«غلط» و«صح» يفضلوا.
create temp table before_wrong as select * from public.zad_household_twin where key = 'fuel' and user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
select pg_temp.write('a', array['transport', 'commitment'], jsonb_build_array(pg_temp.row_of('transport', 'fuel', 21, current_date, 0.9)));
select pg_temp.check(pg_temp.keys() = 'commitment:نت,staple:لبن,transport:fuel,weekly_rhythm:d5', 'no evidence, no trait; unread kinds kept');
select pg_temp.check((select t.user_override = b.user_override and t.wrong_times = 1 and t.value ->> 'cycle_days' = '21'
  from public.zad_household_twin t join before_wrong b using (id)), 'numbers refreshed, the verdict kept');
select pg_temp.check((select user_override ->> 'verdict' = 'right' from public.zad_household_twin where key = 'نت'), 'right is kept');
select public.zad_twin_write_staples('aaaaaaaa-0000-0000-0000-00000000000a', '[]'::jsonb);
select pg_temp.check(pg_temp.keys() = 'commitment:نت,transport:fuel,weekly_rhythm:d5', 'the staple writer leaves these alone');

-- «صح» مابتمنعش الذبول: السلوك وقف.
update public.zad_household_twin set value = value || jsonb_build_object('last_seen', current_date - 200) where key = 'نت';
set role authenticated;
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(not exists (select 1 from public.zad_my_traits where key = 'نت'), 'a stopped habit fades');
reset role;
select set_config('request.jwt.claims', '', false);

select pg_temp.check((select right_count = 0 and wrong_count = 1 from public.zad_twin_verdict_counts where trait = 'transport'), 'measured per kind');
\echo household_twin_behaviour_test: all checks passed

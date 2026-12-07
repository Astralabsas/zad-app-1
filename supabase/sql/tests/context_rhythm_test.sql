-- E33 7.8 (20261231200000): the context_rhythm twin kind. After the household_twin chain,
-- context_rhythm_scaffold.sql, 20261205200000 and the migration. A = the owner, B = another account, C = a minor.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.fails(q text) returns boolean language plpgsql as $$
begin execute q; return false; exception when others then return true; end $$;
create function pg_temp.as_user(p text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false) $$;
create function pg_temp.row_of(p_key text, p_gap int, p_last date, p_conf numeric) returns jsonb language sql as $$
  select jsonb_build_object('trait', 'context_rhythm', 'key', p_key, 'evidence_count', 40, 'window_days', 90,
    'confidence', p_conf, 'value', jsonb_build_object('pair', p_key, 'higher', case p_key when 'rain' then 'rainy' else 'weekend' end,
      'gap_pct', p_gap, 'cycle_days', 30, 'last_seen', p_last)) $$;
create function pg_temp.write(p_user text, p_rows jsonb) returns void language sql as $$
  select public.zad_twin_write_traits(('aaaaaaaa-0000-0000-0000-00000000000' || p_user)::uuid, array['context_rhythm'], p_rows) $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000b'),
  ('aaaaaaaa-0000-0000-0000-00000000000c');
insert into public.zad_users (id, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'أ'),
  ('aaaaaaaa-0000-0000-0000-00000000000b', 'ب'), ('aaaaaaaa-0000-0000-0000-00000000000c', 'ج');
insert into public.family_groups (id) values ('bbbbbbbb-0000-0000-0000-000000000001');
insert into public.family_members (family_id, user_id, role) values
  ('bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000c', 'child');

-- The kind is allowed; a made-up one is not.
select pg_temp.write('a', jsonb_build_array(pg_temp.row_of('weekend', 45, current_date - 2, 0.8), pg_temp.row_of('rain', 60, current_date - 100, 1)));
select pg_temp.check((select count(*) from public.zad_household_twin where trait = 'context_rhythm') = 2, 'both written');
select pg_temp.check(pg_temp.fails($q$select public.zad_twin_write_traits('aaaaaaaa-0000-0000-0000-00000000000a', array['context_mood'], '[]')$q$), 'unknown kind refused');
select pg_temp.check(pg_temp.fails($q$select pg_temp.write('a', jsonb_build_array(jsonb_build_object('trait', 'context_rhythm', 'key', 'x',
  'evidence_count', 1, 'window_days', 90, 'confidence', 1, 'value', jsonb_build_object('pair', 'x'))))$q$), 'no last_seen, no row');
-- A minor gets nothing.
select pg_temp.write('c', jsonb_build_array(pg_temp.row_of('weekend', 45, current_date, 1)));
select pg_temp.check((select count(*) from public.zad_household_twin where user_id = 'aaaaaaaa-0000-0000-0000-00000000000c') = 0, 'a minor gets no trait');

create temp table ids as select key, id from public.zad_household_twin where trait = 'context_rhythm';
grant select on ids to authenticated;

set role authenticated;
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
-- The memory screen's view: the weekend one, with its evidence; the rain one has faded (100 days old, 30-day cycle).
select pg_temp.check((select string_agg(key, ',') from public.zad_my_all_traits where trait = 'context_rhythm') = 'weekend', 'faded one hidden');
select pg_temp.check((select evidence_count = 40 and window_days = 90 and last_seen = current_date - 2 and confidence_pct = 80
  from public.zad_my_all_traits where key = 'weekend'), 'why');
-- Older app versions never see the new kind.
select pg_temp.check((select count(*) from public.zad_my_traits where trait = 'context_rhythm') = 0, 'old views leave it out');
-- It reaches the brain's per-member read, for its owner.
select pg_temp.check((select count(*) from jsonb_array_elements(public.zad_member_traits(null) -> 'traits') x
  where x ->> 'kind' = 'context_rhythm' and (x -> 'data' ->> 'gap_pct')::int = 45) = 1, 'in the owner''s member traits');
-- «غلط» mutes it for 30 days, through the door; undo (clear) brings it back.
select pg_temp.check((public.zad_commit_my_intent('trait.verdict', 'v1', jsonb_build_object('twin_id',
  (select id from ids where key = 'weekend'), 'verdict', 'wrong')) ->> 'ok')::boolean, 'wrong');
select pg_temp.check(not exists (select 1 from public.zad_my_all_traits where trait = 'context_rhythm'), 'muted: gone');
select pg_temp.check((select count(*) = 1 and bool_and(muted_until > now() + interval '29 days')
  from public.zad_my_all_muted_traits where trait = 'context_rhythm'), 'muted for 30 days');
select pg_temp.check((select count(*) from jsonb_array_elements(public.zad_member_traits(null) -> 'traits') x
  where x ->> 'kind' = 'context_rhythm') = 0, 'muted: not in the brain either');
select pg_temp.check((public.zad_commit_my_intent('trait.verdict', 'v2', jsonb_build_object('twin_id',
  (select id from ids where key = 'weekend'), 'verdict', 'clear')) ->> 'ok')::boolean, 'undo');
select pg_temp.check(exists (select 1 from public.zad_my_all_traits where key = 'weekend'), 'undo brings it back');

-- Another account sees nothing of A's, neither in the screen nor in the brain's read.
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((select count(*) from public.zad_my_all_traits) = 0, 'B sees none');
select pg_temp.check(pg_temp.fails($q$select public.zad_twin_write_traits('aaaaaaaa-0000-0000-0000-00000000000b',
  array['context_rhythm'], '[]')$q$), 'the writer is server only');
reset role;
-- The internal reader, with B asking about A's data (the function itself is not reachable by clients).
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((select count(*) from public.zad_member_trait_inferred('aaaaaaaa-0000-0000-0000-00000000000a', null)
  where kind = 'context_rhythm') = 0, 'A''s trait is never inferred for B');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((select count(*) from public.zad_member_trait_inferred('aaaaaaaa-0000-0000-0000-00000000000a', null)
  where kind = 'context_rhythm') = 1, 'and for A it is');
select set_config('request.jwt.claims', '', false);
-- Owner rule 7.8: fewer than 3 observations is refused by the writer; exactly 3 passes.
select pg_temp.check(pg_temp.fails($q$select pg_temp.write('a', jsonb_build_array(jsonb_set(pg_temp.row_of('weekend', 45, current_date - 2, 0.8), '{evidence_count}', '2')))$q$), 'evidence 2 refused');
select pg_temp.check(pg_temp.fails($q$select pg_temp.write('a', jsonb_build_array(pg_temp.row_of('weekend', 45, current_date - 2, 0.8) - 'evidence_count'))$q$), 'missing evidence refused');
select pg_temp.write('a', jsonb_build_array(jsonb_set(pg_temp.row_of('weekend', 45, current_date - 2, 0.8), '{evidence_count}', '3')));
\echo context_rhythm_test: all checks passed

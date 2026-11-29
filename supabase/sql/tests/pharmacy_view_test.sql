-- zad_view_pharmacy (20261129120000), on a scratch database: same chain as pantry_view_test.sql, then this file.
-- Raises on the first failed check; each passing one prints "ok:".
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); set role authenticated; end $$;
grant execute on function pg_temp.who(uuid) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
create or replace function pg_temp.item(p_name text) returns jsonb language sql as $$
  select e from jsonb_array_elements(public.zad_view_pharmacy() -> 'items') e where e ->> 'name' = p_name $$;
grant execute on function pg_temp.item(text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set o '''00000000-0000-0000-0000-0000000000e1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set fam2 '''00000000-0000-0000-0000-0000000000f2'''

insert into auth.users values (:a), (:b), (:k), (:o);
insert into public.family_groups (id) values (:fam), (:fam2);
insert into public.family_members (family_id, user_id, role) values (:fam, :a, 'admin'), (:fam, :b, 'member'), (:fam, :k, 'child'), (:fam2, :o, 'admin');
-- بنادول: ١٠ أيام. ضغط: ٣ أيام + مواعيد. سكر: ٦ أيام. خلصان: صفر ومتكرر. سري: خاص.
insert into public.zad_pharmacy_items (id, user_id, name, remaining_quantity, daily_dose_count, units_per_dose, dose_times, is_recurring, is_private) values
  ('00000000-0000-0000-0000-00000000a001', :a, 'بنادول', 20, 2, 1, null, false, false),
  ('00000000-0000-0000-0000-00000000a002', :a, 'ضغط', 6, 2, 1, '08:00,20:00', true, false),
  ('00000000-0000-0000-0000-00000000a003', :a, 'سكر دوا', 12, 2, 1, null, true, false),
  ('00000000-0000-0000-0000-00000000a004', :a, 'خلصان', 0, 1, 1, null, true, false),
  ('00000000-0000-0000-0000-00000000a005', :a, 'سري', 9, 1, 1, null, false, true),
  ('00000000-0000-0000-0000-00000000b001', :b, 'دوا ب', 5, 1, 1, null, false, false),
  ('00000000-0000-0000-0000-00000000b002', :b, 'خاص ب', 5, 1, 1, null, false, true),
  ('00000000-0000-0000-0000-00000000c001', :k, 'فيتامين', 4, 1, 1, null, false, false),
  ('00000000-0000-0000-0000-00000000e001', :o, 'غريب', 3, 1, 1, null, false, false);
insert into public.zad_pharmacy_doses (user_id, item_id, status, scheduled_at) values
  (:a, '00000000-0000-0000-0000-00000000a002', 'missed', now() - interval '1 day'),
  (:a, '00000000-0000-0000-0000-00000000a002', 'missed', now() - interval '3 days'),
  (:a, '00000000-0000-0000-0000-00000000a002', 'missed', now() - interval '20 days'),
  (:a, '00000000-0000-0000-0000-00000000a002', 'taken', now() - interval '2 days');
\set QUIET 0

select pg_temp.who(:a);
select pg_temp.check((public.zad_view_pharmacy() ->> 'ok')::boolean and public.zad_view_pharmacy() ->> 'view' = 'pharmacy', 'envelope: ok + view');
select pg_temp.check((public.zad_view_pharmacy() -> 'numbers' -> 'medicines_active' ->> 'value')::int = 4, 'numbers: 4 active (the empty one is not active)');
select pg_temp.check((public.zad_view_pharmacy() -> 'numbers' -> 'missed_doses_7d' ->> 'value')::int = 2, 'numbers: missed doses = last 7 days only');
select pg_temp.check((public.zad_view_pharmacy() -> 'numbers' -> 'low_supply' ->> 'value')::int = 1, 'numbers: one low (<= 3 days)');
select pg_temp.check((public.zad_view_pharmacy() -> 'numbers' -> 'out_of_supply' ->> 'value')::int = 1, 'numbers: one out (recurring, zero left)');
select pg_temp.check((public.zad_view_pharmacy() -> 'numbers' -> 'reorder_soon' ->> 'value')::int = 1, 'numbers: one reorder-soon (3..7 days)');
select pg_temp.check(public.zad_view_pharmacy() -> 'numbers' -> 'missed_doses_7d' ->> 'source' is not null, 'numbers carry a source');
select pg_temp.check(pg_temp.item('ضغط') ->> 'level' = 'low' and (pg_temp.item('ضغط') ->> 'days_left')::numeric = 3.0, 'item: days_left and level');
select pg_temp.check(pg_temp.item('بنادول') ->> 'level' = 'ok' and pg_temp.item('خلصان') ->> 'level' = 'out' and pg_temp.item('سكر دوا') ->> 'level' = 'reorder_soon', 'item: levels');
select pg_temp.check(public.zad_view_pharmacy() -> 'items' -> 0 ->> 'name' = 'خلصان', 'items: out first');
select pg_temp.check((pg_temp.item('سري') ->> 'is_private')::boolean, 'own private medicine is listed to its owner, flagged');
select pg_temp.check(public.zad_view_pharmacy() -> 'next_dose' ->> 'name' = 'ضغط' and (public.zad_view_pharmacy() -> 'next_dose' ->> 'at')::timestamptz > now()
                     and (public.zad_view_pharmacy() -> 'next_dose' ->> 'at')::timestamptz <= now() + interval '24 hours 1 minute', 'next dose: the nearest future dose_times slot');
-- العيلة: دوا ب المفتوح بس. سري ب مستبعد. الطفل والغريب مش ظاهرين.
select pg_temp.check((select array_agg(e ->> 'name' order by e ->> 'name') from jsonb_array_elements(public.zad_view_pharmacy() -> 'family_items') e) = array['دوا ب'],
  'family: adult sees the other adult''s open medicine only (private, child and outsider excluded)');
select pg_temp.check((public.zad_view_pharmacy() -> 'numbers' -> 'family_medicines_visible' ->> 'value')::int = 1, 'family number matches');

-- موافقة صريحة على medicines بتكشف الخاص
reset role;
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status, decided_at) values (:fam, :b, :a, 'medicines', 'granted', now());
select pg_temp.who(:a);
select pg_temp.check((public.zad_view_pharmacy() -> 'numbers' -> 'family_medicines_visible' ->> 'value')::int = 2, 'consent: explicit medicines share shows the private one too');

-- القاصر: مرفوض
select pg_temp.who(:k);
select pg_temp.check(public.zad_view_pharmacy() ->> 'reason' = 'minor_no_pharmacy' and not (public.zad_view_pharmacy() ->> 'ok')::boolean, 'minor: refused, nothing leaks');

-- الغريب: دواه بس
select pg_temp.who(:o);
select pg_temp.check((public.zad_view_pharmacy() -> 'numbers' -> 'medicines_active' ->> 'value')::int = 1 and (public.zad_view_pharmacy() -> 'numbers' -> 'family_medicines_visible' ->> 'value')::int = 0,
  'outsider: own medicine only, nothing from another family');
reset role;
do $$ begin
  set role anon;
  begin perform public.zad_view_pharmacy(); raise exception 'FAIL: anon called zad_view_pharmacy';
  exception when insufficient_privilege then null; end;
  reset role;
  raise notice 'ok: anon cannot call zad_view_pharmacy';
end $$;
\echo pharmacy_view: all checks passed

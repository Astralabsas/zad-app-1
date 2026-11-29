-- zad_view_pantry (20261129120000), on a scratch database:
--   scratch_scaffold, view_rpcs_scaffold, visibility_matrix_scaffold, pantry_view_scaffold,
--   20261001130000, 20261127140000, 20261127150000, 20261128190000, 20261129120000, then this file.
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
  select e from jsonb_array_elements(public.zad_view_pantry() -> 'items') e where e ->> 'name' = p_name $$;
grant execute on function pg_temp.item(text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set o '''00000000-0000-0000-0000-0000000000e1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set fam2 '''00000000-0000-0000-0000-0000000000f2'''

insert into auth.users values (:a), (:k), (:o);
insert into public.family_groups (id) values (:fam), (:fam2);
insert into public.family_members (family_id, user_id, role) values (:fam, :a, 'admin'), (:fam, :k, 'child'), (:fam2, :o, 'admin');
-- رز وسكر: كمية ١ ومعدل ٠٫٨/يوم = ١٫٣ يوم. الرز معدله معروف، السكر تقدير. زيت ١٠ أيام. لبن خلصان. شاي تحت حد القلة. جبنة بتنتهي بعد ٣ أيام. عيش تاريخه بايظ.
insert into public.zad_inventory (user_id, item_name, quantity, family_id, low_stock_threshold, expiry_date) values
  (:a, 'رز', 1, :fam, null, null), (:a, 'سكر', 1, :fam, null, null), (:a, 'زيت', 10, :fam, null, null), (:a, 'لبن', 0, :fam, null, null),
  (:a, 'شاي', 1, :fam, 2, null), (:a, 'جبنة', 5, :fam, null, to_char(current_date + 3, 'YYYY-MM-DD')), (:a, 'عيش', 5, :fam, null, '2026-13-45'),
  (:o, 'غريب', 1, :fam2, null, null);
insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values
  (:a, 'رز', 0.8, true), (:a, 'سكر', 0.8, false), (:a, 'زيت', 1, true), (:o, 'غريب', 1, true);
\set QUIET 0

select pg_temp.who(:a);
select pg_temp.check((public.zad_view_pantry() ->> 'ok')::boolean and public.zad_view_pantry() ->> 'view' = 'pantry', 'envelope: ok + view');
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'inventory_items' ->> 'value')::int = 7, 'numbers: only own family items (7), not the outsider''s');
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'out_of_stock' ->> 'value')::int = 1, 'numbers: one item out');
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'low_stock' ->> 'value')::int = 3, 'numbers: low = rice + sugar (<= 2 days) + tea (threshold)');
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'expiring_7d' ->> 'value')::int = 1, 'numbers: one expiring in 7 days, a bad date does not break the view');
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'at_risk_48h' ->> 'value')::int = 2, 'numbers: two at risk within 48h');
select pg_temp.check(public.zad_view_pantry() -> 'numbers' -> 'runs_out_48h' ->> 'source' is not null and public.zad_view_pantry() -> 'numbers' -> 'low_stock' ->> 'source' is not null, 'numbers carry a source');

-- من غير سجل حكم: مفيش وعد
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'runs_out_48h' ->> 'value')::int = 0 and public.zad_view_pantry() -> 'promise_48h' = '[]'::jsonb,
  'no ledger -> no 48h promise');
select pg_temp.check((pg_temp.item('رز') ->> 'promise_48h')::boolean = false and pg_temp.item('رز') ->> 'confidence' = 'known', 'no ledger -> rice listed without a promise');
select pg_temp.check(public.zad_view_pantry() -> 'numbers' -> 'forecast_error_days' -> 'value' = 'null'::jsonb, 'no ledger -> error is null, not zero');
select pg_temp.check(public.zad_view_pantry() -> 'items' -> 0 ->> 'name' = 'لبن' and public.zad_view_pantry() -> 'items' -> 0 ->> 'level' = 'out', 'items: out first');
select pg_temp.check(pg_temp.item('زيت') ->> 'level' = 'ok' and (pg_temp.item('زيت') ->> 'days_left')::numeric = 10.0 and pg_temp.item('جبنة') is null, 'items: a healthy item with a rate is listed as ok; one with no rate and no problem is not');
select pg_temp.check((pg_temp.item('رز') ->> 'days_left')::numeric = 1.3 and pg_temp.item('رز') ->> 'level' = 'low', 'items: days_left and level');

-- غلط مقاس صغير (٠٫٥ يوم على ٥ أحكام): الرز (معدل معروف، ≤ ٢ يوم) يتوعد، السكر (تقدير) لأ
reset role;
insert into public.zad_forecasts (user_id, kind, subject, predicted, actual, outcome)
  select :a::uuid, 'runs_out', 'رز', 3, 3.5, 'out' from generate_series(1, 5);
select pg_temp.who(:a);
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'forecast_error_days' ->> 'value')::numeric = 0.5
                     and (public.zad_view_pantry() -> 'numbers' -> 'forecast_judged' ->> 'value')::int = 5, 'accuracy: measured error 0.5 day over 5 judgements');
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'runs_out_48h' ->> 'value')::int = 1, 'promise: exactly one item promised');
select pg_temp.check((pg_temp.item('رز') ->> 'promise_48h')::boolean and (pg_temp.item('سكر') ->> 'promise_48h')::boolean = false, 'promise: known-rate rice yes, estimated sugar no');
select pg_temp.check(jsonb_array_length(public.zad_view_pantry() -> 'promise_48h') = 1 and public.zad_view_pantry() -> 'promise_48h' -> 0 ->> 'name' = 'رز', 'promise list = rice');
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'at_risk_48h' ->> 'value')::int = 2, 'at_risk keeps counting both');

-- غلط كبير (٣ أيام): الحد اتعدّى، مفيش وعد
reset role;
update public.zad_forecasts set actual = 6 where user_id = :a;
select pg_temp.who(:a);
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'runs_out_48h' ->> 'value')::int = 0 and public.zad_view_pantry() -> 'promise_48h' = '[]'::jsonb, 'error 3 days -> over the threshold, no promise');
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'forecast_error_days' ->> 'value')::numeric = 3.0, 'error is shown even when it blocks the promise');

-- أقل من ٥ أحكام = مفيش قياس = مفيش وعد
reset role;
delete from public.zad_forecasts where user_id = :a and ctid in (select ctid from public.zad_forecasts where user_id = :a limit 2);
update public.zad_forecasts set actual = 3.5 where user_id = :a;
select pg_temp.who(:a);
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'runs_out_48h' ->> 'value')::int = 0, 'fewer than 5 judgements -> no promise');

-- القاصر: أرقام العدّ بس
select pg_temp.who(:k);
select pg_temp.check((public.zad_view_pantry() ->> 'ok')::boolean and public.zad_view_pantry() -> 'items' = '[]'::jsonb and public.zad_view_pantry() -> 'promise_48h' = '[]'::jsonb, 'minor: no items, no promise');
select pg_temp.check(public.zad_view_pantry() -> 'numbers' -> 'runs_out_48h' -> 'value' = 'null'::jsonb and (public.zad_view_pantry() -> 'numbers' -> 'out_of_stock' ->> 'value')::int = 1, 'minor: counts only, promise number null');

-- الغريب: عيلته بس
select pg_temp.who(:o);
select pg_temp.check((public.zad_view_pantry() -> 'numbers' -> 'inventory_items' ->> 'value')::int = 1, 'outsider: own family only');
reset role;

-- anon مايناديش
do $$ begin
  set role anon;
  begin perform public.zad_view_pantry(); raise exception 'FAIL: anon called zad_view_pantry';
  exception when insufficient_privilege then null; end;
  reset role;
  raise notice 'ok: anon cannot call zad_view_pantry';
end $$;
\echo pantry_view: all checks passed

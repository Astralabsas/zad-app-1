-- After the pantry_runout chain and 20261233220000: the days since the last reading come off the estimate.
\set ON_ERROR_STOP on
\set me '''11111111-1111-1111-1111-111111111111'''
insert into auth.users values (:me);
insert into public.zad_users (id, country) values (:me, 'SA');
insert into public.zad_inventory (id, user_id, item_name, quantity, created_at) values
  ('00000000-0000-0000-0000-000000000001', :me, 'سكر', 6, now() - interval '30 days'),
  ('00000000-0000-0000-0000-000000000002', :me, 'رز', 6, now() - interval '30 days');
insert into public.zad_consumption values (:me, 'سكر', 0.5, 3, true, now()), (:me, 'رز', 0.5, 3, true, now());
-- سكر: آخر قراية من ١٠ أيام = ١٢ − ١٠. رز: آخر قراية من ٢٠ يوم = خلص على الحساب، مش سالب.
insert into public.zad_inventory_observations (user_id, item_name, qty, source, observed_at) values
  (:me, 'سكر', 6, 'manual', now() - interval '10 days 1 hour'), (:me, 'رز', 6, 'manual', now() - interval '20 days');

set role service_role;
do $$
declare r record;
begin
  select * into r from public.zad_pantry_runout_for('11111111-1111-1111-1111-111111111111') where item_name = 'سكر';
  if r.days_left is distinct from 2.0 then raise exception 'ten days gone: %', r.days_left; end if;
  select * into r from public.zad_pantry_runout_for('11111111-1111-1111-1111-111111111111') where item_name = 'رز';
  if r.days_left is distinct from 0.0 then raise exception 'never below zero: %', r.days_left; end if;
end $$;
reset role;

-- «لسه موجود» = قراية جديدة: العدّاد يبدأ من الأول.
insert into public.zad_inventory_observations (user_id, item_name, qty, source) values (:me, 'سكر', 6, 'question_answer');
set role service_role;
do $$ begin
  if (select days_left from public.zad_pantry_runout_for('11111111-1111-1111-1111-111111111111') where item_name = 'سكر') is distinct from 12.0 then
    raise exception 'a fresh reading restarts the count';
  end if;
end $$;
reset role;
\echo pantry_days_pass: all checks passed

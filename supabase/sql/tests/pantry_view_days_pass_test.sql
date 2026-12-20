-- After pantry_view_test.sql (its rows) and 20261233230000: oil had 10 days; read 9 days ago it has 1 left and is low.
\set ON_ERROR_STOP on
reset role;
insert into public.zad_inventory_observations (user_id, item_name, qty, observed_at)
  values ('00000000-0000-0000-0000-0000000000a1', 'زيت', 10, now() - interval '9 days 1 hour');
update public.zad_inventory set created_at = now() - interval '9 days' where item_name = 'زيت';
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000a1', 'role', 'authenticated')::text, false);
set role authenticated;
do $$
declare e jsonb;
begin
  select x into e from jsonb_array_elements(public.zad_view_pantry() -> 'items') x where x ->> 'name' = 'زيت';
  if (e ->> 'days_left')::numeric is distinct from 1.0 or e ->> 'level' <> 'low' then raise exception 'nine days gone: %', e; end if;
end $$;
reset role;
\echo pantry_view_days_pass: all checks passed

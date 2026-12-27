-- One shelf, one answer: milk (3 days of use, read 3 days ago) and salt (1 of a threshold of 2, no rate) are missing;
-- sugar is at the threshold shape of 6 but the customer said it lasts 14 days. Made-up user.
\set ON_ERROR_STOP on
reset role;
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000c7') on conflict do nothing;
insert into public.zad_users (id) values ('00000000-0000-0000-0000-0000000000c7') on conflict do nothing;
insert into public.zad_inventory (user_id, item_name, quantity, low_stock_threshold, rate_override_per_day, created_at) values
  ('00000000-0000-0000-0000-0000000000c7', 'سكر', 6, 7, 0.4286, now()),
  ('00000000-0000-0000-0000-0000000000c7', 'لبن', 6, null, null, now() - interval '3 days 1 hour'),
  ('00000000-0000-0000-0000-0000000000c7', 'ملح', 1, 2, null, now());
insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values
  ('00000000-0000-0000-0000-0000000000c7', 'سكر', 3, true),
  ('00000000-0000-0000-0000-0000000000c7', 'لبن', 2, true);
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000c7', 'role', 'authenticated')::text, false);
set role authenticated;
do $$
declare v jsonb := public.zad_view_pantry(); low text; sugar jsonb;
begin
  select string_agg(x ->> 'name', ',' order by x ->> 'name') into low from jsonb_array_elements(v -> 'items') x where x ->> 'level' <> 'ok';
  select x into sugar from jsonb_array_elements(v -> 'items') x where x ->> 'name' = 'سكر';
  if low is distinct from 'لبن,ملح' then raise exception 'missing: % in %', low, v -> 'items'; end if;
  if sugar ->> 'level' <> 'ok' or (sugar ->> 'days_left')::numeric <> 14 then raise exception 'sugar: %', sugar; end if;
  if (v #>> '{numbers,low_stock,value}')::int <> 2 then raise exception 'count: %', v #> '{numbers,low_stock}'; end if;
end $$;
reset role;
\echo one_missing_rule: all checks passed

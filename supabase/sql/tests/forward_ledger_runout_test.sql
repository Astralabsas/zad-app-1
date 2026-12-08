-- zad_forward_ledger's stockouts are the app's days (20261231920000); the money walk is unchanged.
\set ON_ERROR_STOP on
\set me '''11111111-1111-1111-1111-111111111111'''
\set other '''22222222-2222-2222-2222-222222222222'''

insert into auth.users values (:me), (:other);
insert into public.zad_users (id, country) values (:me, 'SA'), (:other, 'SA');
insert into public.zad_inventory (user_id, item_name, quantity, rate_override_per_day) values
  (:me, 'رز', 7, 2), (:me, 'سكر', 6, null), (:me, 'ملقاط', 1, null), (:me, 'فاضي', 0, 1), (:other, 'زيت', 1, 1);
insert into public.zad_consumption values (:me, 'رز', 1, 3, true, now()), (:me, 'سكر', 0.5, 1, false, now());

set role service_role;
do $$
declare l jsonb; got text;
begin
  l := public.zad_forward_ledger('11111111-1111-1111-1111-111111111111', 30, 'UTC');
  select string_agg((s->>'item_name') || ':' || (s->>'days_left') || ':' || (s->>'confidence'), ',') into got
    from jsonb_array_elements(l->'stockouts') s;
  if got is distinct from 'رز:3:known,سكر:12:approximate' then raise exception 'stockouts: %', got; end if;
  if l->'stock_unknown' <> '["ملقاط"]'::jsonb then raise exception 'unknown: %', l->'stock_unknown'; end if;
  if l->'first_negative' is null or (l->'lowest'->>'balance')::numeric <> 0 then raise exception 'money walk: %', l->'lowest'; end if;
end $$;
reset role;

set role authenticated;
do $$
begin
  perform public.zad_forward_ledger('11111111-1111-1111-1111-111111111111', 30, 'UTC');
  raise exception 'authenticated called the ledger';
exception when insufficient_privilege then null;
end $$;

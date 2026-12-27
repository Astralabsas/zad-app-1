-- 20261234120100 on the full replica: an unsaid dose size is unknown, and the door keeps the answer. Rolled back at the end.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values ('00000000-0000-0000-0000-00000000d051');
insert into public.zad_users (id, country) values ('00000000-0000-0000-0000-00000000d051', 'EG') on conflict do nothing;
do $$
declare u uuid := '00000000-0000-0000-0000-00000000d051'; r jsonb; v_id uuid; e jsonb; t text;
begin
  r := public.zad_intent_pharmacy(u, 'pharmacy.added', '{"name":"دوا الضغط","daily_dose_count":2,"remaining_quantity":4,"unit":"قرص","is_recurring":true}', now());
  if (r ->> 'ok')::boolean is not true then raise exception 'FAIL add: %', r; end if;
  v_id := (r ->> 'row_id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  select x into e from jsonb_array_elements(public.zad_view_pharmacy() -> 'items') x where (x ->> 'id')::uuid = v_id;
  if e ->> 'days_left' is not null or e ->> 'level' <> 'low' then raise exception 'FAIL: unknown size shows no days and is still low: %', e; end if;
  select x ->> 'text' into t from jsonb_array_elements(public.zad_domain_observations(u)) x where x ->> 'domain' = 'pharmacy';
  if t is null or t not like '%مش معروف%' then raise exception 'FAIL: the observation still comes, without days: %', t; end if;

  r := public.zad_intent_pharmacy(u, 'pharmacy.updated', jsonb_build_object('item_id', v_id, 'patch', '{"units_per_dose":0}'::jsonb), now());
  if r ->> 'reason' <> 'dose_units_invalid' then raise exception 'FAIL: zero is refused: %', r; end if;
  r := public.zad_intent_pharmacy(u, 'pharmacy.updated', jsonb_build_object('item_id', v_id, 'patch', '{"units_per_dose":2}'::jsonb), now());
  if (r ->> 'ok')::boolean is not true or r -> 'payload' -> 'before' -> 'units_per_dose' <> 'null'::jsonb then raise exception 'FAIL: the answer is kept: %', r; end if;
  select x into e from jsonb_array_elements(public.zad_view_pharmacy() -> 'items') x where (x ->> 'id')::uuid = v_id;
  if (e ->> 'days_left')::numeric <> 1.0 then raise exception 'FAIL: four tablets, two by two = one day: %', e; end if;
  r := public.zad_intent_pharmacy(u, 'pharmacy.updated', jsonb_build_object('item_id', v_id, 'patch', '{"remaining_quantity":60}'::jsonb), now());
  if (select units_per_dose from public.zad_pharmacy_items where id = v_id) <> 2 then raise exception 'FAIL: another edit leaves the size'; end if;
end $$;
rollback;
\echo dose_size: all checks passed

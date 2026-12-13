-- خطة ١.٩. بعد family_money_view_scaffold.sql و20261232000200_family_money_view.sql.
\set ON_ERROR_STOP on
do $$
declare
  dad uuid := gen_random_uuid(); mom uuid := gen_random_uuid(); sis uuid := gen_random_uuid();
  fam uuid := gen_random_uuid(); r jsonb;
begin
  insert into public.family_members (family_id, user_id, role, alias) values
    (fam, dad, 'admin', 'بابا'), (fam, mom, 'member', 'ماما'), (fam, sis, 'member', 'أخت');
  insert into public.zad_family_shares values (mom, dad, 'spending', 'granted'), (sis, dad, 'medicines', 'granted');
  insert into public.fake_budget values (dad, 'EGP', 5000, 1000, 500), (mom, 'EGP', 3000, 200, 300), (sis, 'EGP', 900, 0, 0);

  set local role authenticated;
  perform set_config('request.jwt.claims', json_build_object('sub', mom)::text, true);
  begin
    perform public.zad_family_money_view();
    raise exception 'non-admin must be refused';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims', json_build_object('sub', dad)::text, true);
  r := public.zad_family_money_view();
  assert jsonb_array_length(r -> 'members') = 2, 'self + sharing member only: ' || r::text;
  assert (r -> 'members' -> 0 ->> 'available')::numeric = 3500, 'reserved reduces available';
  assert (r -> 'members' -> 1 ->> 'reserved')::numeric = 300, 'reserved shown';
  assert (r -> 'totals' ->> 'available')::numeric = 6000 and (r -> 'totals' ->> 'reserved')::numeric = 800, 'totals';
  assert not (r ->> 'mixed_currency')::boolean, 'one currency';

  reset role;
  update public.fake_budget set currency = 'SAR' where user_id = mom;
  set local role authenticated;
  r := public.zad_family_money_view();
  assert r -> 'totals' = 'null'::jsonb and (r ->> 'mixed_currency')::boolean, 'mixed currency: totals null';
end $$;

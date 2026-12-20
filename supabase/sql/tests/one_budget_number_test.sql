-- After 20261231993000, 20261232000200 and 20261233210000.
\set ON_ERROR_STOP on
do $$
declare
  dad uuid := gen_random_uuid(); other uuid := gen_random_uuid(); r jsonb;
begin
  insert into public.zad_users (id, country) values (dad, 'SA'), (other, 'SA');
  insert into public.family_members (family_id, user_id, role) values (gen_random_uuid(), dad, 'admin');
  insert into public.fake_budget values (dad, 'EGP', 5000, 1000, 500);

  set local role authenticated;
  perform set_config('request.jwt.claims', json_build_object('sub', dad)::text, true);
  assert public.zad_account_timezone(dad) = 'Asia/Riyadh', 'a signed-in person reads their own zone';
  assert public.zad_account_timezone(other) = 'Africa/Cairo', 'a stranger''s zone stays hidden: the default answers';

  r := public.zad_family_money_view();
  assert (r -> 'totals' ->> 'available')::numeric = 2748, 'the family figure is zad_budget_state''s: ' || r::text;
end $$;

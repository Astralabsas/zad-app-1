-- P3.8: zad_pantry_purchase_signals — مرات الشرا (source='purchase' بس) والقايمة كإشارة، للـservice role بس.
\set ON_ERROR_STOP on
\set me    '''11111111-1111-1111-1111-111111111111'''
\set wife  '''22222222-2222-2222-2222-222222222222'''
\set other '''33333333-3333-3333-3333-333333333333'''

insert into auth.users values (:me), (:wife), (:other);
insert into public.zad_users (id, country) values (:me, 'EG'), (:wife, 'EG'), (:other, 'EG');
insert into public.family_groups (id) values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
insert into public.family_members (family_id, user_id) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', :me), ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', :wife);

insert into public.zad_inventory (id, user_id, family_id, item_name, quantity, unit, created_at) values
  ('00000000-0000-0000-0000-000000000001', :me, null, 'عيش', 10, 'رغيف', now()),
  ('00000000-0000-0000-0000-000000000002', :me, null, 'خيار', 2, 'قطعة', now()),
  ('00000000-0000-0000-0000-000000000003', :me, null, 'سكر', 0, 'قطعة', now());
insert into public.zad_inventory_observations (user_id, item_name, qty, observed_at, source) values
  (:me,    'عيش', 20, now() - interval '14 days', 'purchase'),
  (:wife,  'عيش', 20, now() - interval '7 days',  'purchase'),         -- الزوجة اشترت: شرا البيت
  (:me,    'عيش', 12, now() - interval '5 days',  'question_answer'),  -- قراية مش شرا
  (:me,    'عيش', 30, now() - interval '300 days', 'purchase'),        -- أقدم من ١٨٠ يوم
  (:other, 'عيش', 20, now() - interval '2 days',  'purchase');         -- بيت تاني
insert into public.zad_shopping_list (user_id, item_name, is_purchased) values
  (:wife, 'عيش', false),
  (:me,   'خيار', true),     -- اتشرى: مش إشارة
  (:other, 'سكر', false);

do $$
declare r record; n int;
begin
  select count(*) into n from public.zad_pantry_purchase_signals('11111111-1111-1111-1111-111111111111');
  if n <> 2 then raise exception 'bread and cucumber (sugar is empty): got %', n; end if;

  select * into r from public.zad_pantry_purchase_signals('11111111-1111-1111-1111-111111111111') where item_name = 'عيش';
  if jsonb_array_length(r.purchases) <> 2 then
    raise exception 'two home purchases in 180 days (not the reading, the old one, nor the other home): %', r.purchases;
  end if;
  if not r.on_list then raise exception 'bread is open on the wife list: %', row_to_json(r); end if;

  select * into r from public.zad_pantry_purchase_signals('11111111-1111-1111-1111-111111111111') where item_name = 'خيار';
  if r.purchases <> '[]'::jsonb or r.on_list then raise exception 'cucumber: no purchases, bought list line is no signal: %', row_to_json(r); end if;
end $$;

-- العميل نفسه مايقدرش يناديها: البيانات بتعدّي من العقل بس.
set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :me)::text, false);
do $$
begin
  perform public.zad_pantry_purchase_signals('33333333-3333-3333-3333-333333333333');
  raise exception 'authenticated must not execute zad_pantry_purchase_signals';
exception when insufficient_privilege then null;
end $$;
reset role;

select 'pantry_purchase_signals: all checks passed';

-- «خلص ولا لسه؟»: an open runs_out forecast whose day has come makes the card ask, even with days_left > 2.
\set ON_ERROR_STOP on
\set me '''11111111-1111-1111-1111-111111111111'''

insert into auth.users values (:me);
insert into public.zad_users (id, country) values (:me, 'SA');
insert into public.zad_inventory (id, user_id, item_name, quantity, created_at) values
  ('00000000-0000-0000-0000-000000000001', :me, 'رز', 5, now() - interval '9 days'),
  ('00000000-0000-0000-0000-000000000002', :me, 'سكر', 5, now() - interval '9 days'),
  ('00000000-0000-0000-0000-000000000003', :me, 'شاي', 5, now() - interval '9 days');
insert into public.zad_consumption values
  (:me, 'رز', 1, 3, true, now()), (:me, 'سكر', 1, 3, true, now()), (:me, 'شاي', 1, 3, true, now());
-- رز: its day passed. سكر: not yet. شاي: passed, but already read since.
insert into public.zad_forecasts (user_id, kind, subject, made_at, due_at, predicted) values
  (:me, 'runs_out', 'رز', now() - interval '6 days', now() + interval '2 days', 5),
  (:me, 'runs_out', 'سكر', now() - interval '1 day', now() + interval '7 days', 5),
  (:me, 'runs_out', 'شاي', now() - interval '6 days', now() + interval '2 days', 5);
insert into public.zad_inventory_observations (user_id, item_name, qty, observed_at, source) values
  (:me, 'شاي', 5, now() - interval '1 hour', 'question_answer');

set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :me)::text, false);

do $$
declare asked text;
begin
  select string_agg(item_name, ',' order by item_name) into asked from public.zad_pantry_learning() where ask;
  if asked is distinct from 'رز' then raise exception 'only the rice should be asked, got %', asked; end if;
  perform public.zad_pantry_bet_answer('00000000-0000-0000-0000-000000000001', 'still_have');
  select string_agg(item_name, ',') into asked from public.zad_pantry_learning() where ask;
  if asked is not null then raise exception 'answered, nothing left to ask, got %', asked; end if;
end $$;

-- Due, but no rate, no prior and not opened: it is asked without a bet, and the answer is still recorded.
reset role;
insert into public.zad_inventory (id, user_id, item_name, quantity, created_at) values
  ('00000000-0000-0000-0000-000000000004', :me, 'حاجة مش معروفة', 5, now() - interval '9 days');
insert into public.zad_forecasts (user_id, kind, subject, made_at, due_at, predicted) values
  (:me, 'runs_out', 'حاجة مش معروفة', now() - interval '6 days', now() + interval '2 days', 5);
set role authenticated;
do $$
declare r record;
begin
  select * into r from public.zad_pantry_learning() where item_id = '00000000-0000-0000-0000-000000000004';
  if r.ask is not true or r.confidence is not null then raise exception 'should be asked without a forecast: %', r; end if;
  if exists (select 1 from public.zad_pantry_bets where item_id = '00000000-0000-0000-0000-000000000004') then
    raise exception 'no forecast, no bet';
  end if;
  perform public.zad_pantry_bet_answer('00000000-0000-0000-0000-000000000004', 'finished');
  if not exists (select 1 from public.zad_pantry_bets
                  where item_id = '00000000-0000-0000-0000-000000000004' and confidence = 'unasked' and answer = 'finished') then
    raise exception 'the answer was lost';
  end if;
end $$;

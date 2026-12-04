insert into public.zad_users (id) values ('00000000-0000-0000-0000-0000000000a1') on conflict do nothing;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', false);
do $$
begin
  assert public.zad_set_alert_hold('04:45', '18:15', current_date + 6), 'window saved';
  assert (select alert_hold_to from public.zad_users) = time '18:15';
  assert not public.zad_set_alert_hold('00:00', '23:59', current_date), 'longer than a fast';
  assert not public.zad_set_alert_hold('04:45', '18:15', current_date + 30), 'too far ahead';
  assert public.zad_set_alert_hold(null, null, null), 'cleared';
  assert (select alert_hold_until from public.zad_users) is null;
  assert public.zad_hold_code('fasting') = 'fasting';
end $$;

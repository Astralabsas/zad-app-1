-- 4.2 slice A: zad_attention_take cap, critical bypass, local-day reset.
insert into public.zad_users (id, timezone) values
  ('00000000-0000-0000-0000-0000000000b1', null),
  ('00000000-0000-0000-0000-0000000000b2', 'Pacific/Kiritimati'),
  ('00000000-0000-0000-0000-0000000000b9', null);
do $$
declare u constant uuid := '00000000-0000-0000-0000-0000000000b1'; i int;
begin
  for i in 1..6 loop
    assert public.zad_attention_take(u, case when i % 2 = 0 then 'push' else 'telegram' end, false), 'under cap #' || i;
  end loop;
  assert not public.zad_attention_take(u, 'push', false), 'cap reached across channels';
  assert public.zad_attention_take(u, 'push', true), 'critical passes over the cap';
  assert (select count(*) from public.zad_attention_sends where user_id = u and critical) = 1, 'critical recorded';
  assert (select count(*) from public.zad_attention_sends where user_id = u) = 7, 'refused send not recorded';
  assert not public.zad_attention_take(null, 'push', false), 'null user refused';
  -- another user is unaffected
  assert public.zad_attention_take('00000000-0000-0000-0000-0000000000b9', 'push', false), 'other user';
  -- yesterday does not count (UTC user)
  update public.zad_attention_sends set sent_at = now() - interval '2 days' where user_id = u;
  assert public.zad_attention_take(u, 'push', false), 'new day resets';
end $$;
-- local day, not UTC day: rows sent just before this user's local midnight do not count today.
do $$
declare u constant uuid := '00000000-0000-0000-0000-0000000000b2'; i int;
  day_start timestamptz := date_trunc('day', now() at time zone 'Pacific/Kiritimati') at time zone 'Pacific/Kiritimati';
begin
  for i in 1..6 loop
    insert into public.zad_attention_sends (user_id, channel, sent_at) values (u, 'push', day_start - interval '1 minute');
  end loop;
  assert public.zad_attention_take(u, 'push', false), 'previous local day does not count';
  for i in 1..5 loop
    insert into public.zad_attention_sends (user_id, channel, sent_at) values (u, 'push', day_start + interval '1 second');
  end loop;
  assert not public.zad_attention_take(u, 'push', false), 'same local day capped';
end $$;

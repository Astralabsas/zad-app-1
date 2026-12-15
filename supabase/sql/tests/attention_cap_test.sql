-- 4.2 slice A: zad_attention_take cap, critical bypass, local-day reset.
insert into public.zad_users (id, timezone) values
  ('00000000-0000-0000-0000-0000000000b1', null),
  ('00000000-0000-0000-0000-0000000000b2', 'Pacific/Kiritimati'),
  ('00000000-0000-0000-0000-0000000000b9', null);
do $$
declare u constant uuid := '00000000-0000-0000-0000-0000000000b1'; i int;
begin
  for i in 1..6 loop
    assert public.zad_attention_take(u, case when i % 2 = 0 then 'push' else 'telegram' end, false, 'high'), 'under cap #' || i;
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
-- slice C: held items, reserve for 'high', digest claim.
insert into public.zad_users (id, timezone) values ('00000000-0000-0000-0000-0000000000c1', null), ('00000000-0000-0000-0000-0000000000c2', null);
do $$
declare u constant uuid := '00000000-0000-0000-0000-0000000000c1'; i int; n int;
begin
  for i in 1..4 loop assert public.zad_attention_take(u, 'push', false, 'low'), 'low under reserve #' || i; end loop;
  assert not public.zad_attention_take(u, 'push', false, 'normal'), 'normal cannot use the reserved 2';
  assert not public.zad_attention_take(u, 'push', false, 'low', 'عرض على الأرز', 'عروض'), 'low refused';
  assert not public.zad_attention_take(u, 'push', false, 'low', '  ', null), 'blank title not recorded';
  assert public.zad_attention_take(u, 'push', false, 'high'), 'high #5 uses reserve';
  assert public.zad_attention_take(u, 'push', false, 'high'), 'high #6 uses reserve';
  assert not public.zad_attention_take(u, 'push', false, 'high', 'قسط بكرة', null), 'high refused at 6';
  assert public.zad_attention_take(u, 'push', true), 'critical still passes';
  assert (select count(*) from public.zad_attention_sends where user_id = u and held) = 2, 'only titled refusals held';
  -- held rows do not count toward the cap: a new day-independent check via count of non-held
  assert (select count(*) from public.zad_attention_sends where user_id = u and not held and not critical) = 6, 'held rows outside the cap';
  select count(*) into n from public.zad_attention_digest_claim(u);
  assert n = 2, 'digest returns held items, got ' || n;
  select count(*) into n from public.zad_attention_digest_claim(u);
  assert n = 0, 'digest claimed once per day';
  -- nothing held -> no claim row, no items
  select count(*) into n from public.zad_attention_digest_claim('00000000-0000-0000-0000-0000000000c2');
  assert n = 0 and not exists (select 1 from public.zad_attention_digests where user_id = '00000000-0000-0000-0000-0000000000c2'), 'nothing held';
  -- retention: held rows older than 7 days are purged on claim
  insert into public.zad_attention_sends (user_id, channel, held, title, sent_at) values ('00000000-0000-0000-0000-0000000000c2', 'push', true, 'قديم', now() - interval '8 days');
  perform public.zad_attention_digest_claim('00000000-0000-0000-0000-0000000000c2');
  assert not exists (select 1 from public.zad_attention_sends where title = 'قديم'), 'old held purged';
end $$;

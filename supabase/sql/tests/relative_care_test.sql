-- A relative without the app: one accepted, adult, same-family responsible gets the reminder, every message is about
-- one person, and nobody else can be pointed at it.
\set ON_ERROR_STOP on

-- head 1, adult 2, child 3, stranger 4
insert into auth.users select ('00000000-0000-0000-0000-00000000000' || i)::uuid from generate_series(1, 4) i;
insert into public.zad_users select id, 'EG' from auth.users;
insert into public.family_members (family_id, user_id, role, alias) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000001', 'admin', 'بابا'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000002', 'member', 'منى'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000003', 'child', 'يوسف');

-- Two people, the same minute (now), plus the head's own medicine.
insert into public.zad_pharmacy_items (user_id, name, for_person, dose_times)
select '00000000-0000-0000-0000-000000000001', n, p, to_char((now() - interval '1 minute') at time zone 'UTC', 'HH24:MI')
  from (values ('دوا-أنا', null), ('دوا-مراتي', 'مراتي'), ('دوا-تيتا', 'تيتا')) v(n, p);

create or replace function pg_temp.as_user(p int) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000' || p, false) $$;

do $$
declare r jsonb; n int;
begin
  -- Only the head assigns; a child, the head himself or a stranger can't be the responsible.
  perform pg_temp.as_user(2);
  r := public.zad_relative_set_responsible('تيتا', '00000000-0000-0000-0000-000000000001');
  assert r ->> 'reason' = 'not_family_head', r::text;
  perform pg_temp.as_user(3);
  r := public.zad_relative_set_responsible('تيتا', '00000000-0000-0000-0000-000000000002');
  assert r ->> 'reason' = 'minor_no_access', r::text;
  assert public.zad_view_relatives() ->> 'reason' = 'minor_no_access';
  perform pg_temp.as_user(1);
  r := public.zad_relative_set_responsible('مراتي', '00000000-0000-0000-0000-000000000003');
  assert r ->> 'reason' = 'bad_responsible', r::text;
  r := public.zad_relative_set_responsible('مراتي', '00000000-0000-0000-0000-000000000004');
  assert r ->> 'reason' = 'bad_responsible', r::text;
  r := public.zad_relative_set_responsible('مراتي', '00000000-0000-0000-0000-000000000002');
  assert r ->> 'status' = 'pending', r::text;
  -- Pending changes nothing: the head still gets it.
  assert public.zad_dose_recipient('00000000-0000-0000-0000-000000000001', 'مراتي') = '00000000-0000-0000-0000-000000000001';
  perform pg_temp.as_user(4);
  r := public.zad_relative_respond('00000000-0000-0000-0000-000000000001', 'مراتي', true);
  assert r ->> 'reason' = 'not_found', r::text;
  perform pg_temp.as_user(2);
  assert jsonb_array_length(public.zad_view_relatives() -> 'requests') = 1;
  r := public.zad_relative_respond('00000000-0000-0000-0000-000000000001', 'مراتي', true);
  assert r ->> 'status' = 'accepted', r::text;
  assert public.zad_dose_recipient('00000000-0000-0000-0000-000000000001', ' مراتي ') = '00000000-0000-0000-0000-000000000002';

  perform public.zad_enqueue_missed_doses();
  -- One message per person, never mixed.
  select count(*) into n from public.zad_voice_moments where moment = 'dose_due';
  assert n = 3, 'expected 3 dose_due, got ' || n;
  assert (select facts ->> 'item_name' from public.zad_voice_moments
           where user_id = '00000000-0000-0000-0000-000000000002') = 'دوا-مراتي';
  assert (select facts ->> 'person' from public.zad_voice_moments
           where user_id = '00000000-0000-0000-0000-000000000002') = 'مراتي';
  assert (select facts ->> 'owner_id' from public.zad_voice_moments
           where user_id = '00000000-0000-0000-0000-000000000002') = '00000000-0000-0000-0000-000000000001';
  assert exists (select 1 from public.zad_voice_moments where user_id = '00000000-0000-0000-0000-000000000001'
                   and facts ->> 'person' = 'تيتا' and facts ->> 'item_name' = 'دوا-تيتا');
  assert exists (select 1 from public.zad_voice_moments where user_id = '00000000-0000-0000-0000-000000000001'
                   and not facts ? 'person' and facts ->> 'item_name' = 'دوا-أنا');
  perform public.zad_enqueue_missed_doses();
  assert (select count(*) from public.zad_voice_moments) = 3, 'a second run must not repeat';

  -- The follow-ups fan out to followers only for the account holder's own medicine.
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key) values
    ('00000000-0000-0000-0000-000000000001', 'dose_missed', '{"person":"تيتا"}', 'x1'),
    ('00000000-0000-0000-0000-000000000001', 'dose_missed', '{}', 'x2');
  assert (select count(*) from public.scratch_fanout) = 1;

  -- A private medicine never leaves its owner.
  delete from public.zad_voice_moments;
  update public.zad_pharmacy_items set is_private = true where for_person = 'مراتي';
  perform public.zad_enqueue_missed_doses();
  assert not exists (select 1 from public.zad_voice_moments where user_id = '00000000-0000-0000-0000-000000000002');

  -- Withdrawing, or leaving the family, sends it back to the head.
  perform pg_temp.as_user(2);
  perform public.zad_relative_respond('00000000-0000-0000-0000-000000000001', 'مراتي', false);
  assert public.zad_dose_recipient('00000000-0000-0000-0000-000000000001', 'مراتي') = '00000000-0000-0000-0000-000000000001';
  update public.zad_relative_care set status = 'accepted';
  delete from public.family_members where user_id = '00000000-0000-0000-0000-000000000002';
  assert public.zad_dose_recipient('00000000-0000-0000-0000-000000000001', 'مراتي') = '00000000-0000-0000-0000-000000000001';
end $$;

-- The app reads its own sides only and writes nothing directly.
do $$ begin
  assert has_table_privilege('authenticated', 'public.zad_relative_care', 'select');
  assert not has_table_privilege('authenticated', 'public.zad_relative_care', 'insert');
  assert not has_table_privilege('authenticated', 'public.zad_relative_care', 'update');
  assert not has_function_privilege('authenticated', 'public.zad_dose_recipient(uuid, text)', 'execute');
end $$;
\echo relative_care: all checks passed

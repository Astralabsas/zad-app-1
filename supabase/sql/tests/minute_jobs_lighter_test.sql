-- 20261234390000_minute_jobs_lighter: the appointment index exists and is partial; zad_active_user_ids keeps its result.
\set ON_ERROR_STOP on
do $$
begin
  -- (a) the partial index the three minute scans use
  assert (select count(*) from pg_indexes
           where schemaname = 'public' and tablename = 'zad_voice_moments' and indexname = 'zad_voice_moments_appt_soon_idx'
             and indexdef like '%WHERE (moment = ''appointment_soon''::text)%') = 1, 'partial appointment_soon index';

  -- (b) an account with a recent user chat turn is active; an account with no activity is not
  insert into zad_users (id, created_at) values
    ('00000000-0000-0000-0000-0000000000a1', now() - interval '10 days'),
    ('00000000-0000-0000-0000-0000000000a2', now() - interval '10 days');
  insert into zad_chat_turns (user_id, role, created_at) values
    ('00000000-0000-0000-0000-0000000000a1', 'user', now() - interval '1 day');
  assert exists (select 1 from public.zad_active_user_ids(7) a where a = '00000000-0000-0000-0000-0000000000a1'),
    'account with a recent chat turn is active';
  assert not exists (select 1 from public.zad_active_user_ids(7) a where a = '00000000-0000-0000-0000-0000000000a2'),
    'account with no activity is not returned';
  raise notice 'minute_jobs_lighter_test: 3 checks passed';
end $$;

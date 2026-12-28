-- Background work goes only to accounts somebody uses (20261234182000).
\set ON_ERROR_STOP on
insert into auth.users (id, email, created_at) values
  ('00000000-0000-0000-0000-000000000001', 'someone@example.com',      now() - interval '40 days'),  -- a customer who talked
  ('00000000-0000-0000-0000-000000000002', 'old@zad-qa.invalid',       now() - interval '25 hours'), -- a trial that ended
  ('00000000-0000-0000-0000-000000000003', 'today@zad-qa.invalid',     now() - interval '1 hour'),   -- a trial running now
  ('00000000-0000-0000-0000-000000000004', 'leaving@example.com',      now() - interval '40 days'),  -- asked to be deleted
  ('00000000-0000-0000-0000-000000000005', null,                       now() - interval '40 days'),  -- signed up by phone
  ('00000000-0000-0000-0000-000000000006', 'zad-qa.invalid@example.com', now() - interval '40 days'); -- a customer, only looks like one
insert into zad_users (id, created_at) select id, created_at from auth.users;
insert into zad_chat_turns (user_id, role) select id, 'user' from auth.users;
insert into zad_account_deletions values ('00000000-0000-0000-0000-000000000004', 'pending'), ('00000000-0000-0000-0000-000000000005', 'cancelled');
-- Every home is due, for a different reason each: never computed, changed, old.
insert into zad_home_state (user_id, version, computed_at, dirty_at)
select id, 1, case right(id::text, 1) when '1' then null when '2' then null when '3' then now() - interval '7 hours' else now() - interval '20 minutes' end, now() - interval '5 minutes'
  from auth.users;

create or replace function pg_temp.tail(uuid[]) returns text language sql as $$ select coalesce(string_agg(right(u::text, 1), '' order by u), '') from unnest($1) u $$;

do $$
declare
  active text := pg_temp.tail(array(select public.zad_active_user_ids(7)));
  due text := pg_temp.tail(array(select user_id from public.zad_home_states_due(1, 50)));
begin
  assert pg_temp.tail(array(select id from auth.users where public.zad_account_parked(id))) = '24', 'parked: the ended trial and the one who leaves';
  assert active = '1356', format('active %s', active);
  assert due = '1356', format('homes due %s', due);
  assert public.zad_account_silent('00000000-0000-0000-0000-000000000002'), 'no greeting to an ended trial, though it talked';
  assert not public.zad_account_silent('00000000-0000-0000-0000-000000000001'), 'the customer still gets his';

  update zad_account_deletions set status = 'cancelled' where user_id = '00000000-0000-0000-0000-000000000004';
  assert not public.zad_account_parked('00000000-0000-0000-0000-000000000004'), 'changed his mind: back to work';
  assert pg_temp.tail(array(select user_id from public.zad_home_states_due(1, 50))) = '13456', 'and his home is rebuilt';

  assert not has_function_privilege('authenticated', 'public.zad_account_parked(uuid)', 'execute')
     and not has_function_privilege('anon', 'public.zad_account_parked(uuid)', 'execute'), 'only the server asks';
end $$;
\echo trial_accounts_parked_test: all checks passed

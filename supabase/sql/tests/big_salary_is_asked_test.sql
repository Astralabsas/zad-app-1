-- 20261234260000: a salary bigger than the usual transfers is asked about, and the app can answer.
create or replace function pg_temp.ok(p boolean, m text) returns void language plpgsql as $$
begin if p is not true then raise exception 'FAILED: %', m; end if; end $$;
create or replace function pg_temp.moments(p_user uuid) returns bigint language sql as $$
  select count(*) from public.zad_voice_moments where user_id = p_user and moment = 'salary_cycle' $$;
insert into auth.users values ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000b1') on conflict do nothing;
-- The cycle day is never today, whatever day the test runs on.
insert into public.zad_users (id, currency, country, cycle_start_day)
  select u::uuid, 'EGP', 'EG', (extract(day from now() at time zone 'Africa/Cairo')::int % 28) + 1
    from unnest(array['00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000b1']) u;
-- Only small transfers on record, and 4,000 spent this month.
insert into public.zad_transactions (user_id, amount, txn_kind, source_type, created_at) values
  ('00000000-0000-0000-0000-0000000000a1', 1000, 'income', 'notification_listener', now() - interval '45 days'),
  ('00000000-0000-0000-0000-0000000000a1', 500, 'income', 'notification_listener', now() - interval '80 days'),
  ('00000000-0000-0000-0000-0000000000a1', 4000, 'expense', 'notification_listener', now() - interval '3 days');

insert into public.zad_transactions (user_id, amount, txn_kind, source_type) values ('00000000-0000-0000-0000-0000000000a1', 1500, 'income', 'notification_listener');
select pg_temp.ok(pg_temp.moments('00000000-0000-0000-0000-0000000000a1') = 0, 'above the usual but far below the month''s spending: silent');
insert into public.zad_transactions (user_id, amount, txn_kind, source_type) values ('00000000-0000-0000-0000-0000000000a1', 300, 'income', 'notification_listener');
select pg_temp.ok(pg_temp.moments('00000000-0000-0000-0000-0000000000a1') = 0, 'below the usual: silent');
insert into public.zad_transactions (user_id, amount, txn_kind, source_type) values ('00000000-0000-0000-0000-0000000000a1', 9000, 'income', 'notification_listener');
select pg_temp.ok(pg_temp.moments('00000000-0000-0000-0000-0000000000a1') = 1, 'nine times the usual transfer and twice the spending: asks');

-- The app's answer.
do $$ begin
  perform public.zad_answer_salary_cycle((select id from public.zad_voice_moments limit 1), true);
  raise exception 'FAILED: nobody signed in was answered';
exception when insufficient_privilege then null; end $$;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b1', false), set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1"}', false);
select pg_temp.ok(public.zad_answer_salary_cycle((select id from public.zad_voice_moments limit 1), true) ->> 'reason' = 'not_found', 'another person''s question cannot be answered');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', false), set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', false);
select pg_temp.ok(public.zad_answer_salary_cycle((select id from public.zad_voice_moments limit 1), true) ->> 'answer' = 'yes', 'the owner says yes');
select pg_temp.ok((select cycle_start_day from public.zad_users where id = '00000000-0000-0000-0000-0000000000a1') = extract(day from now() at time zone 'Africa/Cairo')::int, 'the month starts on the day it came');
select pg_temp.ok(not has_function_privilege('anon', 'public.zad_answer_salary_cycle(uuid, boolean)', 'execute'), 'not for a visitor');

-- The family's figures carry the money in hand beside what the reserved bills leave.
create or replace function public.zad_family_share_granted(p_viewer uuid, p_owner uuid, p_scope text) returns boolean language sql stable as $$ select p_viewer = p_owner $$;
create or replace function public.zad_budget_state(p_user uuid, p_tz text default null) returns jsonb language sql stable as $$
  select '{"currency":"EGP","monthly_limit":325,"spent":2655.5,"committed":4290,"available":2879.5,"remaining":7169.5}'::jsonb $$;
alter table public.family_members add column if not exists alias text;
alter table public.family_members drop constraint if exists family_members_family_id_fkey;
insert into public.family_members (family_id, user_id, role) values (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', 'admin');
select pg_temp.ok((public.zad_family_money_view() -> 'totals' ->> 'balance')::numeric = 7169.5, 'the family''s money in hand');

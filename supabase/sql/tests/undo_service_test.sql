-- F4: the service-role undo wrapper (Telegram button), and the undo of a money edit.
-- Run after undo_every_table_scaffold.sql, 20261128200000, 20261121140000, 20261129090000 and 20261201040000.
-- The txn-kind trigger (20260815123718) is recreated here, trimmed.
\set ON_ERROR_STOP on
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;

alter table public.zad_transactions add column if not exists txn_kind text, add column if not exists is_expense boolean;
create or replace function public.t_enforce_txn_kind() returns trigger language plpgsql as $$
begin
  if new.is_expense is false and new.txn_kind = 'expense' then new.txn_kind := 'income';
  elsif new.is_expense is true and new.txn_kind = 'income' then new.txn_kind := 'expense';
  end if;
  return new;
end $$;
create trigger t_enforce before insert or update on public.zad_transactions
  for each row execute function public.t_enforce_txn_kind();
grant usage on schema public to authenticated, service_role;

-- a logged expense (insert), and an income turned into an expense (update with is_expense in previous)
insert into zad_transactions (id, user_id, amount, txn_kind, is_expense) values
  ('cccccccc-0000-0000-0000-00000000000a', '11111111-1111-1111-1111-111111111111', 50, 'expense', true),
  ('cccccccc-0000-0000-0000-00000000000b', '11111111-1111-1111-1111-111111111111', 500, 'expense', true);
insert into agent_actions (id, user_id, tool_name, target_table, target_id, previous_state, new_state) values
  ('dddddddd-0000-0000-0000-00000000000a', '11111111-1111-1111-1111-111111111111', 'log_transaction', 'zad_transactions',
   'cccccccc-0000-0000-0000-00000000000a', null, '{"amount":50}'),
  ('dddddddd-0000-0000-0000-00000000000b', '11111111-1111-1111-1111-111111111111', 'update_transaction', 'zad_transactions',
   'cccccccc-0000-0000-0000-00000000000b', '{"amount":500,"txn_kind":"income","is_expense":false}', '{"txn_kind":"expense"}');

-- 1) customers cannot call the wrapper
set role authenticated;
do $$ begin
  perform zad_agent_undo_service('11111111-1111-1111-1111-111111111111', 'dddddddd-0000-0000-0000-00000000000a');
  raise exception 'FAILED: authenticated ran the service undo';
exception when insufficient_privilege then null; end $$;
reset role;

select set_config('request.jwt.claims', '{"role":"service_role"}', false);
set role service_role;
-- 2) another account's action is not found, and nothing changes
select pg_temp.check(zad_agent_undo_service('22222222-2222-2222-2222-222222222222', 'dddddddd-0000-0000-0000-00000000000a') ->> 'error' = 'no_action_to_undo', 'other user refused');
-- 3) no action id = no undo (never "the last thing")
select pg_temp.check(zad_agent_undo_service('11111111-1111-1111-1111-111111111111', null) ->> 'error' = 'bad_request', 'null action refused');
-- 4) the owner's button undoes the logged expense, once
select pg_temp.check((zad_agent_undo_service('11111111-1111-1111-1111-111111111111', 'dddddddd-0000-0000-0000-00000000000a') ->> 'ok')::boolean, 'undo ok');
select pg_temp.check(zad_agent_undo_service('11111111-1111-1111-1111-111111111111', 'dddddddd-0000-0000-0000-00000000000a') ->> 'error' = 'already_undone', 'second press refused');
-- 5) a kind change comes back whole
select pg_temp.check((zad_agent_undo_service('11111111-1111-1111-1111-111111111111', 'dddddddd-0000-0000-0000-00000000000b') ->> 'ok')::boolean, 'undo edit ok');
-- 6) the claims are what they were
select pg_temp.check(current_setting('request.jwt.claims', true) = '{"role":"service_role"}', 'claims restored');
reset role;

select pg_temp.check(not exists (select 1 from zad_transactions where id = 'cccccccc-0000-0000-0000-00000000000a'), 'expense removed');
select pg_temp.check((select txn_kind = 'income' and is_expense is false from zad_transactions where id = 'cccccccc-0000-0000-0000-00000000000b'), 'kind restored');
select 'undo_service ok';

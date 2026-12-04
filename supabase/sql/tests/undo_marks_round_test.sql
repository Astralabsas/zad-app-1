-- P3.4: undo marks the producing round 'reverted'.
-- Run after undo_every_table_scaffold.sql, 20261121140000, 20261128200000 and 20261129090000.
\set ON_ERROR_STOP on
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;

select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111"}', false);

insert into zad_round_trace (trace_id, engine, outcome) values
  ('trace-undo-0001', 'gemini:m1', 'accepted'),
  ('trace-undo-0001', 'groq:g1', 'error'),
  ('trace-undo-0002', 'gemini:m1', 'accepted');
insert into zad_memory values ('cccccccc-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', null, 'x');
insert into agent_actions (id, user_id, tool_name, target_table, target_id, previous_state, new_state, trace_id) values
  ('dddddddd-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'add_memory', 'zad_memory',
   'cccccccc-0000-0000-0000-000000000001', null, '{}', 'trace-undo-0001');

-- 1) undo as the customer role flips the accepted round, leaves errors and other traces alone
set role authenticated;
select pg_temp.check((zad_agent_undo('dddddddd-0000-0000-0000-000000000001') ->> 'ok')::boolean, 'undo ok');
reset role;
select pg_temp.check((select outcome from zad_round_trace where engine = 'gemini:m1' and trace_id = 'trace-undo-0001') = 'reverted', 'round reverted');
select pg_temp.check((select outcome from zad_round_trace where engine = 'groq:g1') = 'error', 'error round untouched');
select pg_temp.check((select outcome from zad_round_trace where trace_id = 'trace-undo-0002') = 'accepted', 'other trace untouched');

-- 2) a round already edited is not dragged back to reverted by a later undo of the same trace
update zad_round_trace set outcome = 'edited' where trace_id = 'trace-undo-0002';
insert into zad_memory values ('cccccccc-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', null, 'y');
insert into agent_actions (id, user_id, tool_name, target_table, target_id, previous_state, new_state, trace_id) values
  ('dddddddd-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'add_memory', 'zad_memory',
   'cccccccc-0000-0000-0000-000000000002', null, '{}', 'trace-undo-0002');
select zad_agent_undo('dddddddd-0000-0000-0000-000000000002');
select pg_temp.check((select outcome from zad_round_trace where trace_id = 'trace-undo-0002') = 'edited', 'edited stays edited');

-- 3) null trace: undo works as before
insert into zad_memory values ('cccccccc-0000-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', null, 'z');
insert into agent_actions (id, user_id, tool_name, target_table, target_id, previous_state, new_state) values
  ('dddddddd-0000-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'add_memory', 'zad_memory',
   'cccccccc-0000-0000-0000-000000000003', null, '{}');
select pg_temp.check((zad_agent_undo('dddddddd-0000-0000-0000-000000000003') ->> 'ok')::boolean, 'null-trace undo ok');
select pg_temp.check(not exists (select 1 from zad_memory where id = 'cccccccc-0000-0000-0000-000000000003'), 'null-trace row removed');

-- 4) second undo touches nothing
update zad_round_trace set outcome = 'accepted' where trace_id = 'trace-undo-0001' and engine = 'gemini:m1';
select pg_temp.check(zad_agent_undo('dddddddd-0000-0000-0000-000000000001') ->> 'error' = 'already_undone', 'second undo refused');
select pg_temp.check((select outcome from zad_round_trace where trace_id = 'trace-undo-0001' and engine = 'gemini:m1') = 'accepted', 'second undo did not mark');

-- 5) trace_id length check
do $$ begin
  insert into agent_actions (user_id, tool_name, trace_id) values ('11111111-1111-1111-1111-111111111111', 't', 'short');
  raise exception 'FAILED: short trace accepted';
exception when check_violation then null; end $$;
select 'undo_marks_round ok';

-- Undo of 20261234320000_plan_result.sql. Results already written stay.
drop trigger if exists zad_plan_result on public.zad_agent_handoffs;
drop function if exists public.zad_plan_result_write();

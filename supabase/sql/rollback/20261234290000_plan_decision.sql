-- Undo of 20261234290000_plan_decision.sql. NOT VALID: rows already written with the new values stay, the old lists
-- apply to new writes only, so this never fails.
alter table public.zad_decision_log drop constraint if exists zad_decision_log_kind_check;
alter table public.zad_decision_log drop constraint if exists zad_decision_log_result_check;
alter table public.zad_decision_log
  add constraint zad_decision_log_kind_check check (kind in ('gold', 'invest', 'save', 'other')) not valid,
  add constraint zad_decision_log_result_check check (result in ('gained', 'lost', 'neutral')) not valid;

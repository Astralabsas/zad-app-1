-- On top of the early_payday chain: the index the alert's ON CONFLICT names. Scratch only.
create unique index if not exists idx_agent_tasks_proactive_dedup on public.agent_tasks (user_id, kind, ((created_at at time zone 'UTC')::date))
  where kind in ('spending_ahead', 'med_followup', 'bill_reminder');

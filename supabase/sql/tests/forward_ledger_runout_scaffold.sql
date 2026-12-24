-- What zad_forward_ledger reads beyond the pantry run-out chain. The money side is stubbed.
create table public.zad_obligations (user_id uuid, title text, amount numeric, active boolean, recurrence text, due_day int, due_date date);
create table public.zad_subscriptions (user_id uuid, title text, amount numeric, is_active boolean, renewal_date date, due_day int, billing_cycle text);
create table public.zad_transactions (user_id uuid, title text, amount double precision, txn_kind text, created_at timestamptz, linked_obligation_id uuid);
create function public.zad_obligation_next_due(text, int, date, date) returns date language sql immutable as $$ select null::date $$;
create function public.zad_subscription_next_renewal(date, int, text, date) returns date language sql immutable as $$ select null::date $$;
create function public.zad_budget_state(p_user uuid, p_tz text) returns jsonb language sql stable as $$
  select jsonb_build_object('as_of', current_date, 'balance', 300, 'velocity', 0.3, 'currency', 'SAR') $$;

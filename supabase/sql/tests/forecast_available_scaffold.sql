-- What 20261234140000_forecast_alert_uses_available.sql reads beyond forecast_said_scaffold.sql:
-- zad_budget_state, stubbed; the test sets `available` per home.
create table test_available (user_id uuid primary key, available numeric);
create function public.zad_budget_state(p_user uuid, p_tz text default null) returns jsonb language sql stable as
  $$ select jsonb_build_object('available', (select available from public.test_available where user_id = p_user)) $$;

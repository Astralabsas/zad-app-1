-- 2.5 (R10): fixes found by the permissions-matrix test (sql/tests/rls_matrix_test.sql).
-- 1. A child account could INSERT budget rows directly: minor_blind_budget (20261128190000) restricts SELECT only, and UPDATE/DELETE
--    inherit it (no visible row), but a plain INSERT never reads. The header of that migration says «no read, no write».
--    The door (security definer) is not affected; only direct client writes are.
-- Rollback: drop policy minor_blind_budget_insert on each table below.
do $$ declare t text; begin
  foreach t in array array['zad_transactions', 'zad_debts', 'zad_subscriptions', 'zad_obligations', 'zad_category_budgets', 'family_goals'] loop
    if to_regclass('public.' || t) is not null then
      execute format('drop policy if exists minor_blind_budget_insert on public.%I', t);
      execute format('create policy minor_blind_budget_insert on public.%I as restrictive for insert to authenticated with check (not (select public.zad_i_am_minor()))', t);
    end if;
  end loop;
end $$;

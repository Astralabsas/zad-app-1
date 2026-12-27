-- «How much did the child spend» is one figure: what the child's own zad_budget_state counts, txn_kind = 'expense'.
-- The parent's page, the weekly report and the parent's alert summed is_expense rows, so a cash withdrawal or a
-- transfer counted as the child's spending. Each reader keeps its own period.
-- Rollback: supabase/sql/rollback/20261234160000_one_child_spent_figure.sql

-- The one row filter, for the weekly report (parent-digest) and the parent's alert.
create or replace function public.zad_real_expenses(p_user uuid, p_since timestamptz)
returns table (amount numeric, category text, created_at timestamptz)
language sql stable set search_path = public as $$
  select t.amount::numeric, t.category, t.created_at
  from public.zad_transactions t
  where t.user_id = p_user and t.txn_kind = 'expense' and (p_since is null or t.created_at >= p_since);
$$;
revoke all on function public.zad_real_expenses(uuid, timestamptz) from public, anon, authenticated;
grant execute on function public.zad_real_expenses(uuid, timestamptz) to service_role;

-- The parent's page: each child's own figures. Same people as before: an admin, about the role = 'child' members of
-- their family (the family_admin_read_child_transactions and zad_i_guard rule).
create or replace function public.zad_family_children_spent(p_family uuid)
returns table (user_id uuid, spent numeric, monthly_limit numeric)
language sql stable security definer set search_path = public, pg_temp as $$
  select c.user_id,
         coalesce((b.state ->> 'cycle_spent')::numeric, 0),
         coalesce((b.state ->> 'monthly_limit')::numeric, 0)
  from public.family_members c
  cross join lateral (select public.zad_budget_state(c.user_id) as state) b
  where c.family_id = p_family and c.role = 'child' and c.user_id is not null
    and exists (select 1 from public.family_members a
                 where a.family_id = p_family and a.user_id = auth.uid() and a.role = 'admin');
$$;
revoke all on function public.zad_family_children_spent(uuid) from public, anon;
grant execute on function public.zad_family_children_spent(uuid) to authenticated;

-- Body of 20260809000000, only the row filter changed.
CREATE OR REPLACE FUNCTION public.notify_parents_on_child_spend()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $function$
DECLARE
    child_role TEXT;
    budget_ceiling DOUBLE PRECISION;
    current_month TEXT;
    month_spent DOUBLE PRECISION;
    spent_pct INT;
    parent_id UUID;
    parent_user_id UUID;
    threshold_to_fire INT;
BEGIN
    IF NEW.txn_kind IS DISTINCT FROM 'expense' THEN RETURN NEW; END IF;
    SELECT role INTO child_role FROM family_members WHERE user_id = NEW.user_id;
    IF child_role <> 'child' THEN RETURN NEW; END IF;
    SELECT monthly_limit INTO budget_ceiling FROM zad_users WHERE id = NEW.user_id;
    IF budget_ceiling IS NULL OR budget_ceiling <= 0 THEN RETURN NEW; END IF;
    current_month := to_char(NEW.created_at, 'YYYY-MM');
    SELECT COALESCE(SUM(amount), 0) INTO month_spent FROM public.zad_real_expenses(NEW.user_id, NULL)
      WHERE to_char(created_at, 'YYYY-MM') = current_month;
    spent_pct := (month_spent::NUMERIC / budget_ceiling * 100)::INT;
    threshold_to_fire := CASE WHEN spent_pct >= 100 AND NOT EXISTS (SELECT 1 FROM sent_budget_alerts WHERE user_id = NEW.user_id AND threshold = 100 AND month = current_month) THEN 100
                              WHEN spent_pct >= 90 AND NOT EXISTS (SELECT 1 FROM sent_budget_alerts WHERE user_id = NEW.user_id AND threshold = 90 AND month = current_month) THEN 90
                              WHEN spent_pct >= 75 AND NOT EXISTS (SELECT 1 FROM sent_budget_alerts WHERE user_id = NEW.user_id AND threshold = 75 AND month = current_month) THEN 75 END;
    IF threshold_to_fire IS NOT NULL THEN
      INSERT INTO sent_budget_alerts (user_id, threshold, month) VALUES (NEW.user_id, threshold_to_fire, current_month) ON CONFLICT (user_id, threshold, month) DO NOTHING;
      FOR parent_id IN SELECT DISTINCT fm_admin.id FROM family_members fm_admin JOIN family_members fm_child ON fm_child.family_id = fm_admin.family_id WHERE fm_child.user_id = NEW.user_id AND fm_child.role = 'child' AND fm_admin.role = 'admin' LOOP
        SELECT user_id INTO parent_user_id FROM family_members WHERE id = parent_id;
        IF parent_user_id IS NOT NULL THEN
          INSERT INTO app_notifications (user_id, title, message, created_at) VALUES (parent_user_id,
            CASE threshold_to_fire WHEN 100 THEN '⛔ ميزانية ' || (SELECT alias FROM family_members WHERE user_id = NEW.user_id) || ' امتلأت' WHEN 90 THEN '⚠️ ميزانية ' || (SELECT alias FROM family_members WHERE user_id = NEW.user_id) || ' قاربت النفاد' WHEN 75 THEN '💡 ميزانية ' || (SELECT alias FROM family_members WHERE user_id = NEW.user_id) || ' استخدام 75%' END,
            'مصروف شهري: ' || month_spent::TEXT || ' من ' || budget_ceiling::TEXT || ' (' || spent_pct::TEXT || '%)', now());
        END IF;
      END LOOP;
    END IF;
    RETURN NEW;
END;
$function$;

-- Rollback for 20261234340000_medicine_course_history.sql.
-- Keeps zad_pharmacy_items.course_ends_on (nullable, harmless) because the patched
-- zad_intent_pharmacy door references it; dropping the column would break that door.
do $c$ begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule('end-medicine-courses-hourly');
  end if;
exception when others then null; -- job already gone
end $c$;
drop trigger if exists zad_pharmacy_items_history on public.zad_pharmacy_items;
do $t$ begin
  if to_regclass('public.zad_account_deletions') is not null then
    drop trigger if exists zad_account_deletions_medicine_history on public.zad_account_deletions;
  end if;
  if to_regclass('public.agent_actions') is not null then
    drop trigger if exists agent_actions_medicine_history on public.agent_actions;
  end if;
end $t$;
drop function if exists public.zad_end_medicine_courses();
drop function if exists public.zad_medicine_history_forget();
drop function if exists public.zad_medicine_history_sync();
drop table if exists public.zad_medicine_history;

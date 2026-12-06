-- app_notifications.source: which world an alert came from (budget, subs, ph, inv, appt, maint, docs...).
-- Nullable and not backfilled: the client keeps guessing from the wording (notificationSource) when it is null.
alter table public.app_notifications add column if not exists source text;

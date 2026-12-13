-- Plan 1.2 (risk R4): a member can no longer insert an app notification for
-- another person. Before this, the notify_self_or_family_member policy let any
-- family member write into another member's inbox, and the Telegram trigger
-- forwarded it in the bot's voice.
-- Every legitimate cross-user notification goes through SECURITY DEFINER
-- functions (allowance, chores, shares, purchase requests, relatives, support)
-- or edge functions with the service role, which RLS does not restrict. The app
-- itself only inserts for the signed-in user (smart_notifications.dart).
--
-- Tested on production inside a rolled-back transaction (2026-12-13): before,
-- the Saudi test father inserted into the child's inbox (1 row); after, that is
-- refused by RLS and his own insert still works (1 row).
--
-- Rollback:
--   drop policy if exists notify_self_only on public.app_notifications;
--   create policy notify_self_or_family_member on public.app_notifications
--     for insert with check (user_id = (select auth.uid()) or user_id in (
--       select fm.user_id from public.family_members fm
--       where fm.family_id in (select public.get_my_family_ids())));

drop policy if exists notify_self_or_family_member on public.app_notifications;
drop policy if exists notify_self_only on public.app_notifications;
create policy notify_self_only on public.app_notifications
  for insert to authenticated
  with check (user_id = (select auth.uid()));

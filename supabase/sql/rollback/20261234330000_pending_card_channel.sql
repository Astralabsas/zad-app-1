-- Rollback of 20261234330000_pending_card_channel.sql.
-- App cards have no chat, so they are removed first; chat_id can then be required again.
-- Older app builds keep working: they confirm without a saved card, as before.

delete from public.telegram_pending_tools where channel = 'app' or chat_id is null;

alter table public.telegram_pending_tools
  drop constraint if exists telegram_pending_tools_chat_for_telegram;
alter table public.telegram_pending_tools
  drop constraint if exists telegram_pending_tools_channel_check;
alter table public.telegram_pending_tools
  drop column if exists channel;
alter table public.telegram_pending_tools
  alter column chat_id set not null;

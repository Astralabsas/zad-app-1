-- One approval card, one state, whichever screen shows it (plan step 4, third row).
--
-- A card the app shows used to live only in the phone's own storage, so a «yes» in Telegram
-- could not reach it, and the app could confirm a card Telegram had already done. Now the
-- server saves the app's card in the same table as Telegram's, with the same claim
-- (pending -> confirmed once, not after expires_at). An app card has no Telegram chat, so
-- chat_id may be empty and `channel` says where the card was shown. Existing rows are Telegram's.
--
-- Rollback: supabase/sql/rollback/20261234330000_pending_card_channel.sql

alter table public.telegram_pending_tools
  alter column chat_id drop not null;

alter table public.telegram_pending_tools
  add column if not exists channel text not null default 'telegram';

alter table public.telegram_pending_tools
  drop constraint if exists telegram_pending_tools_channel_check;
alter table public.telegram_pending_tools
  add constraint telegram_pending_tools_channel_check check (channel in ('telegram', 'app'));

-- A Telegram card still names its chat; only an app card may leave it empty.
alter table public.telegram_pending_tools
  drop constraint if exists telegram_pending_tools_chat_for_telegram;
alter table public.telegram_pending_tools
  add constraint telegram_pending_tools_chat_for_telegram check (channel = 'app' or chat_id is not null);

comment on column public.telegram_pending_tools.channel is
  'Where the card was shown: telegram (chat_id set) or app (chat_id empty). Either channel may confirm it; the claim pending -> confirmed happens once.';

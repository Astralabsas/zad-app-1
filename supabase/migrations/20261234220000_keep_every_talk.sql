-- Every message used to delete the customer's 41st oldest one, so Zad could not know what was said last month and a new
-- phone found nothing. The talk now stays until the account is deleted (on delete cascade) or its owner deletes it.
-- Every reader already asks for a few rows or a few days, over idx_chat_turns_recent.
-- shortcut: plain rows, about 500 bytes each with the index; pack old months when the table passes 200 MB.
-- Rollback: supabase/sql/rollback/20261234220000_keep_every_talk.sql (it deletes all but the last 40 again on each write).
drop trigger if exists trg_chat_turns_trim on public.zad_chat_turns;
drop function if exists public.zad_chat_turns_trim();

comment on table public.zad_chat_turns is
  'Everything said between a customer and Zad, in the app and on Telegram. Kept while the account lives.';

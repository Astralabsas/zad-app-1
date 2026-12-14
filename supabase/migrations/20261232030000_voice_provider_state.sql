-- Plans 1.16/1.17: quota/health state per TTS provider, shared by the app voice and Telegram voice.
-- Rollback: drop table public.zad_voice_provider_state; (callers fall back to no cooldown state).
create table if not exists public.zad_voice_provider_state (
  provider text primary key,
  cooled_until timestamptz,
  last_error text,
  ok_count int not null default 0,
  fail_count int not null default 0,
  updated_at timestamptz not null default now()
);
alter table public.zad_voice_provider_state enable row level security;
revoke all on public.zad_voice_provider_state from public, anon, authenticated;

-- On top of the early_payday chain: what 20261234210000 reads beyond it. Scratch only.
\set ON_ERROR_STOP on
alter table auth.users add column if not exists last_sign_in_at timestamptz;
create table public.zad_house_learnings (id uuid primary key default gen_random_uuid(), user_id uuid, note text, answer text, answered_at timestamptz);
alter table public.zad_voice_moments add column if not exists dedupe_key text, add column if not exists status text default 'pending';
create unique index zad_voice_moments_once on public.zad_voice_moments (user_id, dedupe_key);

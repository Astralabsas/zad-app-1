-- Minimal zad_appointments as it stood before 20261233600000 (no FK: scratch db).
create table public.zad_appointments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  title text not null,
  source text not null default 'app'
    check (source in ('app', 'voice', 'chat', 'telegram', 'notification')),
  starts_at timestamptz not null default now()
);

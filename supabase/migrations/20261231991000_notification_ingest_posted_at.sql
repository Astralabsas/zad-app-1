-- R11: keep the phone's post time so two real identical bank messages are not collapsed into one.
-- Additive, nullable; old code ignores it. Rollback: alter table ... drop column posted_at.
alter table public.zad_notification_ingest_events add column if not exists posted_at timestamptz;

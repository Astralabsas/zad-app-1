-- Scratch only, after the radar chain (… 20261223000000): what 20261231400000 reads. Never against live.
\set ON_ERROR_STOP on
alter table public.zad_users add column if not exists currency text;

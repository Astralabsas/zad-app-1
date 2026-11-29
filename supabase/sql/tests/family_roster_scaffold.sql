-- On top of scratch_scaffold.sql + view_rpcs_scaffold.sql + visibility_matrix_scaffold.sql: the live columns the roster
-- (20261129110000) reads that those lack: family_members.avatar_emoji, zad_users.name / avatar_uri.
-- Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

alter table public.family_members add column if not exists avatar_emoji text;
alter table public.zad_users add column if not exists name text;
alter table public.zad_users add column if not exists avatar_uri text;

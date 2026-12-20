-- E29 custody schedule, after the home_links chain + home_link_medicines: only what zad_export_my_data reads by name
-- (20261205200000_member_traits and 20261205400000_export_own_chat). Never against live.
\set ON_ERROR_STOP on
create table public.zad_member_trait_facts (id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade, subject_user_id uuid, body text, created_at timestamptz default now());
create table public.zad_member_trait_verdicts (id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade, subject_user_id uuid, trait_key text, verdict text,
  decided_at timestamptz default now());
-- 20261205400000_export_own_chat: the family chat the export reads.
create table public.chat_messages (
  id uuid primary key default gen_random_uuid(), family_id uuid, sender_id text, message text not null,
  created_at timestamptz default now(), message_type text default 'TEXT', metadata text, voice_url text);
-- 20261233160000_custody_message_flag: the flags table the view reads.
create table if not exists public.zad_server_flags (key text primary key, enabled boolean not null default false);

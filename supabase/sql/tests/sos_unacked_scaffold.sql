-- E29 SOS: chat_messages (20260912220000) وget_my_family_ids فوق سلسلة appointment_child_test. Never against live.
\set ON_ERROR_STOP on
create table public.chat_messages (
  id uuid primary key default gen_random_uuid(), family_id uuid, sender_id text, message text not null,
  created_at timestamptz default now(), message_type text default 'TEXT', metadata text);
create function public.get_my_family_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select family_id from public.family_members where user_id = auth.uid() $$;
grant usage on schema public, auth to authenticated;

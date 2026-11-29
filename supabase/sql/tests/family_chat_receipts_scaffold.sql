-- On top of scratch_scaffold + view_rpcs_scaffold + visibility_matrix_scaffold + family_roster_scaffold: the live
-- family_typing_status table (and its old open policies, which 20261129140000 replaces). Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create table public.family_typing_status (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.family_groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  is_typing boolean not null default false,
  updated_at timestamptz default now());
alter table public.family_typing_status enable row level security;
create policy typing_status_select on public.family_typing_status for select using (family_id in (select public.get_my_family_ids()));
create policy typing_status_insert on public.family_typing_status for insert with check (auth.uid() = user_id);
create policy typing_status_update on public.family_typing_status for update using (auth.uid() = user_id);
grant select, insert, update on public.family_typing_status to authenticated;
grant select, insert, update on public.chat_messages to authenticated;

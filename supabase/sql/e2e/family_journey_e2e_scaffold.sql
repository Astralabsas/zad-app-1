-- After the runner's SQL chain: what PostgREST and the bot need that no earlier scaffold declares.
\set ON_ERROR_STOP on
do $$ begin create role authenticator noinherit login password 'pg'; exception when duplicate_object then null; end $$;
grant anon, authenticated, service_role to authenticator;
grant usage on schema public, auth, private to service_role;
grant usage on schema auth to authenticated;
grant select on auth.users to service_role;

-- zad-brain selects person_id on these (the real column comes from migration 20261232020000).
alter table public.zad_pharmacy_items add column if not exists person_id uuid;
alter table public.zad_transactions add column if not exists person_id uuid;
-- Who "mum" is (familyMembers.ts): every column it reads, or the relative silently does not resolve.
alter table public.family_members add column if not exists is_home boolean not null default true;
alter table public.family_members add column if not exists child_mode boolean not null default false;
alter table public.zad_household_members add column if not exists relation text,
  add column if not exists family_member_id uuid, add column if not exists person_id uuid;
create table if not exists public.zad_persons (id uuid primary key default gen_random_uuid(), household_id uuid,
  display_name text, linked_user_id uuid, archived_at timestamptz);
alter table public.zad_persons add column if not exists kind text;
alter table public.zad_customer_profile add column if not exists preferred_name text,
  add column if not exists household_role text, add column if not exists gender text;
alter table public.zad_users add column if not exists share_rest_times boolean not null default false;
grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;

-- auth.users is not exposed to PostgREST; the test seeds accounts through this.
create function public.e2e_users(p uuid[]) returns void language sql security definer set search_path = public as $$
  insert into auth.users (id) select unnest(p) on conflict do nothing;
  insert into public.zad_users (id, currency, country) select unnest(p), 'EGP', 'EG' on conflict do nothing;
$$;
revoke all on function public.e2e_users(uuid[]) from public, anon, authenticated;
grant execute on function public.e2e_users(uuid[]) to service_role;

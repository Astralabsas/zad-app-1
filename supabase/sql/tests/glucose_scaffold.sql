-- E50 glucose, after events_ledger_scaffold .. family_buttons_scaffold + 20261129050000 + home_links_scaffold: the columns and
-- helpers the glucose migrations read (live shapes). Helper bodies are copies of 20261202210000 / 20261203000000. Never against live.
\set ON_ERROR_STOP on
alter table public.family_members add column if not exists invited_by uuid;
alter table public.zad_users add column if not exists sleep_bed int;
alter table public.zad_users add column if not exists sleep_wake int;
alter table public.zad_users add column if not exists country text;

create or replace function public.zad_urgent_is_adult(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null and not public.zad_is_minor_user(p_who)
     and not exists (select 1 from public.family_members where user_id = p_who and member_kind = 'child');
$$;
create or replace function public.zad_child_adults(p_child uuid)
returns uuid[] language sql stable security definer set search_path = public, pg_temp as $$
  select array(
    select b.user_id
      from public.family_members a
      join public.family_members b on b.family_id = a.family_id
     where a.user_id = p_child and b.user_id <> p_child
       and not public.zad_urgent_is_adult(p_child)
       and public.zad_urgent_is_adult(b.user_id)
     order by (b.user_id is not distinct from a.invited_by) desc, (coalesce(b.member_kind, '') in ('spouse', 'parent')) desc,
              (coalesce(b.role, '') = 'admin') desc, b.created_at, b.id
     limit 2);
$$;

-- Part 3: the voice moments queue (20260914003000, trimmed) and the market clock.
create table public.zad_voice_moments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  moment text not null, facts jsonb not null default '{}'::jsonb, dedupe_key text not null, status text not null default 'pending',
  created_at timestamptz not null default now(), unique (user_id, dedupe_key));
create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select 'Africa/Cairo' $$;

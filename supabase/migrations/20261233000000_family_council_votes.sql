-- 4.26 Family Council (`councilMerge`) & multi-member decision sessions.
-- Idempotent migration creating `zad_family_council_sessions` and `zad_family_council_votes`,
-- RLS policies checking `family_members`, and a minor-veto guard trigger preventing minors
-- from vetoing financial/medical sessions.

create table if not exists public.zad_family_council_sessions (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null,
  created_by uuid not null references auth.users(id) on delete cascade,
  topic text not null check (length(btrim(topic)) between 2 and 200),
  domain text not null default 'general' check (length(btrim(domain)) between 1 and 40),
  options jsonb not null default '[]'::jsonb,
  status text not null default 'open' check (status in ('open', 'resolved', 'cancelled')),
  verdict jsonb,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

create index if not exists idx_zad_family_council_sessions_family_status
  on public.zad_family_council_sessions (family_id, status, created_at desc);

create table if not exists public.zad_family_council_votes (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.zad_family_council_sessions(id) on delete cascade,
  family_id uuid not null,
  voter_id uuid not null references auth.users(id) on delete cascade,
  option text not null check (length(btrim(option)) between 1 and 80),
  score numeric not null default 0 check (score >= -1 and score <= 1),
  veto boolean not null default false,
  created_at timestamptz not null default now(),
  unique (session_id, voter_id, option)
);

create index if not exists idx_zad_family_council_votes_session
  on public.zad_family_council_votes (session_id, voter_id);

-- Helper: true when domain is financial or medical (protected against minor vetoes).
create or replace function public.zad_council_is_protected_domain(p_domain text)
returns boolean
language sql
immutable
as $$
  select lower(btrim(coalesce(p_domain, 'general'))) in (
    'financial', 'finance', 'money', 'budget',
    'medical', 'health', 'medicine', 'pharmacy'
  );
$$;

-- Helper: true when user is a minor via zad_is_minor_user or family_members role/kind.
create or replace function public.zad_council_is_minor(p_family_id uuid, p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select coalesce(public.zad_is_minor_user(p_user_id), false)
    or exists (
      select 1
      from public.family_members fm
      where fm.family_id = p_family_id
        and fm.user_id = p_user_id
        and (
          lower(coalesce(fm.role, '')) = 'child'
          or lower(coalesce(fm.member_kind, '')) in ('child', 'teen')
        )
    );
$$;
revoke all on function public.zad_council_is_minor(uuid, uuid) from public;
grant execute on function public.zad_council_is_minor(uuid, uuid) to authenticated, service_role;

-- Trigger guard: reject minor veto on financial/medical sessions even on direct/service writes,
-- and verify session is still open.
create or replace function public.zad_family_council_guard_vote()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_session record;
begin
  select id, family_id, domain, status
    into v_session
  from public.zad_family_council_sessions
  where id = new.session_id;

  if v_session.id is null then
    raise exception 'council_session_not_found' using errcode = '23503';
  end if;

  if v_session.status <> 'open' then
    raise exception 'council_session_closed' using errcode = '42501';
  end if;

  new.family_id := v_session.family_id;

  if new.veto = true
     and public.zad_council_is_protected_domain(v_session.domain)
     and public.zad_council_is_minor(v_session.family_id, new.voter_id) then
    raise exception 'minor_veto_forbidden' using errcode = '42501';
  end if;

  return new;
end;
$$;
revoke all on function public.zad_family_council_guard_vote() from public, anon, authenticated;

drop trigger if exists trg_zad_family_council_guard_vote on public.zad_family_council_votes;
create trigger trg_zad_family_council_guard_vote
  before insert or update on public.zad_family_council_votes
  for each row execute function public.zad_family_council_guard_vote();

alter table public.zad_family_council_sessions enable row level security;
alter table public.zad_family_council_votes enable row level security;

drop policy if exists zad_family_council_sessions_select on public.zad_family_council_sessions;
create policy zad_family_council_sessions_select
  on public.zad_family_council_sessions
  for select
  to authenticated
  using (
    exists (
      select 1 from public.family_members fm
      where fm.family_id = zad_family_council_sessions.family_id
        and fm.user_id = auth.uid()
    )
  );

drop policy if exists zad_family_council_sessions_insert on public.zad_family_council_sessions;
create policy zad_family_council_sessions_insert
  on public.zad_family_council_sessions
  for insert
  to authenticated
  with check (
    created_by = auth.uid()
    and exists (
      select 1 from public.family_members fm
      where fm.family_id = zad_family_council_sessions.family_id
        and fm.user_id = auth.uid()
    )
  );

drop policy if exists zad_family_council_sessions_update on public.zad_family_council_sessions;
create policy zad_family_council_sessions_update
  on public.zad_family_council_sessions
  for update
  to authenticated
  using (
    exists (
      select 1 from public.family_members fm
      where fm.family_id = zad_family_council_sessions.family_id
        and fm.user_id = auth.uid()
        and (
          fm.user_id = zad_family_council_sessions.created_by
          or lower(coalesce(fm.role, '')) in ('admin', 'head', 'owner', 'parent')
        )
    )
  )
  with check (
    exists (
      select 1 from public.family_members fm
      where fm.family_id = zad_family_council_sessions.family_id
        and fm.user_id = auth.uid()
    )
  );

drop policy if exists zad_family_council_votes_select on public.zad_family_council_votes;
create policy zad_family_council_votes_select
  on public.zad_family_council_votes
  for select
  to authenticated
  using (
    exists (
      select 1 from public.family_members fm
      where fm.family_id = zad_family_council_votes.family_id
        and fm.user_id = auth.uid()
    )
  );

drop policy if exists zad_family_council_votes_insert on public.zad_family_council_votes;
create policy zad_family_council_votes_insert
  on public.zad_family_council_votes
  for insert
  to authenticated
  with check (
    voter_id = auth.uid()
    and exists (
      select 1 from public.family_members fm
      where fm.family_id = zad_family_council_votes.family_id
        and fm.user_id = auth.uid()
    )
    and exists (
      select 1 from public.zad_family_council_sessions s
      where s.id = zad_family_council_votes.session_id
        and s.family_id = zad_family_council_votes.family_id
        and s.status = 'open'
        and not (
          zad_family_council_votes.veto = true
          and public.zad_council_is_protected_domain(s.domain)
          and public.zad_council_is_minor(s.family_id, auth.uid())
        )
    )
  );

drop policy if exists zad_family_council_votes_update on public.zad_family_council_votes;
create policy zad_family_council_votes_update
  on public.zad_family_council_votes
  for update
  to authenticated
  using (
    voter_id = auth.uid()
    and exists (
      select 1 from public.family_members fm
      where fm.family_id = zad_family_council_votes.family_id
        and fm.user_id = auth.uid()
    )
  )
  with check (
    voter_id = auth.uid()
    and exists (
      select 1 from public.zad_family_council_sessions s
      where s.id = zad_family_council_votes.session_id
        and s.family_id = zad_family_council_votes.family_id
        and s.status = 'open'
        and not (
          zad_family_council_votes.veto = true
          and public.zad_council_is_protected_domain(s.domain)
          and public.zad_council_is_minor(s.family_id, auth.uid())
        )
    )
  );

grant select, insert, update on public.zad_family_council_sessions to authenticated, service_role;
grant select, insert, update on public.zad_family_council_votes to authenticated, service_role;

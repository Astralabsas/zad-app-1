-- Family Agent-to-Agent Mesh (`zad_agent_handoffs`) — flag `ZAD_FAMILY_MESH` (OFF by default).
-- Idempotent migration for structured inter-member agent handoffs across a household
-- and across linked co-parenting households (2.7 multi-home, child-only boundary).
--
-- Security invariants:
--   1. Both `from_user_id` and `to_user_id` cascade on `auth.users(id)` deletion (account purge safe).
--   2. Strict RLS: only sender (`from_user_id`) and target (`to_user_id`) can read their own handoffs.
--   3. Only authenticated members of the same household — or verified adult co-parents sharing a
--      custody child when `cross_home_child_only = true` — can insert handoffs.
--   4. Children/minors cannot create financial, medical/health, or alarm overrides for adults
--      (enforced both in RLS and in a BEFORE INSERT/UPDATE trigger guard).
--   5. `service_role` has full access; no open write policies for `public`, `anon`, or `authenticated`.

insert into public.zad_server_flags (key, enabled)
values ('family_mesh', false)
on conflict (key) do nothing;

create table if not exists public.zad_agent_handoffs (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.family_groups(id) on delete cascade,
  from_user_id uuid not null references auth.users(id) on delete cascade,
  to_user_id uuid not null references auth.users(id) on delete cascade,
  subject_person_id uuid references public.zad_persons(id) on delete set null,
  handoff_kind text not null check (
    handoff_kind in ('reminder', 'appointment_bind', 'alarm_request', 'calm_relay', 'coparent_sync')
  ),
  payload jsonb not null default '{}'::jsonb,
  mediation_suggested_text text check (
    mediation_suggested_text is null
    or char_length(btrim(mediation_suggested_text)) between 1 and 500
  ),
  status text not null default 'pending' check (
    status in ('pending', 'delivered', 'accepted', 'declined', 'expired')
  ),
  cross_home_child_only boolean not null default false,
  respects_quiet_hours boolean not null default true,
  created_at timestamptz not null default now(),
  delivered_at timestamptz,
  constraint zad_agent_handoffs_distinct_members check (from_user_id <> to_user_id),
  constraint zad_agent_handoffs_cross_home_no_alarm check (
    not cross_home_child_only or handoff_kind <> 'alarm_request'
  )
);

create index if not exists idx_zad_agent_handoffs_to_status
  on public.zad_agent_handoffs (to_user_id, status, created_at desc);

create index if not exists idx_zad_agent_handoffs_from_created
  on public.zad_agent_handoffs (from_user_id, created_at desc);

create index if not exists idx_zad_agent_handoffs_family_created
  on public.zad_agent_handoffs (family_id, created_at desc);

-- Helper: true when payload domain is protected against minor overrides (financial/medical).
create or replace function public.zad_handoff_is_protected_domain(p_domain text)
returns boolean
language sql
immutable
as $$
  select lower(btrim(coalesce(p_domain, 'general'))) in (
    'financial', 'finance', 'money', 'budget',
    'medical', 'health', 'medicine', 'pharmacy'
  );
$$;

-- Helper: true when payload domain is allowed across separate co-parenting households (child-only).
create or replace function public.zad_handoff_is_cross_home_child_domain(p_domain text)
returns boolean
language sql
immutable
as $$
  select lower(btrim(coalesce(p_domain, ''))) in (
    'child_schedule', 'child_medicine', 'child_school', 'child_driver_trip'
  );
$$;

-- Helper: true when a user is a minor in the given household (or globally via zad_is_minor_user).
-- Checks auth.uid() so authenticated callers can only query themselves or members of their own household.
create or replace function public.zad_handoff_is_minor(p_family_id uuid, p_member_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select case
    when auth.uid() is not null
      and auth.uid() <> p_member_user_id
      and not exists (
        select 1 from public.family_members caller_fm
        where caller_fm.family_id = p_family_id
          and caller_fm.user_id = auth.uid()
      ) then false
    else coalesce(public.zad_is_minor_user(p_member_user_id), false)
      or exists (
        select 1
        from public.family_members fm
        where fm.family_id = p_family_id
          and fm.user_id = p_member_user_id
          and (
            lower(coalesce(fm.role, '')) = 'child'
            or lower(coalesce(fm.member_kind, '')) in ('child', 'teen')
          )
      )
  end;
$$;
revoke all on function public.zad_handoff_is_minor(uuid, uuid) from public, anon;
grant execute on function public.zad_handoff_is_minor(uuid, uuid) to authenticated, service_role;

-- Helper: true when two adult users are co-parents sharing a child via zad_custody_children,
-- with `p_from_user_id` acting as an adult caregiver in `p_family_id`.
-- Checks auth.uid() so authenticated callers can only verify pairs involving themselves.
create or replace function public.zad_handoff_are_coparents(
  p_family_id uuid,
  p_from_user_id uuid,
  p_to_user_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select
    (auth.uid() is null or auth.uid() = p_from_user_id or auth.uid() = p_to_user_id)
    and p_from_user_id <> p_to_user_id
    and not coalesce(public.zad_is_minor_user(p_from_user_id), false)
    and not coalesce(public.zad_is_minor_user(p_to_user_id), false)
    and exists (
      select 1
      from public.zad_custody_children cc
      join public.family_members fm_from
        on fm_from.family_id = p_family_id
       and fm_from.user_id = p_from_user_id
       and lower(coalesce(fm_from.role, '')) in ('admin', 'head', 'owner', 'parent')
      join public.family_members fm_to
        on fm_to.user_id = p_to_user_id
       and lower(coalesce(fm_to.role, '')) in ('admin', 'head', 'owner', 'parent')
      where (
        (fm_from.family_id = cc.family_a and fm_to.family_id = cc.family_b)
        or (fm_from.family_id = cc.family_b and fm_to.family_id = cc.family_a)
      )
    );
$$;
revoke all on function public.zad_handoff_are_coparents(uuid, uuid, uuid) from public, anon;
grant execute on function public.zad_handoff_are_coparents(uuid, uuid, uuid) to authenticated, service_role;

-- Trigger guard: enforce household/co-parent membership, child-override prevention,
-- cross-home child-only boundary, and immutable fields on update (defense-in-depth even for service writes).
create or replace function public.zad_agent_handoffs_guard()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_domain text := lower(btrim(coalesce(new.payload->>'domain', 'general')));
  v_sender_minor boolean;
  v_target_minor boolean;
  v_caller uuid := auth.uid();
begin
  if new.from_user_id = new.to_user_id then
    raise exception 'handoff_self_forbidden' using errcode = '23514';
  end if;

  if tg_op = 'UPDATE' then
    if new.family_id is distinct from old.family_id
       or new.from_user_id is distinct from old.from_user_id
       or new.to_user_id is distinct from old.to_user_id
       or new.subject_person_id is distinct from old.subject_person_id
       or new.handoff_kind is distinct from old.handoff_kind
       or new.cross_home_child_only is distinct from old.cross_home_child_only then
      raise exception 'handoff_immutable_fields' using errcode = '42501';
    end if;

    if v_caller is not null then
      if v_caller = old.to_user_id then
        -- Target may only acknowledge/deliver/accept/decline, never rewrite sender payload.
        if new.payload is distinct from old.payload
           or new.mediation_suggested_text is distinct from old.mediation_suggested_text
           or new.respects_quiet_hours is distinct from old.respects_quiet_hours then
          raise exception 'handoff_target_payload_immutable' using errcode = '42501';
        end if;
      elsif v_caller = old.from_user_id then
        -- Sender may only expire/cancel a pending handoff, never forge target acceptance.
        if new.status in ('delivered', 'accepted', 'declined') and new.status is distinct from old.status then
          raise exception 'handoff_sender_cannot_accept' using errcode = '42501';
        end if;
      end if;
    end if;
  end if;

  -- Membership & co-parent verification on insert
  if tg_op = 'INSERT' then
    if new.cross_home_child_only = false then
      if not exists (
        select 1 from public.family_members fm
        where fm.family_id = new.family_id and fm.user_id = new.from_user_id
      ) or not exists (
        select 1 from public.family_members fm
        where fm.family_id = new.family_id and fm.user_id = new.to_user_id
      ) then
        raise exception 'handoff_members_not_in_family' using errcode = '42501';
      end if;
    else
      if not public.zad_handoff_are_coparents(new.family_id, new.from_user_id, new.to_user_id) then
        raise exception 'handoff_coparent_link_required' using errcode = '42501';
      end if;
    end if;
  end if;

  v_sender_minor := public.zad_handoff_is_minor(new.family_id, new.from_user_id);
  v_target_minor := public.zad_handoff_is_minor(new.family_id, new.to_user_id);

  if v_sender_minor and not v_target_minor then
    if new.handoff_kind = 'alarm_request' or public.zad_handoff_is_protected_domain(v_domain) then
      raise exception 'child_override_forbidden' using errcode = '42501';
    end if;
  end if;

  if new.cross_home_child_only = true then
    if new.handoff_kind = 'alarm_request'
       or new.subject_person_id is null
       or not public.zad_handoff_is_cross_home_child_domain(v_domain) then
      raise exception 'cross_home_child_only_violation' using errcode = '42501';
    end if;
  end if;

  if new.status in ('delivered', 'accepted', 'declined') and new.delivered_at is null then
    new.delivered_at := now();
  end if;

  return new;
end;
$$;
revoke all on function public.zad_agent_handoffs_guard() from public, anon, authenticated;

drop trigger if exists trg_zad_agent_handoffs_guard on public.zad_agent_handoffs;
create trigger trg_zad_agent_handoffs_guard
  before insert or update on public.zad_agent_handoffs
  for each row execute function public.zad_agent_handoffs_guard();

alter table public.zad_agent_handoffs enable row level security;

revoke all on public.zad_agent_handoffs from public, anon;
grant select, insert, update on public.zad_agent_handoffs to authenticated;
grant select, insert, update, delete on public.zad_agent_handoffs to service_role;

drop policy if exists zad_agent_handoffs_select on public.zad_agent_handoffs;
create policy zad_agent_handoffs_select
  on public.zad_agent_handoffs
  for select
  to authenticated
  using (
    from_user_id = auth.uid()
    or to_user_id = auth.uid()
  );

drop policy if exists zad_agent_handoffs_insert on public.zad_agent_handoffs;
create policy zad_agent_handoffs_insert
  on public.zad_agent_handoffs
  for insert
  to authenticated
  with check (
    from_user_id = auth.uid()
    and from_user_id <> to_user_id
    and (
      (
        cross_home_child_only = false
        and exists (
          select 1 from public.family_members fm_sender
          where fm_sender.family_id = zad_agent_handoffs.family_id
            and fm_sender.user_id = auth.uid()
        )
        and exists (
          select 1 from public.family_members fm_target
          where fm_target.family_id = zad_agent_handoffs.family_id
            and fm_target.user_id = zad_agent_handoffs.to_user_id
        )
      )
      or (
        cross_home_child_only = true
        and subject_person_id is not null
        and handoff_kind <> 'alarm_request'
        and public.zad_handoff_is_cross_home_child_domain(payload->>'domain')
        and public.zad_handoff_are_coparents(
          zad_agent_handoffs.family_id,
          auth.uid(),
          zad_agent_handoffs.to_user_id
        )
      )
    )
    and not (
      public.zad_handoff_is_minor(zad_agent_handoffs.family_id, auth.uid())
      and not public.zad_handoff_is_minor(zad_agent_handoffs.family_id, zad_agent_handoffs.to_user_id)
      and (
        handoff_kind = 'alarm_request'
        or public.zad_handoff_is_protected_domain(payload->>'domain')
      )
    )
  );

drop policy if exists zad_agent_handoffs_update on public.zad_agent_handoffs;
create policy zad_agent_handoffs_update
  on public.zad_agent_handoffs
  for update
  to authenticated
  using (
    from_user_id = auth.uid()
    or to_user_id = auth.uid()
  )
  with check (
    from_user_id = auth.uid()
    or to_user_id = auth.uid()
  );

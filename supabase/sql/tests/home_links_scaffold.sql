-- E29 home links, after events_ledger_scaffold .. family_buttons_scaffold + 20261129050000: the trait column the manager
-- check reads, get_my_family_ids and the family_members RLS as live. Never against live.
\set ON_ERROR_STOP on
alter table public.family_members add column if not exists member_kind text;
create or replace function public.get_my_family_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select family_id from family_members where user_id = auth.uid(); $$;
alter table public.family_members enable row level security;
create policy family_members_select on public.family_members for select using (family_id in (select public.get_my_family_ids()));
grant select on public.family_members to authenticated;

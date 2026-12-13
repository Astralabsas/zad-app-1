-- Kinship awareness (owner 13/12): what each person calls each family member («ماما»، «أخويا»).
-- Additive only. Rollback = `drop table public.zad_member_relations;` (nothing else depends on it).
create table if not exists public.zad_member_relations (
  owner_id uuid not null references auth.users(id) on delete cascade,
  member_id uuid not null references auth.users(id) on delete cascade,
  relation text not null check (relation in (
    'mother','father','brother','sister','son','daughter','wife','husband',
    'grandmother','grandfather','grandson','granddaughter','uncle','aunt','cousin','other')),
  label text null,
  source text not null default 'user' check (source in ('user','inferred')),
  updated_at timestamptz not null default now(),
  primary key (owner_id, member_id),
  check (owner_id <> member_id)
);

alter table public.zad_member_relations enable row level security;
revoke all on public.zad_member_relations from anon;

-- Same family: both users appear in family_members with one family_id.
create or replace function public.zad_same_family(p_a uuid, p_b uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.family_members a
    join public.family_members b on b.family_id = a.family_id
    where a.user_id = p_a and b.user_id = p_b
      -- Only about yourself: without this any signed-in user could probe whether two strangers share a family.
      and (p_a = (select auth.uid()) or (select auth.role()) = 'service_role')
  );
$$;
revoke all on function public.zad_same_family(uuid, uuid) from public, anon;
grant execute on function public.zad_same_family(uuid, uuid) to authenticated, service_role;

drop policy if exists member_relations_select on public.zad_member_relations;
create policy member_relations_select on public.zad_member_relations
  for select to authenticated using ((select auth.uid()) = owner_id);

drop policy if exists member_relations_insert on public.zad_member_relations;
create policy member_relations_insert on public.zad_member_relations
  for insert to authenticated
  with check ((select auth.uid()) = owner_id and public.zad_same_family(owner_id, member_id));

drop policy if exists member_relations_update on public.zad_member_relations;
create policy member_relations_update on public.zad_member_relations
  for update to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id and public.zad_same_family(owner_id, member_id));

drop policy if exists member_relations_delete on public.zad_member_relations;
create policy member_relations_delete on public.zad_member_relations
  for delete to authenticated using ((select auth.uid()) = owner_id);

grant select, insert, update, delete on public.zad_member_relations to authenticated;
grant all on public.zad_member_relations to service_role;

-- A child-mode member no longer reads the notes adults shared with the family (live QA 21/12, finding [d]).
-- Owner approved this RLS change 21/12/2026. The brain already hid these from a child (familyScope); the table did not.
-- Rollback: re-run the policy body of 20261113060000_memory_family_share.sql.

drop policy if exists "family_shared_memory_select" on public.zad_memory;
create policy "family_shared_memory_select"
  on public.zad_memory for select
  using (
    family_id in (select get_my_family_ids())
    and exists (
      select 1 from public.family_members fm
       where fm.user_id = zad_memory.user_id and fm.family_id = zad_memory.family_id
    )
    and not exists (
      select 1 from public.family_members me
       where me.user_id = auth.uid() and me.family_id = zad_memory.family_id and me.child_mode
    )
  );

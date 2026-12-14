-- 2.5 (R10): after scratch_scaffold, view_rpcs_scaffold, visibility_matrix_scaffold: the money tables carry the LIVE policies
-- (copied from the migrations named below) instead of the select-only stand-ins, so the matrix test proves the real rules.
-- Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

do $$ declare t text; begin
  foreach t in array array['zad_transactions', 'zad_debts', 'zad_subscriptions', 'zad_obligations'] loop
    execute format('drop policy if exists own_rows on public.%I', t);
  end loop;
end $$;

-- 20260722050000 / 20260730130000 / 20260721170000: the owner, all commands.
create policy user_own_transactions on public.zad_transactions for all using (auth.uid() = user_id);
create policy user_own_subscriptions on public.zad_subscriptions for all using (auth.uid() = user_id);
create policy user_own_obligations on public.zad_obligations for all using (auth.uid() = user_id);
create policy zad_debts_select_own on public.zad_debts for select using (auth.uid() = user_id);
create policy zad_debts_insert_own on public.zad_debts for insert with check (auth.uid() = user_id);
create policy zad_debts_update_own on public.zad_debts for update using (auth.uid() = user_id);
create policy zad_debts_delete_own on public.zad_debts for delete using (auth.uid() = user_id);

-- 20260725140000: a family admin reads a child's transactions.
create policy family_admin_read_child_transactions on public.zad_transactions for select
  using (exists (select 1 from public.family_members fm_admin
                   join public.family_members fm_child on fm_child.family_id = fm_admin.family_id
                  where fm_admin.user_id = auth.uid() and fm_admin.role = 'admin'
                    and fm_child.user_id = zad_transactions.user_id and fm_child.role = 'child'));

-- 20260817002500: zad_users, one policy per command; the select one lets an admin read a child's budget row.
alter table public.zad_users enable row level security;
create policy zad_users_select on public.zad_users as permissive for select to public
  using (((select auth.uid()) = id) or exists (select 1 from public.family_members fm_admin
      join public.family_members fm_child on fm_child.family_id = fm_admin.family_id
     where fm_admin.user_id = (select auth.uid()) and fm_admin.role = 'admin'
       and fm_child.user_id = zad_users.id and fm_child.role = 'child'));
create policy zad_users_insert on public.zad_users as permissive for insert to public with check ((select auth.uid()) = id);
create policy zad_users_update on public.zad_users as permissive for update to public using ((select auth.uid()) = id);
create policy zad_users_delete on public.zad_users as permissive for delete to public using ((select auth.uid()) = id);

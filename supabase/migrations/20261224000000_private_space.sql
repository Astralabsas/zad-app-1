-- Items 9 + 57 «حاجتي أنا» (owner, 2026-12-04): a private space per adult, encrypted on the phone with a key the
-- server never gets. A row is an id, its owner and ciphertext; what kind of entry it is sits inside the ciphertext.
--   * Owner-only: no family, admin or head-of-household policy, and no function reads the table.
--   * A child account cannot write (the app does not show it the space at all).
--   * Purge: user_id cascades on auth.users. Export: zad_export_my_data takes every table with a user_id, so the
--     rows leave as ciphertext, readable only with the owner's recovery key.
--   * Written directly, not through zad_commit_intent: the door keeps what it writes in the event book.

create table if not exists public.zad_private_rows (
  id         uuid primary key,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  blob       text not null check (length(blob) between 40 and 20000 and blob ~ '^[A-Za-z0-9+/]+=*$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists zad_private_rows_user on public.zad_private_rows (user_id, created_at, id);

comment on table public.zad_private_rows is
  'Client-side encrypted (XChaCha20-Poly1305). The server cannot read blob. Owner only; never read by functions.';

create or replace function public.zad_private_space_allowed()
returns boolean language sql stable security definer set search_path = public, pg_temp as $fn$
  select auth.uid() is not null
    and not exists (select 1 from public.family_members m where m.user_id = auth.uid() and m.role = 'child');
$fn$;
revoke all on function public.zad_private_space_allowed() from public, anon, authenticated, service_role;
grant execute on function public.zad_private_space_allowed() to authenticated;

alter table public.zad_private_rows enable row level security;
revoke all on public.zad_private_rows from public, anon, authenticated;
grant select, insert, update, delete on public.zad_private_rows to authenticated;

drop policy if exists zad_private_rows_read on public.zad_private_rows;
create policy zad_private_rows_read on public.zad_private_rows
  for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists zad_private_rows_add on public.zad_private_rows;
create policy zad_private_rows_add on public.zad_private_rows
  for insert to authenticated with check (user_id = (select auth.uid()) and public.zad_private_space_allowed());
drop policy if exists zad_private_rows_change on public.zad_private_rows;
create policy zad_private_rows_change on public.zad_private_rows
  for update to authenticated using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and public.zad_private_space_allowed());
drop policy if exists zad_private_rows_remove on public.zad_private_rows;
create policy zad_private_rows_remove on public.zad_private_rows
  for delete to authenticated using (user_id = (select auth.uid()));

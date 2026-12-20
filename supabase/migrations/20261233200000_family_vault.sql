-- 8.9 «خزنة العيلة»: sensitive family documents and the emergency card, encrypted on the phone with a random family
-- key the server never sees. The server holds ciphertext and nonces, and the family key wrapped (Argon2id, on the phone)
-- by a recovery code that is never sent anywhere.
--   * Adults of the family only (role <> 'child'), and only while the switch is on: zad_server_flags 'family_vault',
--     off by default. The same function guards every policy, so a child account reads and writes nothing.
--   * Written directly under RLS, not through zad_commit_intent, like the private space: the door logs what it writes
--     into the event book and nothing here may be read or kept by the server. No function or migration reads these tables.
--   * Purge: both tables go with the family (on delete cascade); no person column (who wrote what is not recorded).
-- Rollback: update public.zad_server_flags set enabled = false where key = 'family_vault'  (the data stays, unreachable);
--   to remove it: drop table public.zad_vault_items, public.zad_vault_keys; drop function public.zad_vault_adult_of(uuid);
--   delete from public.zad_server_flags where key = 'family_vault';

insert into public.zad_server_flags (key, enabled) values ('family_vault', false) on conflict (key) do nothing;

create or replace function public.zad_vault_adult_of(p_family uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $fn$
  select auth.uid() is not null
    and public.zad_flag('family_vault')
    and exists (
      select 1 from public.family_members m
      where m.family_id = p_family and m.user_id = auth.uid() and m.role is distinct from 'child'
    )
    and not exists (select 1 from public.family_members c where c.user_id = auth.uid() and c.role = 'child');
$fn$;
revoke all on function public.zad_vault_adult_of(uuid) from public, anon, authenticated, service_role;
grant execute on function public.zad_vault_adult_of(uuid) to authenticated;

create table if not exists public.zad_vault_keys (
  family_id        uuid primary key references public.family_groups(id) on delete cascade,
  wrapped_key      text not null check (length(wrapped_key) between 40 and 200 and wrapped_key ~ '^[A-Za-z0-9+/]+=*$'),
  wrap_nonce       text not null check (length(wrap_nonce) between 20 and 40 and wrap_nonce ~ '^[A-Za-z0-9+/]+=*$'),
  salt             text not null check (length(salt) between 16 and 64 and salt ~ '^[A-Za-z0-9+/]+=*$'),
  kdf_memory_kb    int not null check (kdf_memory_kb between 8 and 262144),
  kdf_iterations   int not null check (kdf_iterations between 1 and 10),
  kdf_parallelism  int not null check (kdf_parallelism between 1 and 8),
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

create table if not exists public.zad_vault_items (
  id          uuid primary key,
  family_id   uuid not null references public.family_groups(id) on delete cascade,
  ct          text not null check (length(ct) between 24 and 1000000 and ct ~ '^[A-Za-z0-9+/]+=*$'),
  nonce       text not null check (length(nonce) between 20 and 40 and nonce ~ '^[A-Za-z0-9+/]+=*$'),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index if not exists zad_vault_items_family on public.zad_vault_items (family_id, created_at, id);

comment on table public.zad_vault_keys is
  'Family key wrapped on the phone by an Argon2id key from a recovery code. The server cannot unwrap it. Adults only.';
comment on table public.zad_vault_items is
  'Client-side encrypted (XChaCha20-Poly1305, item id as associated data). The server cannot read ct. Adults only.';

alter table public.zad_vault_keys enable row level security;
alter table public.zad_vault_items enable row level security;
revoke all on public.zad_vault_keys, public.zad_vault_items from public, anon, authenticated;
grant select, insert, update on public.zad_vault_keys to authenticated;
grant select, insert, update, delete on public.zad_vault_items to authenticated;

drop policy if exists zad_vault_keys_read on public.zad_vault_keys;
create policy zad_vault_keys_read on public.zad_vault_keys
  for select to authenticated using (public.zad_vault_adult_of(family_id));
drop policy if exists zad_vault_keys_add on public.zad_vault_keys;
create policy zad_vault_keys_add on public.zad_vault_keys
  for insert to authenticated with check (public.zad_vault_adult_of(family_id));
drop policy if exists zad_vault_keys_change on public.zad_vault_keys;
create policy zad_vault_keys_change on public.zad_vault_keys
  for update to authenticated using (public.zad_vault_adult_of(family_id)) with check (public.zad_vault_adult_of(family_id));

drop policy if exists zad_vault_items_read on public.zad_vault_items;
create policy zad_vault_items_read on public.zad_vault_items
  for select to authenticated using (public.zad_vault_adult_of(family_id));
drop policy if exists zad_vault_items_add on public.zad_vault_items;
create policy zad_vault_items_add on public.zad_vault_items
  for insert to authenticated with check (public.zad_vault_adult_of(family_id));
drop policy if exists zad_vault_items_change on public.zad_vault_items;
create policy zad_vault_items_change on public.zad_vault_items
  for update to authenticated using (public.zad_vault_adult_of(family_id)) with check (public.zad_vault_adult_of(family_id));
drop policy if exists zad_vault_items_remove on public.zad_vault_items;
create policy zad_vault_items_remove on public.zad_vault_items
  for delete to authenticated using (public.zad_vault_adult_of(family_id));

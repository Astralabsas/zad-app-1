-- أقل جداول لتجربة 20261203070000. بعد scratch_scaffold.sql.
create table if not exists public.zad_users (id uuid primary key);
alter table public.zad_users add column if not exists last_lat double precision, add column if not exists last_lon double precision,
  add column if not exists last_location_at timestamptz, add column if not exists sleep_bed time, add column if not exists sleep_wake time,
  add column if not exists sleep_nights smallint, add column if not exists sleep_source text, add column if not exists sleep_updated_at timestamptz;
create table if not exists public.family_members (user_id uuid, role text);
alter table public.family_members add column if not exists user_id uuid, add column if not exists role text;
create table if not exists public.zad_household_members (linked_user_id uuid, kind text, archived_at timestamptz);
alter table public.zad_household_members add column if not exists linked_user_id uuid, add column if not exists kind text,
  add column if not exists archived_at timestamptz;
create schema if not exists storage;
create table if not exists storage.objects (bucket_id text, name text);
create or replace function public.zad_is_minor_user(p_who uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select p_who is not null and (
    exists (select 1 from public.family_members where user_id = p_who and role = 'child')
    or exists (select 1 from public.zad_household_members where linked_user_id = p_who and kind = 'child' and archived_at is null));
$$;
-- أ بالغ، ج طفل متخزن مكانه من قبل، وليهم نوافذ نوم.
insert into public.zad_users (id, last_lat, last_lon, last_location_at, sleep_bed, sleep_wake, sleep_source) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 30.0, 31.2, now(), '23:00', '07:00', 'manual'),
  ('aaaaaaaa-0000-0000-0000-00000000000c', 30.0, 31.2, now(), '22:00', '06:00', 'learned');
insert into public.family_members (user_id, role) values ('aaaaaaaa-0000-0000-0000-00000000000c', 'child');

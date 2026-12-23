-- E26d: اللي 20261202070000 محتاجاه فوق scratch_scaffold + family_responsibility_scaffold (+ 20260921130000 للعيلة).
-- zad_family_share_granted / zad_family_adults_together / zad_i_guard بنفس أجسام 20261001130000 و20261128190000.
\set ON_ERROR_STOP on
create table public.zad_inventory (
  id uuid primary key default gen_random_uuid(), user_id uuid, family_id uuid, item_name text not null, category text,
  quantity integer default 1, expiry_date text, low_stock_threshold integer default 2, created_at timestamptz default now());
alter table public.zad_inventory enable row level security;
create policy zad_inventory_select on public.zad_inventory for select
  using ((family_id is null and auth.uid() = user_id) or (family_id is not null and family_id in (select public.get_my_family_ids())));
alter table public.zad_pharmacy_items add column if not exists is_private boolean not null default false;
create table public.zad_pharmacy_doses (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, item_id uuid not null references public.zad_pharmacy_items(id) on delete cascade,
  scheduled_at timestamptz, taken_at timestamptz, status text not null, units numeric not null default 1, created_at timestamptz not null default now());
create table public.zad_transactions (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, amount double precision not null, txn_kind text not null default 'expense',
  category text, created_at timestamptz not null default now());
create table public.zad_family_shares (
  id uuid primary key default gen_random_uuid(), family_id uuid not null, owner_id uuid not null, viewer_id uuid not null,
  scope text not null, status text not null default 'pending');
create function public.zad_family_share_granted(p_viewer uuid, p_owner uuid, p_scope text)
returns boolean language sql stable security definer set search_path = public as $$
  select p_viewer = p_owner or exists (
    select 1 from public.zad_family_shares s
      join public.family_members fo on fo.user_id = s.owner_id and fo.family_id = s.family_id
      join public.family_members fv on fv.user_id = s.viewer_id and fv.family_id = s.family_id
     where s.owner_id = p_owner and s.viewer_id = p_viewer and s.scope = p_scope and s.status = 'granted'); $$;
create function public.zad_family_adults_together(p_owner uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select auth.uid() is not null and p_owner is not null and p_owner <> auth.uid()
     and not public.zad_is_minor_user(auth.uid()) and not public.zad_is_minor_user(p_owner)
     and exists (select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
                  where a.user_id = auth.uid() and b.user_id = p_owner); $$;
create function public.zad_i_guard(p_target uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select auth.uid() is not null and exists (
    select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
     where a.user_id = auth.uid() and a.role = 'admin' and b.user_id = p_target and b.role = 'child'); $$;
-- تكملة 20261202080000: بيت الفرد وسماته (E26a) بنفس أعمدة 20261121160000 و20261128120000.
create table public.zad_household_members (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, display_name text not null, kind text not null,
  linked_user_id uuid, archived_at timestamptz, unique (id, user_id));
create table public.zad_household_traits (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, member_id uuid not null, trait text not null,
  starts_on date not null default current_date, ends_on date, source text not null default 'said');

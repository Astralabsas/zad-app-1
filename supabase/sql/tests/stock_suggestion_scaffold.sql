-- E15: اللي 20261202060000 محتاجه فوق family_responsibility_scaffold.sql: zad_shopping_list زي الحي (family_id ومؤشر الصنف المفتوح الوحيد).
-- Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create table if not exists public.zad_shopping_list (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  family_id uuid,
  item_name text not null,
  quantity integer default 1,
  estimated_price double precision default 0.0,
  is_purchased boolean default false,
  created_at timestamptz default now(),
  priority text not null default 'medium');
create unique index if not exists zad_shopping_list_unique_open_item
  on public.zad_shopping_list (user_id, lower(btrim(item_name))) where is_purchased = false;
alter table public.zad_shopping_list enable row level security;
create policy shop_own on public.zad_shopping_list for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
grant select, insert, update, delete on public.zad_shopping_list to authenticated;

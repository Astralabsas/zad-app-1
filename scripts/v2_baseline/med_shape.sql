-- شكل الجدولين اللي zad_log_pharmacy_dose_atomic الحقيقية محتاجاهم فوق scratch_scaffold.sql. شكل بس، مفيش منطق.
\set ON_ERROR_STOP on
create table public.zad_shopping_list (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, item_name text not null,
  quantity integer not null default 1, is_purchased boolean not null default false, created_at timestamptz default now());
create unique index zad_shopping_list_open on public.zad_shopping_list (user_id, (lower(trim(item_name)))) where is_purchased = false;

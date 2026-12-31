-- Scratch shape for removed_stays_removed_test.sql (runs after the commit_intent_shopping +
-- 20261208000300 + 20261232080000 chain). Scratch DB only — never against live.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create or replace function auth.role() returns text language sql stable as $$
  select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb ->> 'role' $$;
grant execute on function auth.role() to authenticated, anon, service_role;

-- Columns added by 20261232080000 test and live schema
alter table public.zad_shopping_list add column if not exists estimated_price double precision default 0;
alter table public.zad_shopping_list add column if not exists priority text;
alter table public.zad_shopping_list add column if not exists store text;
alter table public.zad_shopping_list add column if not exists predicted_days_left numeric;

create unique index if not exists zad_shopping_list_unique_open_item
  on public.zad_shopping_list (user_id, lower(trim(item_name)))
  where is_purchased = false;

create table if not exists public.family_groups (
  id uuid primary key default gen_random_uuid(),
  name text
);

-- populate_family_inventory trigger matching 20260901010000 / 20261011140000
create or replace function public.populate_family_inventory()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  select m.family_id into new.family_id from public.family_members m where m.user_id = new.user_id limit 1;
  return new;
end;
$$;
drop trigger if exists trigger_populate_family_shopping on public.zad_shopping_list;
create trigger trigger_populate_family_shopping
  before insert or update on public.zad_shopping_list
  for each row execute function public.populate_family_inventory();

-- Latest zad_inventory_name_key (20261101160000)
create or replace function public.zad_inventory_name_key(p_name text)
 returns text
 language sql
 immutable
 parallel safe
 set search_path = pg_catalog
as $function$
  select array_to_string(array(
    select case when w like 'ال%' and length(w) > 2 then substr(w, 3) else w end
      from unnest(regexp_split_to_array(
             regexp_replace(regexp_replace(
               lower(translate(trim(coalesce(p_name, '')), 'أإآةى', 'اااهي')),
               '([0-9])([^0-9[:space:].])', '\1 \2', 'g'),
               '([^0-9[:space:].])([0-9])', '\1 \2', 'g'),
             '\s+')) w
     where w <> ''
  ), ' ');
$function$;

-- Product identity schema + functions (20261011200000)
create schema if not exists private;
create table if not exists public.zad_product_pairs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  family_id uuid references public.family_groups(id) on delete set null,
  a_key text not null,
  b_key text not null,
  verdict text not null check (verdict in ('same', 'different')),
  canonical_name text,
  created_at timestamptz not null default now(),
  check (a_key < b_key),
  check (a_key <> '' and b_key <> ''),
  check ((verdict = 'same') = (canonical_name is not null and btrim(canonical_name) <> '')),
  check (canonical_name is null or char_length(canonical_name) <= 80)
);

create or replace function private.zad_product_canonical_for(p_user uuid, p_name text)
returns text
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_name text := btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g'));
  v_family uuid;
  v_key text;
  v_next text;
  v_changed boolean := false;
begin
  if v_name = '' or p_user is null then
    return p_name;
  end if;
  select m.family_id into v_family from public.family_members m where m.user_id = p_user limit 1;
  if not exists (
    select 1 from public.zad_product_pairs pp
     where pp.verdict = 'same'
       and (pp.user_id = p_user or (v_family is not null and pp.family_id = v_family))
  ) then
    return p_name;
  end if;

  for i in 1..3 loop
    v_key := public.zad_inventory_name_key(v_name);
    v_next := null;
    select pp.canonical_name into v_next
      from public.zad_product_pairs pp
     where pp.verdict = 'same'
       and (pp.user_id = p_user or (v_family is not null and pp.family_id = v_family))
       and (pp.a_key = v_key or pp.b_key = v_key)
       and public.zad_inventory_name_key(pp.canonical_name) <> v_key
     order by pp.created_at desc
     limit 1;
    exit when v_next is null;
    v_name := v_next;
    v_changed := true;
  end loop;

  return case when v_changed then v_name else p_name end;
end;
$$;

create or replace function private.zad_product_canonical_name_trg()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'UPDATE' and new.item_name is not distinct from old.item_name then
    return new;
  end if;
  new.item_name := private.zad_product_canonical_for(new.user_id, new.item_name);
  return new;
end;
$$;
drop trigger if exists zad_product_canonical_name on public.zad_shopping_list;
create trigger zad_product_canonical_name before insert or update of item_name on public.zad_shopping_list
  for each row execute function private.zad_product_canonical_name_trg();

-- zad_trash + capture trigger (20261120200000)
create table if not exists public.zad_trash (
  id           bigint generated always as identity primary key,
  table_name   text not null,
  row_id       uuid,
  user_id      uuid not null,
  row_data     jsonb not null,
  deleted_at   timestamptz not null default now(),
  db_role      text,
  jwt_sub      text,
  request_path text,
  context      text,
  restored_at  timestamptz
);
create or replace function public.zad_trash_capture()
returns trigger
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_old jsonb;
  v_user uuid;
begin
  v_old := to_jsonb(old);
  v_user := nullif(v_old->>'user_id', '')::uuid;
  if v_user is null or not exists (select 1 from auth.users u where u.id = v_user) then
    return old;
  end if;
  insert into public.zad_trash (table_name, row_id, user_id, row_data, db_role, jwt_sub, request_path, context)
  values (
    tg_table_name,
    nullif(v_old->>'id', '')::uuid,
    v_user,
    v_old,
    coalesce(nullif(current_setting('role', true), 'none'), session_user),
    auth.uid()::text,
    nullif(current_setting('request.path', true), ''),
    nullif(current_setting('zad.delete_context', true), '')
  );
  return old;
end;
$fn$;
drop trigger if exists zad_shopping_list_trash on public.zad_shopping_list;
create trigger zad_shopping_list_trash after delete on public.zad_shopping_list
  for each row execute function public.zad_trash_capture();

-- Observations
create table if not exists public.zad_inventory_observations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  item_name text not null,
  qty numeric not null check (qty >= 0),
  observed_at timestamptz not null default now(),
  source text not null,
  created_at timestamptz not null default now()
);

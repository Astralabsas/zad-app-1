-- A purchase opens exactly what was paid for (item 58a). On a scratch database,
-- on top of scratch_scaffold.sql, companion_scaffold.sql, 20261012030000 and
-- 20261220000000. One fresh account per product.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create or replace function pg_temp.who(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims',
    case when p is null then '{}' else json_build_object('sub', p, 'role', 'authenticated')::text end, false)::void $$;

create or replace function pg_temp.account() returns uuid language plpgsql as $$
declare u uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (u);
  insert into public.zad_users (id, country) values (u, 'EG');
  perform pg_temp.who(u);
  perform public.zad_companion_status();
  perform pg_temp.who(null);
  return u;
end $$;

-- What the account owns beyond the free items.
create or replace function pg_temp.paid(u uuid) returns text[] language sql as $$
  select coalesce(array_agg(o.item_id order by o.item_id), '{}')
    from public.zad_companion_owned o join public.zad_companion_items i on i.id = o.item_id
   where o.user_id = u and i.unlock <> 'free' $$;

-- 1. Every single item: that item and nothing else, even after the next status read.
do $$
declare i record; u uuid; r jsonb; v_seeds int;
begin
  for i in select id, play_product from public.zad_companion_items where play_product is not null loop
    u := pg_temp.account();
    r := public.zad_companion_grant_purchase(u, i.play_product, 'GPA.item.' || i.id);
    perform public.zad_companion_grant_purchase(u, i.play_product, 'GPA.item.' || i.id);
    perform pg_temp.who(u);
    perform public.zad_companion_status();
    perform pg_temp.who(null);
    select seeds into v_seeds from public.zad_companion where user_id = u;
    if (r->>'ok') <> 'true' or pg_temp.paid(u) <> array[i.id] or v_seeds <> 0 then
      raise exception '% opened %, seeds %, answer %', i.play_product, pg_temp.paid(u), v_seeds, r;
    end if;
  end loop;
end $$;

-- 2. «كل الشخصيات»: every character, no outfit, no background.
do $$
declare u uuid := pg_temp.account(); expected text[];
begin
  select array_agg(id order by id) into expected
    from public.zad_companion_items where kind = 'persona' and unlock <> 'free';
  perform public.zad_companion_grant_purchase(u, 'zad_pet_all', 'GPA.all');
  if pg_temp.paid(u) <> expected then raise exception 'zad_pet_all opened %', pg_temp.paid(u); end if;
end $$;

-- 3. A seed pack: its seeds, once, and no item.
do $$
declare n int; u uuid; v_seeds int;
begin
  foreach n in array array[500, 2000, 6000] loop
    u := pg_temp.account();
    perform public.zad_companion_grant_purchase(u, 'zad_pet_seeds_' || n, 'GPA.seeds.' || n);
    perform public.zad_companion_grant_purchase(u, 'zad_pet_seeds_' || n, 'GPA.seeds.' || n);
    select seeds into v_seeds from public.zad_companion where user_id = u;
    if v_seeds <> n or pg_temp.paid(u) <> '{}' then
      raise exception 'pack %: seeds %, items %', n, v_seeds, pg_temp.paid(u);
    end if;
  end loop;
end $$;

-- 4. One order, one product: the same order cannot open anything else.
do $$
declare u uuid := pg_temp.account(); p text; r jsonb; v_seeds int;
begin
  perform public.zad_companion_grant_purchase(u, 'zad_pet_bg_night', 'GPA.one');
  foreach p in array array['zad_pet_sunglasses', 'zad_pet_all', 'zad_pet_seeds_6000'] loop
    r := public.zad_companion_grant_purchase(u, p, 'GPA.one');
    if (r->>'reason') is distinct from 'order_product_mismatch' then
      raise exception 'order reused for %: %', p, r;
    end if;
  end loop;
  select seeds into v_seeds from public.zad_companion where user_id = u;
  if pg_temp.paid(u) <> array['night'] or v_seeds <> 0 then
    raise exception 'after reuse: %, seeds %', pg_temp.paid(u), v_seeds;
  end if;
end $$;

-- 5. A purchase made before 20261220000000 (no product on its row) still retries.
do $$
declare u uuid := pg_temp.account(); r jsonb;
begin
  perform public.zad_companion_grant_purchase(u, 'zad_pet_shemagh', 'GPA.old');
  update public.zad_companion_ledger set product = null where ref = 'GPA.old';
  r := public.zad_companion_grant_purchase(u, 'zad_pet_shemagh', 'GPA.old');
  if (r->>'ok') <> 'true' or pg_temp.paid(u) <> array['shemagh'] then raise exception 'old order: %', r; end if;
end $$;

-- 6. A paid plan gives its one gift character, nothing else.
do $$
declare u uuid := pg_temp.account();
begin
  insert into public.zad_entitlements (user_id, tier, tier_expires_at) values (u, 'plus', now() + interval '30 days');
  perform pg_temp.who(u);
  perform public.zad_companion_status();
  perform pg_temp.who(null);
  if pg_temp.paid(u) <> array['toota'] then raise exception 'a plan opened %', pg_temp.paid(u); end if;
end $$;

do $$ begin raise notice 'companion purchases: all checks passed'; end $$;

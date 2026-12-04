-- zad_inventory_name_key and zad_inventory_unit_key, word for word from 20261101160000 (that migration also
-- merges production rows, so a scratch chain takes the two functions only). Scratch only.

\set ON_ERROR_STOP on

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

create or replace function public.zad_inventory_unit_key(p_unit text)
 returns text
 language sql
 immutable
 parallel safe
 set search_path = pg_catalog
as $function$
  select case
    when u in ('', 'ea', 'pc', 'pcs', 'piece', 'قطعة', 'قطعه', 'حبة', 'حبه', 'عدد') then 'piece'
    when u in ('كجم', 'كيلو', 'كيلوجرام', 'كيلوغرام', 'كغ', 'kg') then 'kg'
    when u in ('لتر', 'l', 'liter', 'litre') then 'l'
    else u
  end
  from (select lower(trim(coalesce(p_unit, ''))) as u) s;
$function$;


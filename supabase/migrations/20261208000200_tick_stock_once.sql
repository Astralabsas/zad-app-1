-- One purchase = one stock entry (owner rule). Ticking a shopping line «bought» puts it in the pantry;
-- the receipt photographed afterwards added the same goods again. The tick now stamps the line
-- (stocked_at), and the purchase door, finding such a line for a receipt line, closes it without
-- adding stock. The stamp is used once, lasts three days, and goes with an untick.

alter table public.zad_shopping_list add column if not exists stocked_at timestamptz;

create or replace function private.zad_shopping_unstock() returns trigger
language plpgsql set search_path = '' as $fn$
begin
  if new.is_purchased is not true then
    new.stocked_at := null;
  end if;
  return new;
end $fn$;
revoke all on function private.zad_shopping_unstock() from public, anon, authenticated;
drop trigger if exists zad_shopping_unstock on public.zad_shopping_list;
create trigger zad_shopping_unstock before insert or update on public.zad_shopping_list
  for each row execute function private.zad_shopping_unstock();

-- The purchase door: a pantry line whose goods a tick already stocked adds nothing.
do $migrate$
declare
  v_def text;
  v_from constant text := 'select i.id, i.user_id, i.item_name, i.quantity into v_row';
  v_to constant text := '-- One open shopping-list line for it';
begin
  select pg_get_functiondef('private.zad_record_purchase_impl(uuid, jsonb)'::regprocedure) into v_def;
  if (length(v_def) - length(replace(v_def, v_from, ''))) / length(v_from) <> 1
     or (length(v_def) - length(replace(v_def, v_to, ''))) / length(v_to) <> 1 then
    raise exception 'tick stock once (purchase): anchors not found exactly once';
  end if;
  v_def := replace(v_def, v_from,
    $new$v_shop := null;
      update public.zad_shopping_list set stocked_at = null
       where id = (
         select s.id from public.zad_shopping_list s
          where (s.user_id = p_user or (v_family is not null and s.family_id = v_family))
            and s.is_purchased and s.stocked_at > now() - interval '3 days'
            and (public.zad_inventory_name_key(s.item_name) in (v_key, public.zad_inventory_name_key(v_printed))
                 or private.zad_name_words(public.zad_inventory_name_key(s.item_name)) = v_words)
          order by (s.user_id = p_user) desc, s.stocked_at desc
          limit 1
          for update)
       returning id into v_shop;
      if v_shop is not null then
        v_ticked := v_ticked + 1;
      else
      $new$ || v_from);
  v_def := replace(v_def, v_to, 'end if;
      ' || v_to);
  execute v_def;
end
$migrate$;

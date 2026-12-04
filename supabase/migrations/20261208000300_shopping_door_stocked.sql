-- Second half of 20261208000200: the bot's tick (complete_shopping_item) restocks the pantry like the
-- app's, and says so through the door so the receipt that follows adds nothing.

alter table public.zad_shopping_list add column if not exists stocked_at timestamptz;

-- The door: shopping.completed {item_id, stocked?} — stocked = the caller put it in the pantry too.
do $migrate$
declare
  v_def text;
  v_old constant text := 'set is_purchased = true where id = v_row.id;';
begin
  select pg_get_functiondef(p.oid) into v_def
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'zad_intent_shopping';
  if v_def is null or (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'tick stock once (door): expected exactly 1 match of «%»', v_old;
  end if;
  execute replace(v_def, v_old,
    'set is_purchased = true, stocked_at = case when v_payload ->> ''stocked'' = ''true'' then now() end where id = v_row.id;');
end
$migrate$;

-- What 20261129160000_pantry_purchase_signals.sql reads beyond the pantry scaffolds: the shopping list, as live.
create table public.zad_shopping_list (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  item_name text not null,
  is_purchased boolean default false);

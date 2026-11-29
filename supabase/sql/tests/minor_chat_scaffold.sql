-- Stand-ins for the helpers the chat guard calls (defined in migrations that need far more of the schema).
create or replace function public.zad_family_ledger_open() returns boolean language sql stable as $$ select false $$;
create or replace function public.zad_family_poll_shape_ok(p text) returns boolean language sql stable as $$ select true $$;

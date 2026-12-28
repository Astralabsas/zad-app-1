-- Stand-in for what 20261228000000 reads and scratch_scaffold.sql does not have. Scratch only, never against live.
create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select coalesce(p_country, 'UTC') $$;

-- Stand-in for zad_crowd_allowed (crowd_exclusions) so 20261232150000_decision_outcomes applies on the scratch database.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
create function public.zad_crowd_allowed(p_who uuid) returns boolean language sql as $$ select true $$;

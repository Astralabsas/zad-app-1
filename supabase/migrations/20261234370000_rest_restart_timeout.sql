-- REST was down for ten hours on 2/1/2027 while the database itself still answered. PostgREST restarted at 03:15 UTC on a
-- swapping 406 MB server, and 251 times in a row its schema cache load was cancelled by the authenticator role's 8 s
-- statement timeout (so were its role-settings and version queries). It never loaded, so every app and bot call got 503.
--
-- Only PostgREST's own queries (schema cache, role settings, config, version) run as authenticator itself; client calls
-- switch to anon, authenticated or service_role first. A longer limit on authenticator lets REST come back from a slow
-- restart without changing any client call:
-- - anon (3 s) and authenticated (8 s) keep their own limits.
-- - service_role had no limit of its own and inherited authenticator's 8 s. It now has that 8 s itself, so server calls
--   behave exactly as before.
--
-- Way back: alter role authenticator set statement_timeout = '8s'; alter role service_role reset statement_timeout;
--           notify pgrst, 'reload config';

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    alter role service_role set statement_timeout = '8s';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticator') then
    alter role authenticator set statement_timeout = '60s';
  end if;
end;
$$;
notify pgrst, 'reload config';

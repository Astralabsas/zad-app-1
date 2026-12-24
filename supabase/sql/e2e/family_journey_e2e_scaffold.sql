-- After the runner's SQL chain: what PostgREST and the bot need that no earlier scaffold declares.
\set ON_ERROR_STOP on
do $$ begin create role authenticator noinherit login password 'pg'; exception when duplicate_object then null; end $$;
grant anon, authenticated, service_role to authenticator;
grant usage on schema public, auth, private to service_role;
grant usage on schema auth to authenticated;
grant select on auth.users to service_role;

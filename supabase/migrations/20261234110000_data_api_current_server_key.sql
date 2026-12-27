-- Our servers call the data API with short-lived tokens (the gateway makes one from the project's secret key on every
-- call). A service_role token that lives for years is an old-style key, and the data API stops taking it. The app's own
-- key is not touched, in old and new versions.
-- Way back: alter role authenticator reset pgrst.db_pre_request; notify pgrst, 'reload config';

create or replace function public.zad_check_api_key() returns void
language plpgsql stable
set search_path = ''
as $$
declare
  claims jsonb := nullif(current_setting('request.jwt.claims', true), '')::jsonb;
begin
  if claims ->> 'role' = 'service_role'
     and (claims ->> 'exp')::numeric - (claims ->> 'iat')::numeric > 30 * 86400 then
    -- PostgREST answers with the number after PT.
    raise sqlstate 'PT401' using message = 'This kind of API key is retired.';
  end if;
end;
$$;

-- PostgREST runs it as the caller's own role, before the request.
revoke all on function public.zad_check_api_key() from public;
grant execute on function public.zad_check_api_key() to anon, authenticated, service_role;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticator') then
    alter role authenticator set pgrst.db_pre_request = 'public.zad_check_api_key';
  end if;
end;
$$;
notify pgrst, 'reload config';

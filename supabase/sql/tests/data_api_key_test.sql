-- The data API refuses old-style server keys and nobody else (20261234110000).
\set ON_ERROR_STOP on

create or replace function pg_temp.asks(p_role text, p_claims text) returns text language plpgsql as $$
begin
  perform set_config('request.jwt.claims', coalesce(p_claims, ''), true);
  execute format('set local role %I', p_role);
  perform public.zad_check_api_key();
  reset role;
  return 'in';
exception when others then
  reset role;
  return sqlstate;
end;
$$;

do $$
begin
  assert pg_temp.asks('service_role', '{"role":"service_role","iat":1700000000,"exp":2015000000}') = 'PT401', 'a server key that lives for years is refused';
  assert pg_temp.asks('service_role', '{"role":"service_role","iat":1700000000,"exp":1700000300}') = 'in', 'a short-lived server token works';
  assert pg_temp.asks('service_role', '{"role":"service_role"}') = 'in', 'a server token without dates works';
  assert pg_temp.asks('anon', '{"role":"anon","iat":1700000000,"exp":2015000000}') = 'in', 'installed apps before sign-in work';
  assert pg_temp.asks('authenticated', '{"role":"authenticated","sub":"00000000-0000-0000-0000-000000000001","iat":1700000000,"exp":1700003600}') = 'in', 'signed-in customers work';
  assert pg_temp.asks('anon', null) = 'in', 'no token at all is not an error';
end;
$$;

select 'data_api_key: all checks passed' as result;

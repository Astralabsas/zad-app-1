#!/usr/bin/env bash
# The family problem on the whole production schema. Local only: PGHOST/PGPORT/PGUSER + POSTGREST_BIN. Never the live project.
#   E2E_TEMPLATE=zad_replica reuses a schema built before (replica/build.sh, about 30 s). $1 = the story (default: the fridge).
set -euo pipefail
cd "$(dirname "$0")/../../.."
DB=${E2E_DB:-t_e2e_family_problem}; PORT=${E2E_PORT:-3904}; TEMPLATE=${E2E_TEMPLATE:-}
SECRET=e2e-local-secret-at-least-32-characters-long; LOG=$(mktemp)
if [ -z "$TEMPLATE" ]; then TEMPLATE=zad_replica; bash supabase/sql/e2e/replica/build.sh $TEMPLATE; fi
dropdb --if-exists "$DB" 2> /dev/null; createdb -T "$TEMPLATE" "$DB"
psql -d "$DB" -q -v ON_ERROR_STOP=1 > /dev/null <<'SQL'
grant anon, authenticated, service_role to authenticator;
alter role authenticator login password 'pg';
create function public.e2e_users(p uuid[]) returns void language sql security definer set search_path = public as $$
  insert into auth.users (id) select unnest(p) on conflict do nothing;
$$;
revoke all on function public.e2e_users(uuid[]) from public, anon, authenticated;
grant execute on function public.e2e_users(uuid[]) to service_role;
SQL
PGRST_DB_URI="postgres://authenticator:pg@127.0.0.1:${PGPORT:-5432}/$DB" PGRST_DB_SCHEMAS=public PGRST_DB_ANON_ROLE=anon \
  PGRST_JWT_SECRET="$SECRET" PGRST_SERVER_PORT=$PORT "$POSTGREST_BIN" > "$LOG" 2>&1 &
SERVER=$!; trap 'kill $SERVER' EXIT
ready=0; for _ in $(seq 40); do curl -sf localhost:$PORT/ > /dev/null && { ready=1; break; }; sleep 0.5; done
[ "$ready" = 1 ] || { echo "PostgREST never came up"; tail -5 "$LOG"; exit 1; }
KEY=$(deno eval --quiet "
  const k = await crypto.subtle.importKey('raw', new TextEncoder().encode('$SECRET'), {name:'HMAC',hash:'SHA-256'}, false, ['sign']);
  const b = (u) => btoa(String.fromCharCode(...u)).replace(/=+\$/,'').replace(/\+/g,'-').replace(/\//g,'_');
  const j = (o) => b(new TextEncoder().encode(JSON.stringify(o)));
  const body = j({alg:'HS256',typ:'JWT'}) + '.' + j({role:'service_role'});
  console.log(body + '.' + b(new Uint8Array(await crypto.subtle.sign('HMAC', k, new TextEncoder().encode(body)))));")
# Last line must be: e2e: all checks passed
E2E_URL=http://localhost:$PORT E2E_KEY=$KEY E2E_SECRET=$SECRET deno run --allow-all --no-check \
  --no-config "supabase/sql/e2e/${1:-family_problem_e2e}.ts"

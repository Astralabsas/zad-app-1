#!/usr/bin/env bash
# Family journey e2e: real brain and bot code on a real Postgres + PostgREST. Never the live project.
# CI: PG_CONTAINER (default zadpg) with docker. Local: PGHOST/PGPORT + POSTGREST_BIN, no docker.
set -euo pipefail
cd "$(dirname "$0")/../../.."
DB=${E2E_DB:-t_e2e_family_journey}; PORT=${E2E_PORT:-3903}; REST=${E2E_REST:-zad-e2e-journey-rest}
SECRET=e2e-local-secret-at-least-32-characters-long
LOG=$(mktemp)
if [ -n "${POSTGREST_BIN:-}" ]; then
  run_psql() { psql -U postgres -d "$DB" -q "$@"; }
  dropdb -U postgres --if-exists "$DB"; createdb -U postgres "$DB"
else
  PG=${PG_CONTAINER:-zadpg}
  run_psql() { docker exec -i "$PG" psql -U postgres -d "$DB" -q "$@"; }
  docker exec "$PG" dropdb -U postgres --if-exists "$DB"; docker exec "$PG" createdb -U postgres "$DB"
fi
strict() { run_psql -v ON_ERROR_STOP=1 < "$1" > /dev/null || { echo "failed: $1"; exit 1; }; }
# The purchase and view scaffold chains each declare a few of the same tables: only that error is tolerated,
# and the journey scaffold adds whatever the first declaration lacks.
overlap() {
  sed '/ON_ERROR_STOP/d' "$1" | run_psql > /dev/null 2> "$LOG"
  if grep ERROR "$LOG" | grep -v 'already exists'; then echo "failed: $1"; exit 1; fi
}
T=supabase/sql/tests; M=supabase/migrations
strict $T/scratch_scaffold.sql
echo "alter table public.zad_users add column country text, add column travel_country text, add column travel_since timestamptz, add column sleep_bed time, add column sleep_wake time;" | run_psql -v ON_ERROR_STOP=1
overlap $T/purchase_door_scaffold.sql
# Real tables for the chat side, before purchase_lines_only_scaffold declares a cut-down telegram_pending_writes.
echo "create table public.zad_brain_runs (id uuid primary key default gen_random_uuid());" | run_psql -v ON_ERROR_STOP=1
for f in 20260730150000_telegram_bindings 20260731120000_telegram_pending_writes 20260809180000_agent_actions_undo \
         20260816220000_telegram_pending_tools 20260901220000_agent_actions_voice_source 20260907090000_chat_turns \
         20261001210000_telegram_country_asked 20261010200000_telegram_receipt_keeps_how_it_was_paid \
         20261011170000_telegram_receipt_keeps_the_shop; do strict $M/$f.sql; done
strict $T/purchase_lines_only_scaffold.sql
for f in 20261019180000_purchase_door 20261019200000_purchase_door_bank_wallet 20261019220000_purchase_lines_only; do strict $M/$f.sql; done
strict $T/quantity_triggers_scaffold.sql; strict $M/20261020110000_quantity_fractions.sql; strict $M/20261102060000_bank_twin_merge.sql
strict $T/inventory_keys_scaffold.sql
for f in 20261104170000_purchase_stock_by_product 20261205300000_purchase_unit_key 20261208000200_tick_stock_once; do strict $M/$f.sql; done
overlap $T/pharmacy_radar_scaffold.sql; strict $M/20261223000000_pharmacy_radar.sql
overlap $T/one_purchase_story_scaffold.sql
for f in 20261121160000_events_ledger 20261121180000_commit_intent 20261121200000_commit_intent_merge \
         20261121220000_commit_intent_domains 20261121230000_commit_intent_shopping 20261122000000_commit_intent_pharmacy \
         20261122010000_commit_intent_money; do strict $M/$f.sql; done
strict $T/commit_intent_budgets_scaffold.sql
for f in 20261122020000_commit_intent_money_budgets 20261122030000_commit_intent_every_domain 20261233930000_one_purchase_every_place; do strict $M/$f.sql; done
for f in view_rpcs_scaffold visibility_matrix_scaffold pantry_view_scaffold; do overlap $T/$f.sql; done
for f in 20261001130000_family_shares_by_consent 20261127140000_view_rpcs 20261127150000_view_family_meds \
         20261128190000_visibility_matrix 20261129120000_pantry_pharmacy_views 20261202070000_family_stock_and_remote_member \
         20261233800000_remote_member_round_numeric 20261128120000_household_traits; do strict $M/$f.sql; done
strict supabase/sql/e2e/family_journey_e2e_scaffold.sql
if [ -n "${POSTGREST_BIN:-}" ]; then
  PGRST_DB_URI="postgres://authenticator:pg@127.0.0.1:${PGPORT:-5432}/$DB" PGRST_DB_SCHEMAS=public PGRST_DB_ANON_ROLE=anon \
    PGRST_JWT_SECRET="$SECRET" PGRST_SERVER_PORT=$PORT "$POSTGREST_BIN" > "$LOG" 2>&1 &
  SERVER=$!; trap 'kill $SERVER' EXIT
else
  docker rm -f $REST > /dev/null 2>&1 || true
  docker run -d --name $REST -p $PORT:3000 \
    -e PGRST_DB_URI="postgres://authenticator:pg@$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$PG"):5432/$DB" \
    -e PGRST_DB_SCHEMAS=public -e PGRST_DB_ANON_ROLE=anon -e PGRST_JWT_SECRET="$SECRET" postgrest/postgrest:v12.2.3 > /dev/null
  trap 'docker rm -f $REST > /dev/null' EXIT
fi
ready=0; for _ in $(seq 40); do curl -sf localhost:$PORT/ > /dev/null && { ready=1; break; }; sleep 0.5; done
[ "$ready" = 1 ] || { echo "PostgREST never came up"; if [ -n "${POSTGREST_BIN:-}" ]; then tail -5 "$LOG"; else docker logs $REST | tail -5; fi; exit 1; }
KEY=$(deno eval --quiet "
  const k = await crypto.subtle.importKey('raw', new TextEncoder().encode('$SECRET'), {name:'HMAC',hash:'SHA-256'}, false, ['sign']);
  const b = (u) => btoa(String.fromCharCode(...u)).replace(/=+\$/,'').replace(/\+/g,'-').replace(/\//g,'_');
  const j = (o) => b(new TextEncoder().encode(JSON.stringify(o)));
  const body = j({alg:'HS256',typ:'JWT'}) + '.' + j({role:'service_role'});
  console.log(body + '.' + b(new Uint8Array(await crypto.subtle.sign('HMAC', k, new TextEncoder().encode(body)))));")
# Last line must be: e2e: all checks passed
E2E_URL=http://localhost:$PORT E2E_KEY=$KEY E2E_SECRET=$SECRET deno run --allow-all --no-check \
  --no-config supabase/sql/e2e/family_journey_e2e.ts

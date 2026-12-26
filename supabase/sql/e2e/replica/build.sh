#!/usr/bin/env bash
# The whole production schema on a local Postgres 16/17, from the repo's own migrations. No customer data, no docker.
#   PGHOST=127.0.0.1 PGPORT=5544 PGUSER=postgres bash supabase/sql/e2e/replica/build.sh zad_replica
# About 35 s. `createdb -T zad_replica my_test` then gives a fresh copy in a second. Needs the pgvector package; pg_cron,
# pg_net, pgmq, vault, auth, storage and realtime are stand-ins (scaffold.sql). Checked on 2026-12-26 against production:
# 280 of 280 tables, 832 of 836 functions, 2156 of 2158 columns.
set -euo pipefail
cd "$(dirname "$0")/../../../.."
DB=${1:-zad_replica}; HERE=supabase/sql/e2e/replica; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
dropdb --if-exists "$DB" 2> /dev/null; createdb "$DB"
psql -d "$DB" -v DBNAME="$DB" -v ON_ERROR_STOP=1 -q -f $HERE/scaffold.sql 2> /dev/null
psql -d "$DB" -v ON_ERROR_STOP=1 -q -f $HERE/base.sql
# These three hold live rows, a live-only assertion or a table that never existed here: everything else in them is applied.
KNOWN="20260814195001_create_dashboard_admins_table 20260831120000_lock_security_definer_and_policyless_tables 20260921150000_family_money_through_the_server"
bad=0
for f in supabase/migrations/*.sql; do
  sed -E 's/^\s*create extension (if not exists )?(")?(pg_cron|pg_net|pgmq|pgcrypto|uuid-ossp|pg_trgm|vector|unaccent)[^;]*;/-- stub/I; s/ index concurrently / index /Ig' "$f" > "$T/m.sql"
  psql -d "$DB" -1 -v ON_ERROR_STOP=1 -q -o /dev/null -f "$T/m.sql" 2> "$T/err" && continue
  name=$(basename "$f" .sql)
  if [[ " $KNOWN " != *" $name "* ]]; then bad=1; echo "failed: $name: $(grep -m1 ERROR "$T/err" | cut -c1-200)"; fi
  psql -d "$DB" -q -o /dev/null -f "$T/m.sql" 2> /dev/null || true
done
[ "$bad" = 0 ] && echo "replica: ready"
exit $bad

#!/usr/bin/env bash
# خط الأساس لـv2: Postgres محلي مؤقت + ساعة مزيفة + الكود الحقيقي. من غير شبكة موديلات ولا داتابيز حية.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
deno="${DENO:-$(command -v deno || echo "$HOME/.deno/bin/deno")}"
PG_BIN="${PG_BIN:-/usr/lib/postgresql/16/bin}"
if [ ! -x "$PG_BIN/initdb" ] || [ ! -e "${FAKETIME_LIB:-/usr/lib/x86_64-linux-gnu/faketime/libfaketime.so.1}" ]; then
  echo "missing tools: sudo apt-get install -y --no-install-recommends postgresql faketime" >&2
  exit 2
fi
export PG_BIN
cd "$root"
exec "$deno" run --no-lock -A scripts/v2_baseline/run.ts

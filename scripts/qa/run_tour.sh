#!/usr/bin/env bash
# One command for the owner: runs the cloud emulator tour (screens + real-account
# backend walk + button walk), waits for it, downloads the reports and prints the
# broken buttons. Needs `gh` signed in with an account that can run Actions
# (`gh auth login`); the codespace's own token cannot.
# Usage: scripts/qa/run_tour.sh [branch]   (default: main)
set -euo pipefail
ref="${1:-main}"
wf=emulator-visual-check.yml
out="zad_flutter/build/tour-$(date +%Y%m%d-%H%M)"

since=$(date -u +%Y-%m-%dT%H:%M:%SZ)
gh workflow run "$wf" --ref "$ref"
echo "started on $ref; finding the run…"
id=""
for _ in $(seq 1 30); do
  id=$(gh run list --workflow "$wf" --branch "$ref" -L 5 --json databaseId,createdAt \
    --jq "[.[] | select(.createdAt >= \"$since\")][0].databaseId // empty")
  [ -n "$id" ] && break
  sleep 5
done
[ -n "$id" ] || { echo "run not found"; exit 1; }
echo "run $id — about 40-60 min. Watching…"
gh run watch "$id" --interval 60 --exit-status || echo "run ended with a failure; downloading what exists"

mkdir -p "$out"
for a in backend-check diagnostics screenshots; do
  gh run download "$id" -n "$a" -D "$out/$a" 2>/dev/null || echo "no artifact: $a"
done
echo
echo "== reports in $out =="
summary=$(find "$out" -name summary.md | head -1)
[ -n "$summary" ] && cat "$summary"
buttons=$(find "$out" -name buttons.txt | head -1)
if [ -n "$buttons" ]; then
  echo
  echo "== not OK buttons =="
  grep -av '^ZADBUTTON|\(OK\|TOTAL\)|' "$buttons" | cut -d'|' -f2- | sort | head -200 || true
fi

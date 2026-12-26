#!/bin/bash
# ينسخ كليبات Google Flow من veo/ep4/flow_clips/ لمجلد المشروع ويعيد تجهيز التقطيع والرندر
set -euo pipefail
BASE="/workspaces/zad-app-1/veo/ep4"
FLOW="$BASE/flow_clips"
MV="$BASE/project/public/mv"
mkdir -p "$MV"

count=0
shopt -s nullglob
for f in "$FLOW"/*.mp4 "$FLOW"/*.MP4 "$FLOW"/*.mov; do
  name="$(basename "${f%.*}").mp4"
  cp -f "$f" "$MV/$name"
  echo "Synced Flow clip -> $MV/$name"
  count=$((count+1))
done

if [ "$count" -eq 0 ]; then
  echo "No clips found in $FLOW yet. Drop your Google Flow .mp4 files there (e.g. e4_payday.mp4) and re-run."
else
  echo "Total synced: $count Google Flow clips."
  cd "$BASE/project"
  python3 tools/build_ep4_timeline.py
  echo "Timeline updated! Now run: bash tools/render_ep4.sh"
fi

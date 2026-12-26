#!/bin/bash
# نزّل أي صورة خلصت من رندر الحلقة ٤ على GitHub Actions، واعملها خريطة عمق وحدّث المونتاج.
# الاستعمال: bash promo-shorts/salary/tools/pull_ep4.sh [run_id]
set -e
RUN_ID=${1:-52015702568}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=/tmp/ep4_frames_pull
PY=${PY:-/home/antigravity/.local/venv-video/bin/python}
mkdir -p "$TMP/in" "$TMP/dl"
NEW=""

for f in $(gh run view "$RUN_ID" --json jobs --jq '.jobs[]|select(.name!="plan" and .conclusion=="success")|.name' | grep -oE 'e4_[a-z]+'); do
  [ -s "$ROOT/public/ph/$f.jpg" ] && continue
  rm -rf "$TMP/dl/$f"
  gh run download "$RUN_ID" -n "frame-$f" -D "$TMP/dl/$f"
  cp "$TMP/dl/$f/$f.png" "$TMP/in/$f.png"
  NEW="$NEW $f"
done

if [ -n "$NEW" ]; then
  "$PY" "$ROOT/tools/depth.py" "$TMP/in" "$ROOT/public/ph" $NEW
  EP=ep4 "$PY" "$ROOT/tools/edit.py"
  EP=ep4 "$PY" "$ROOT/tools/camera.py" ffmpeg
  echo "تم التحديث بـ:$NEW"
else
  echo "لا توجد صور جديدة جاهزة بعد في run $RUN_ID"
fi

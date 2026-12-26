#!/bin/bash
# رندر سريع للمعاينة (540x960، أسرع 4 مرات ~4 دقايق بدل 28 دقيقة)
set -euo pipefail
PROJ="/workspaces/zad-app-1/veo/ep4/project"
OUT="/workspaces/zad-app-1/veo/ep4/hekayat-bayt-04-fast.mp4"
TMP="/tmp/ep4_render_fast"
mkdir -p "$TMP"
cd "$PROJ"

CHROME="/home/codespace/.cache/puppeteer/chrome/linux-153.0.8010.36/chrome-linux64/chrome"
export HOME="/tmp/chrome-home"
export XDG_CONFIG_HOME="/tmp/chrome-home"
export XDG_CACHE_HOME="/tmp/chrome-home"
mkdir -p "$HOME"

python3 tools/build_ep4_timeline.py
npx remotion bundle src/ep4/index.jsx --out-dir="$TMP/bundle" --public-dir="$PROJ/public" --log=error
npx remotion render "$TMP/bundle" ep4 "$OUT" \
  --browser-executable="$CHROME" \
  --gl=swangle \
  --scale=0.5 \
  --concurrency=4 \
  --crf=24 \
  --audio-bitrate=128k \
  --log=error

ls -lh "$OUT"
echo "FAST PREVIEW DONE -> $OUT"

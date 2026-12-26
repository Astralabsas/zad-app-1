#!/bin/bash
# يرندر 10 لقطات مفتاحية (Stills) من كل مشهد في الحلقة ٤ للفحص البصري السريع قبل الرندر الكامل
set -euo pipefail
PROJ="/workspaces/zad-app-1/veo/ep4/project"
OUT="/workspaces/zad-app-1/veo/ep4/preview_stills"
TMP="/tmp/ep4_render"
mkdir -p "$OUT" "$TMP"
cd "$PROJ"

CHROME="/home/codespace/.cache/puppeteer/chrome/linux-153.0.8010.36/chrome-linux64/chrome"
export HOME="/tmp/chrome-home"
export XDG_CONFIG_HOME="/tmp/chrome-home"
export XDG_CACHE_HOME="/tmp/chrome-home"
mkdir -p "$HOME"

python3 tools/build_ep4_timeline.py
npx remotion bundle src/ep4/index.jsx --out-dir="$TMP/bundle" --public-dir="$PROJ/public" --log=error

# احسب فريمات وسط كل مشهد تلقائياً من vo.json و edit.json
python3 - <<'PY' > "$TMP/stills.txt"
import json
vo = json.load(open("src/ep4/vo.json", encoding="utf-8"))
ed = json.load(open("src/ep4/edit.json", encoding="utf-8"))
cur = 0.0
pts = []
for x in vo:
    d = x["dur"] + ed["tail"].get(x["id"], ed["gap"])
    if x["id"] == "hook":
        pts.append(("01_hook_payday", round((cur + 1.0) * 30)))
        pts.append(("02_hook_shock", round((cur + d * 0.55) * 30)))
        pts.append(("03_sting", round((cur + d + 1.2) * 30)))
        cur += d + 1.9
        continue
    if x["id"] == "who":
        pts.append(("04_who_bills", round((cur + d * 0.25) * 30)))
    elif x["id"] == "twist":
        pts.append(("05_twist_gran", round((cur + d * 0.65) * 30)))
    elif x["id"] == "more":
        pts.append(("06_more_drain", round((cur + d * 0.72) * 30)))
    elif x["id"] == "waste":
        pts.append(("07_waste_sama", round((cur + d * 0.35) * 30)))
        pts.append(("08_waste_gauge", round((cur + d * 0.80) * 30)))
    elif x["id"] == "reveal":
        pts.append(("09_reveal_zado", round((cur + d * 0.65) * 30)))
    elif x["id"] == "features":
        pts.append(("10_feat_obl", round((cur + d * 0.22) * 30)))
        pts.append(("11_feat_avail", round((cur + d * 0.62) * 30)))
    elif x["id"] == "outro":
        pts.append(("12_outro_ep5", round((cur + d * 0.78) * 30)))
    cur += d
for name, frame in pts:
    print(f"{name} {frame}")
PY

while read -r name frame; do
  npx remotion still "$TMP/bundle" ep4 "$OUT/${name}.jpg" \
    --frame="$frame" \
    --image-format=jpeg \
    --jpeg-quality=85 \
    --browser-executable="$CHROME" \
    --gl=swangle \
    --log=error
  echo "Rendered $name (frame $frame)"
done < "$TMP/stills.txt"
ls -lh "$OUT"

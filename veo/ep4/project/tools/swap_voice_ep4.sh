#!/bin/bash
# استبدال الصوت المؤقت بصوت الراوي النهائي (من Gemini/Groq/ElevenLabs)
# ضع ملفات hook.wav..outro.wav (أو .mp3) داخل veo/ep4/voice/ ثم شغّل السكربت
set -euo pipefail
BASE="/workspaces/zad-app-1/veo/ep4"
SRC="$BASE/voice"
DST="$BASE/project/public/v_ep4"
FFMPEG="$(find "$BASE/project/node_modules/@remotion" -name ffmpeg -type f 2>/dev/null | head -n 1)"
FFPROBE="$(find "$BASE/project/node_modules/@remotion" -name ffprobe -type f 2>/dev/null | head -n 1)"
mkdir -p "$DST"

python3 - "$SRC" "$DST" "$BASE/ep4.json" "$BASE/project/src/ep4/vo.json" "$FFMPEG" "$FFPROBE" <<'PY'
import json, os, re, subprocess, sys
src, dst, ep_json, vo_json, ffmpeg, ffprobe = sys.argv[1:7]
lines = json.load(open(ep_json, encoding="utf-8"))
vo = []
for line in lines:
    lid = line["id"]
    found = None
    for ext in (".wav", ".mp3", ".m4a", ".ogg"):
        p = os.path.join(src, lid + ext)
        if os.path.exists(p):
            found = p
            break
    out_wav = os.path.join(dst, lid + ".wav")
    if found:
        subprocess.run([ffmpeg, "-v", "error", "-y", "-i", found, "-ar", "48000", "-ac", "1", out_wav], check=True)
    dur = float(subprocess.check_output([ffprobe, "-v", "error", "-show_entries", "format=duration", "-of", "default=noprint_wrappers=1:nokey=1", out_wav]).decode().strip())
    tokens = [t for t in line["text"].split() if t.strip()]
    weights = [max(2, len(re.sub(r"[^\u0621-\u064A0-9]", "", tok))) + (4 if tok.endswith(("...", "؟", "!", ".")) else 2 if tok.endswith(("،", ":")) else 0) for tok in tokens]
    total = sum(weights) or 1
    t = 0.05
    usable = max(0.2, dur - 0.12)
    words = []
    for tok, w in zip(tokens, weights):
        d = usable * (w / total)
        words.append({"w": tok, "s": round(t, 3), "e": round(t + d, 3)})
        t += d
    groups, cur, ch = [], [], 0
    for w in words:
        if cur and (len(cur) >= 4 or ch + len(w["w"]) + 1 > 26):
            groups.append({"s": cur[0]["s"], "e": cur[-1]["e"], "words": cur})
            cur, ch = [], 0
        cur.append(w); ch += len(w["w"]) + 1
    if cur:
        groups.append({"s": cur[0]["s"], "e": cur[-1]["e"], "words": cur})
    vo.append({"id": lid, "text": line["text"], "dur": round(dur, 3), "words": words, "groups": groups})
json.dump(vo, open(vo_json, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("Swapped voiceover & updated vo.json!")
PY

cd "$BASE/project" && python3 tools/build_ep4_timeline.py

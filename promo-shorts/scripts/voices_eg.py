"""صوت «الحماة جاية» من لقطات VoiceTut-TTS المحفوظة في public/voice/eg/hama/vt (اختيار المالك).

python3 scripts/voices_eg.py
مافيش أي طلب لخدمة برّه، ومافيش تعديل على السرعة أو الطبقة: قص السكوت وتوحيد العلو بس.
اللقطات نفسها بتتسجل بـ.github/workflows/promo-voicetut.yml.
"""
import json, os

from voices3d import ROOT, duration, envelope, ffmpeg

CUT = "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"
with open(os.path.join(ROOT, "src", "eg", "lines.json"), encoding="utf-8") as f:
    lines = json.load(f)
out_dir = os.path.join(ROOT, "public", "voice", "eg", "hama")
mouths, missing = {}, []
for line in lines:
    take = os.path.join(out_dir, "vt", line["id"] + ".wav")
    out = os.path.join(out_dir, line["id"] + ".mp3")
    if not os.path.exists(take):
        missing.append(line["id"])
        continue
    ffmpeg("-i", take, "-af", CUT + ",loudnorm=I=-15:TP=-1.5", "-ar", "48000", out)
    mouths[line["id"]] = envelope(out)
    print(line["id"], line["who"], f"{duration(out):.2f}s", flush=True)
if missing:
    raise SystemExit("لقطات ناقصة: " + " ".join(missing))
with open(os.path.join(ROOT, "src", "eg", "voice.json"), "w", encoding="utf-8") as f:
    json.dump(mouths, f)

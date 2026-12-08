"""صوت «الحماة جاية» من edge-tts المجاني (صوت معاينة)، وحركة البُق من الصوت نفسه.

python3 scripts/voices_eg.py
"""
import json, os, subprocess, tempfile

from voices3d import ROOT, duration, envelope, ffmpeg

# الشخصية: (الصوت، الطبقة، السرعة)
CAST = {
    "mona": ("ar-EG-SalmaNeural", "+0Hz", "+10%"),
    "hagga": ("ar-EG-SalmaNeural", "-22Hz", "-4%"),
    "zado": ("ar-EG-SalmaNeural", "+48Hz", "+12%"),
    "hossam": ("ar-EG-ShakirNeural", "+0Hz", "+8%"),
    "youssef": ("ar-EG-ShakirNeural", "+38Hz", "+8%"),
}
CUT = "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"

with open(os.path.join(ROOT, "src", "eg", "lines.json"), encoding="utf-8") as f:
    lines = json.load(f)
out_dir = os.path.join(ROOT, "public", "voice", "eg", "hama")
os.makedirs(out_dir, exist_ok=True)
mouths = {}
for line in lines:
    voice, pitch, rate = CAST[line["who"]]
    out = os.path.join(out_dir, line["id"] + ".mp3")
    with tempfile.TemporaryDirectory() as tmp:
        raw = os.path.join(tmp, "raw.mp3")
        for attempt in range(3):
            done = subprocess.run(["edge-tts", "--voice", voice, "--pitch=" + pitch, "--rate=" + rate,
                                   "--text", line["text"], "--write-media", raw], timeout=120)
            if done.returncode == 0:
                break
        else:
            raise SystemExit(f"edge-tts failed on {line['id']}")
        ffmpeg("-i", raw, "-af", CUT + ",loudnorm=I=-15:TP=-1.5", "-ar", "48000", out)
    mouths[line["id"]] = envelope(out)
    print(line["id"], line["who"], f"{duration(out):.2f}s", flush=True)
with open(os.path.join(ROOT, "src", "eg", "voice.json"), "w", encoding="utf-8") as f:
    json.dump(mouths, f)

"""عينات صوت زادو (بنت كيوت): نفس الجملة بكذا صوت. المالك يختار رقم."""
import os, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voices3d as v

TEXT = "هلا والله! أنا زادو.. وش مشكلتكم اليوم؟ قولوا لي، ونحلها سوا!"
OUT = os.path.join(v.ROOT, "out", "zado-samples")
if (v.env("GEMINI_API_KEY_2") or "").startswith("gsk_"):
    os.environ["GROQ_API_KEY"] = os.environ["GEMINI_API_KEY_2"]
os.makedirs(OUT, exist_ok=True)
for number, (voice, pitch) in enumerate([(n, p) for n in ("lulwa", "noura", "aisha") for p in (1.0, 1.12)], 1):
    v.GROQ_VOICES["zado"] = voice
    try:
        data = v.groq({"who": "zado", "text": TEXT})
    except (Exception, SystemExit) as e:
        print(f"::warning::{number} {voice}: {e}")
        continue
    with tempfile.TemporaryDirectory() as tmp:
        raw = os.path.join(tmp, "raw")
        open(raw, "wb").write(data)
        v.fit(raw, os.path.join(OUT, f"{number}-{voice}{'-cute' if pitch > 1 else ''}.mp3"), 30, pitch)
    print("ok", number, voice, pitch, flush=True)

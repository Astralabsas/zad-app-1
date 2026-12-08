"""صوت «المكيّف في أغسطس» من Groq (الموديل السعودي)، وحركة البُق من الصوت نفسه.

python3 scripts/voices_sa.py
اللقطة الخام من Groq بتتخزن في public/voice/sa/ac/raw ومعاها .txt، وماتتطلبش تاني غير لو الكلام أو الصوت اتغير.
الانفعال (السرعة والطبقة والعلو) بيتطبّق بعدين بـffmpeg على الخام، فتظبيطه مابيصرفش من الحصة.
الموديل ده مابيفهمش علامات الإخراج [..]، فماتحطهاش في الكلام.
"""
import json, os, tempfile, time

import voices3d
from voices3d import ROOT, duration, envelope, ffmpeg, fit, groq

if not os.environ.get("GROQ_API_KEY"):  # مفتاح Groq متخزن في خانة Gemini التانية
    os.environ["GROQ_API_KEY"] = os.environ.get("GEMINI_API_KEY_2", "")

voices3d.GROQ_VOICES["mishal"] = "fahad"

# الشخصية: (اسم الدور في voices3d.GROQ_VOICES، الطبقة)
CAST = {"dad": ("dad", 1.0), "mom": ("sara", 1.0), "teta": ("teta", 0.94), "lulu": ("lulu", 1.24), "zado": ("zado", 1.12), "mishal": ("mishal", 0.97)}

# الجملة: (السرعة، ضرب الطبقة، العلو بالديسيبل)
EMOTION = {
    "a01": (1.06, 1.05, 2), "a02": (1.04, 1.0, 0), "a03": (0.92, 0.99, -1), "a04": (1.0, 1.02, 0), "a05": (1.0, 1.0, 0),
    "a06": (0.96, 1.0, 0), "a07": (0.9, 0.97, -2), "a08": (1.07, 1.03, 1), "a09": (1.05, 1.06, 2), "a10": (1.0, 1.0, 0),
    "a11": (0.98, 1.02, 0), "a12": (0.94, 0.97, -2), "a13": (0.9, 0.98, 0), "a14": (1.02, 1.0, 0), "a15": (0.98, 1.02, -1),
    "a16": (0.98, 1.03, 0), "a17": (0.9, 0.98, -1), "a18": (1.0, 1.02, 0), "a19": (1.08, 1.04, 1), "a20": (1.0, 1.0, 0),
}

with open(os.path.join(ROOT, "src", "sa", "lines.json"), encoding="utf-8") as f:
    lines = json.load(f)
out_dir = os.path.join(ROOT, "public", "voice", "sa", "ac")
raw_dir = os.path.join(out_dir, "raw")
os.makedirs(raw_dir, exist_ok=True)


def take(line, who):
    """اللقطة الخام: من الكاش، وإلا طلب واحد من Groq"""
    raw = os.path.join(raw_dir, line["id"] + ".wav")
    note = os.path.join(raw_dir, line["id"] + ".txt")
    text = line.get("say", line["text"])
    signature = f"groq|{voices3d.GROQ_VOICES[who]}|{text}"
    if os.path.exists(raw) and os.path.exists(note) and open(note, encoding="utf-8").read() == signature:
        print("cached", line["id"])
        return raw
    data = groq({"who": who, "text": text})
    with open(raw, "wb") as f:
        f.write(data)
    with open(note, "w", encoding="utf-8") as f:
        f.write(signature)
    print("groq", line["id"], line["who"], flush=True)
    time.sleep(6.5)  # حد الطلبات في الدقيقة
    return raw


def silence(line, out):
    """سكوت بنفس الطول التقديري اللي في story.ts، ومن غير بديل بصوت تاني"""
    words = [w for w in line["text"].split(" ") if w != ".."]
    ffmpeg("-f", "lavfi", "-i", "anullsrc=r=48000:cl=mono", "-t", f"{0.35 + len(words) * 0.36:.2f}", out)


mouths = {}
blocked = False  # أول رفض من Groq بيوقف الطلبات؛ الكاش بس بعده
for line in lines:
    who, pitch = CAST[line["who"]]
    out = os.path.join(out_dir, line["id"] + ".mp3")
    raw = None
    cached = os.path.exists(os.path.join(raw_dir, line["id"] + ".wav"))
    if cached or not blocked:
        try:
            raw = take(line, who)
        except (Exception, SystemExit) as e:
            blocked = True
            print(f"::warning::Groq وقف عند {line['id']}: {e}", flush=True)
    if raw is None:
        silence(line, out)
        print(f"::warning::{line['id']} ناقص: سكوت مكانه", flush=True)
        continue
    speed, lift, gain = EMOTION[line["id"]]
    with tempfile.TemporaryDirectory() as tmp:
        source = os.path.join(tmp, "raw")
        with open(source, "wb") as f, open(raw, "rb") as r:
            f.write(r.read())
        fitted = os.path.join(tmp, "fit.wav")
        fit(source, fitted, 100, pitch * lift)
        ffmpeg("-i", fitted, "-af", f"atempo={speed},volume={gain}dB,alimiter=limit=0.9:level=false", "-ar", "48000", out)
    print(line["id"], f"{duration(out):.2f}s", flush=True)
    mouths[line["id"]] = envelope(out)
with open(os.path.join(ROOT, "src", "sa", "voice.json"), "w", encoding="utf-8") as f:
    json.dump(mouths, f)

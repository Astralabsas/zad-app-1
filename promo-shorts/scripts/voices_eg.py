"""صوت «الحماة جاية» من Groq (اختيار المالك)، وحركة البُق من الصوت نفسه.

python3 scripts/voices_eg.py
كل جملة بتتولّد مرة واحدة: جنبها ملف .txt، وماتتعادش غير لو اتغيرت (الحد اليومي محدود).
"""
import json, os, tempfile, time

from voices3d import ROOT, duration, envelope, fit, groq

if not os.environ.get("GROQ_API_KEY"):  # مفتاح Groq متخزن في خانة Gemini التانية
    os.environ["GROQ_API_KEY"] = os.environ.get("GEMINI_API_KEY_2", "")

# الشخصية: (اسم الدور في voices3d.GROQ_VOICES، الطبقة)
CAST = {"mona": ("sara", 1.0), "hagga": ("teta", 0.94), "zado": ("zado", 1.12), "hossam": ("dad", 1.0), "youssef": ("kid", 1.22)}

with open(os.path.join(ROOT, "src", "eg", "lines.json"), encoding="utf-8") as f:
    lines = json.load(f)
out_dir = os.path.join(ROOT, "public", "voice", "eg", "hama")
os.makedirs(out_dir, exist_ok=True)
mouths = {}
for line in lines:
    who, pitch = CAST[line["who"]]
    out = os.path.join(out_dir, line["id"] + ".mp3")
    note = os.path.join(out_dir, line["id"] + ".txt")
    signature = f"groq|{who}|{pitch}|{line['text']}"
    if os.path.exists(out) and os.path.exists(note) and open(note, encoding="utf-8").read() == signature:
        print("cached", line["id"])
    else:
        with tempfile.TemporaryDirectory() as tmp:
            raw = os.path.join(tmp, "raw")
            with open(raw, "wb") as f:
                f.write(groq({"who": who, "text": line["text"]}))
            fit(raw, out, 100, pitch)
        with open(note, "w", encoding="utf-8") as f:
            f.write(signature)
        print(line["id"], line["who"], f"{duration(out):.2f}s", flush=True)
        time.sleep(6.5)  # حد الطلبات في الدقيقة
    mouths[line["id"]] = envelope(out)
with open(os.path.join(ROOT, "src", "eg", "voice.json"), "w", encoding="utf-8") as f:
    json.dump(mouths, f)

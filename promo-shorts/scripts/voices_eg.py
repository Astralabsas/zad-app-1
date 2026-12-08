"""صوت «الحماة جاية» من Groq (اختيار المالك)، وحركة البُق من الصوت نفسه.

python3 scripts/voices_eg.py
كل جملة بتتولّد مرة واحدة: جنبها ملف .txt، وماتتعادش غير لو اتغيرت (الحد اليومي محدود).
"""
import json, os, tempfile, time

from voices3d import ROOT, duration, envelope, ffmpeg, fit, groq

if not os.environ.get("GROQ_API_KEY"):  # مفتاح Groq متخزن في خانة Gemini التانية
    os.environ["GROQ_API_KEY"] = os.environ.get("GEMINI_API_KEY_2", "")

# الشخصية: (اسم الدور في voices3d.GROQ_VOICES، الطبقة)
CAST = {"mona": ("sara", 1.0), "hagga": ("teta", 0.94), "zado": ("zado", 1.12), "hossam": ("dad", 1.0), "youssef": ("kid", 1.22)}

# موديل Groq العربي مابيقبلش توجيهات إحساس، فالإحساس بيتعمل بعد التسجيل: (السرعة، الطبقة، العلو بالديسيبل)
SHOCK, URGENT, TIRED, SLY, WHISPER = (1.05, 1.07, 1.5), (1.1, 1.03, 1.0), (0.9, 0.96, -1.0), (0.92, 0.98, 0), (0.94, 1.0, -7.0)
MOOD = {"h01": SHOCK, "h03": URGENT, "h07": URGENT, "h10": SLY, "h12": WHISPER, "h13": TIRED, "h14": SLY,
        "h15": (0.98, 1.12, 2.0), "h17": URGENT, "h22": SHOCK, "h23": SLY, "h24": TIRED}


def act(take, out, mood):
    tempo, pitch, gain = MOOD.get(mood, (1.0, 1.0, 0.0))
    ffmpeg("-i", take, "-af", f"aresample=48000,asetrate={int(48000 * pitch)},aresample=48000,"
           f"atempo={tempo / pitch:.4f},volume={gain}dB,alimiter=limit=0.95", out)


with open(os.path.join(ROOT, "src", "eg", "lines.json"), encoding="utf-8") as f:
    lines = json.load(f)
out_dir = os.path.join(ROOT, "public", "voice", "eg", "hama")
os.makedirs(os.path.join(out_dir, "take"), exist_ok=True)
mouths = {}
for line in lines:
    who, pitch = CAST[line["who"]]
    out = os.path.join(out_dir, line["id"] + ".mp3")
    take = os.path.join(out_dir, "take", line["id"] + ".mp3")
    note = os.path.join(out_dir, "take", line["id"] + ".txt")
    signature = f"groq|{who}|{pitch}|{line['text']}"
    if os.path.exists(take) and os.path.exists(note) and open(note, encoding="utf-8").read() == signature:
        print("cached", line["id"])
    else:
        with tempfile.TemporaryDirectory() as tmp:
            raw = os.path.join(tmp, "raw")
            with open(raw, "wb") as f:
                f.write(groq({"who": who, "text": line["text"]}))
            fit(raw, take, 100, pitch)
        with open(note, "w", encoding="utf-8") as f:
            f.write(signature)
        print(line["id"], line["who"], f"{duration(take):.2f}s", flush=True)
        time.sleep(6.5)  # حد الطلبات في الدقيقة
    act(take, out, line["id"])
    mouths[line["id"]] = envelope(out)
with open(os.path.join(ROOT, "src", "eg", "voice.json"), "w", encoding="utf-8") as f:
    json.dump(mouths, f)

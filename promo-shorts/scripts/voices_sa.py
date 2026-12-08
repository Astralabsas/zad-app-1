"""صوت «المكيّف في أغسطس» من Gemini TTS (باختيار المالك)، بتوجيه إحساس لكل جملة.

python3 scripts/voices_sa.py
كل لقطة خام بتتخزن في public/voice/sa/ac/raw ومعاها .txt (git add -f)، وماتتطلبش تاني غير لو اتغيرت.
مافيش أي تعديل على السرعة أو الطبقة: قص سكوت وتوحيد علو بس.
"""
import json, os, time

import voices3d
from voices3d import ROOT, duration, envelope, ffmpeg, gemini

voices3d.GEMINI_VOICES.update({"dad": "Charon", "mom": "Kore", "teta": "Gacrux", "lulu": "Leda", "zado": "Puck", "mishal": "Algenib"})

WHO = {
    "dad": "رجل سعودي أربعيني، أب طيب ومحتاس",
    "mom": "ست بيت سعودية، لسانها سريع وعملية",
    "teta": "جدة سعودية في السبعين، صوتها هادي وساخر",
    "lulu": "بنت سعودية صغيرة عمرها عشر سنين، شقية",
    "zado": "شخصية كرتونية صغيرة مرحة ومتحمسة",
    "mishal": "جار سعودي كبير شوية، واثق من نفسه ومتباهي",
}
MOOD = {
    "a01": "داخل من الحر متعصب ومقطوع النفس، يسأل بصوت عالي",
    "a02": "تعاتبه وهي متضايقة من الحر، تتنهد قبل ما تتكلم",
    "a03": "تتذكر أيام زمان وهي تهف على نفسها، على مهلها",
    "a04": "ببراءة ماكرة",
    "a05": "بثقة زايدة يطمنهم",
    "a06": "يتلعثم ويتهرب، كل جزء أبطأ من اللي قبله",
    "a07": "ببرود وسخرية، بعد تنهيدة",
    "a08": "يقاطعهم بحماس",
    "a09": "مصدوم وفرحان",
    "a10": "يشرح بمرح ووضوح",
    "a11": "بفخر",
    "a12": "محرج، يضحك ضحكة خفيفة",
    "a13": "بانتصار هادي: قلت لكم",
    "a14": "بمرح",
    "a15": "برجاء وخجل خفيف",
    "a16": "تهمس له بشقاوة",
    "a17": "بكبرياء مجروح بعد سكتة",
    "a18": "بلطف ومشاكسة",
    "a19": "يضحك وهو يتكلم",
    "a20": "خاتمة دافية ومبتسمة للمشاهدين",
}
CUT = "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"

# المفتاح الجديد ممكن يكون في أي خانة من دول
KEYS = [(n, os.environ[n]) for n in ("GEMINI_API_KEY_3", "GEMINI_API_KEY", "GEMINI_API_KEY_2")
        if os.environ.get(n) and not os.environ[n].startswith("gsk_")]
print("gemini key slots:", [n for n, _ in KEYS])

with open(os.path.join(ROOT, "src", "sa", "lines.json"), encoding="utf-8") as f:
    lines = json.load(f)
out_dir = os.path.join(ROOT, "public", "voice", "sa", "ac")
raw_dir = os.path.join(out_dir, "raw")
os.makedirs(raw_dir, exist_ok=True)


def ask(line):
    """طلب واحد؛ لو مفتاح فشل بنشيله ونجرّب اللي بعده"""
    while KEYS:
        name, key = KEYS[0]
        try:
            data = gemini(line, key)
            print("ok with", name)
            return data
        except (Exception, SystemExit) as e:
            print(f"::warning::{name} فشل: {' '.join(str(e).split())}", flush=True)
            KEYS.pop(0)
    return None


mouths, missing = {}, []
for line in lines:
    i, who = line["id"], line["who"]
    raw, note = os.path.join(raw_dir, i + ".wav"), os.path.join(raw_dir, i + ".txt")
    out = os.path.join(out_dir, i + ".mp3")
    text = line.get("say", line["text"])
    style = f"{WHO[who]}، باللهجة السعودية، تمثيل كرتوني طبيعي. {MOOD[i]}"
    signature = f"gemini|{voices3d.GEMINI_VOICES[who]}|{text}|{style}"
    have = os.path.exists(raw) and os.path.exists(note) and open(note, encoding="utf-8").read() == signature
    if not have:
        data = ask({"who": who, "text": text, "style": style})
        if data:
            if data[:4] != b"RIFF" and data[:3] != b"ID3":  # PCM خام 24kHz
                with open(raw + ".pcm", "wb") as f:
                    f.write(data)
                ffmpeg("-f", "s16le", "-ar", "24000", "-ac", "1", "-i", raw + ".pcm", raw)
                os.remove(raw + ".pcm")
            else:
                with open(raw, "wb") as f:
                    f.write(data)
            with open(note, "w", encoding="utf-8") as f:
                f.write(signature)
            have = True
            time.sleep(22)  # ٣ طلبات في الدقيقة
    if have:
        ffmpeg("-i", raw, "-af", CUT + ",loudnorm=I=-15:TP=-1.5", "-ar", "48000", out)
        mouths[i] = envelope(out)
        print(i, who, f"{duration(out):.2f}s", flush=True)
    else:
        missing.append(i)
        words = [w for w in line["text"].split(" ") if w != ".."]
        ffmpeg("-f", "lavfi", "-i", "anullsrc=r=48000:cl=mono", "-t", f"{0.35 + len(words) * 0.36:.2f}", out)
if missing:
    print(f"::warning::ناقص (سكوت مكانه): {' '.join(missing)}")
with open(os.path.join(ROOT, "src", "sa", "voice.json"), "w", encoding="utf-8") as f:
    json.dump(mouths, f)

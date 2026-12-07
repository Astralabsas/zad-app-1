"""أصوات الحلقة ١ بالمصري والسعودي (edge-tts)، مقصوص منها السكوت. python scripts/voices.py"""
import asyncio, json, os, subprocess, edge_tts

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "public", "voice")
VOICES = {"eg": ("ar-EG-ShakirNeural", "ar-EG-SalmaNeural"), "sa": ("ar-SA-HamedNeural", "ar-SA-ZariyahNeural")}
# المتكلم: (0 راجل | 1 ست، النبرة)
WHO = {"hook": (0, "+45Hz"), "who": (0, "+45Hz"), "sara": (1, "+0Hz"), "tarek": (0, "-4Hz"), "malak": (1, "+55Hz"),
       "receipt": (0, "+45Hz"), "spend": (0, "+45Hz"), "shock": (1, "+0Hz"), "money": (0, "+45Hz"),
       "cta": (0, "+45Hz"), "teta": (1, "-18Hz")}
LINES = {
    "eg": {"hook": "محكمة! المرتب اتقتل!", "who": "مين آخر واحد شافه؟", "sara": "المتهم: طارق!",
           "tarek": "دي طلبات صغيرة!", "malak": "عندي دليل!", "receipt": "صوّر الفاتورة وأكّد",
           "spend": "الحكم بالأرقام", "shock": "الصغيرة طلعت كبيرة!", "money": "وفاضل كام؟ باين",
           "cta": "زاد، تدبير ذكي لبيت هادي", "teta": "مين المتهم في بيتكم؟"},
    "sa": {"hook": "محكمة! الراتب راح فيها!", "who": "مين آخر واحد شافه؟", "sara": "المتهم: طارق!",
           "tarek": "والله طلبات صغيرة!", "malak": "عندي دليل!", "receipt": "صوّر الفاتورة وأكّد",
           "spend": "الحكم بالأرقام", "shock": "الصغيرة طلعت مرة كبيرة!", "money": "والباقي؟ واضح قدامك",
           "cta": "زاد، تدبير ذكي لبيت هادئ", "teta": "مين المتهم في بيتكم؟"},
}
TRIM = "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"


DONE = os.path.join(ROOT, "ep01.lines.json")  # الجملة اللي اتولّد بيها كل ملف
done = json.load(open(DONE, encoding="utf-8")) if os.path.exists(DONE) else {}


async def one(dialect, key):
    out = os.path.join(ROOT, dialect, "ep01", f"{key}.mp3")
    if done.get(f"{dialect}/{key}") == LINES[dialect][key] and os.path.exists(out):
        return
    raw = out + ".raw.mp3"
    voice, pitch = VOICES[dialect][WHO[key][0]], WHO[key][1]
    for attempt in range(8):  # الخدمة بتقفل الاتصال أحياناً
        try:
            await edge_tts.Communicate(LINES[dialect][key], voice, pitch=pitch, rate="+14%").save(raw)
            break
        except Exception as e:
            print("retry", dialect, key, type(e).__name__, flush=True)
            await asyncio.sleep(4 * (attempt + 1))
    else:
        raise SystemExit(f"failed {dialect} {key}")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", raw, "-af", TRIM, out], check=True)
    os.remove(raw)
    done[f"{dialect}/{key}"] = LINES[dialect][key]
    with open(DONE, "w", encoding="utf-8") as f:
        json.dump(done, f, ensure_ascii=False, indent=1)
    print("ok", dialect, key, flush=True)


async def main():
    for d in LINES:
        os.makedirs(os.path.join(ROOT, d, "ep01"), exist_ok=True)
        for k in LINES[d]:
            await one(d, k)


asyncio.run(main())

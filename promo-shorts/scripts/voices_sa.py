"""أصوات الحلقة ١ بالسعودي (edge-tts). pip install edge-tts، وبعدين: python scripts/voices_sa.py"""
import asyncio, os, edge_tts

M, F = "ar-SA-HamedNeural", "ar-SA-ZariyahNeural"
ZADO = (M, "+45Hz", "+8%")
LINES = [
    ("hook", ZADO, "محكمة! الراتب راح فيها!"),
    ("who", ZADO, "مين آخر واحد شافه؟"),
    ("sara", (F, "+0Hz", "+8%"), "المتهم الأول: طارق!"),
    ("tarek", (M, "-4Hz", "+8%"), "والله كلها طلبات صغيرة!"),
    ("malak", (F, "+55Hz", "+10%"), "عندي دليل يا سعادة القاضي"),
    ("receipt", ZADO, "بس صوّر الفاتورة وأكّد، وأنا أسجّل"),
    ("spend", ZADO, "الحكم بالأرقام، مو بالصراخ"),
    ("shock", (F, "+0Hz", "+0%"), "يعني الطلبات الصغيرة طلعت مرة كبيرة؟!"),
    ("money", ZADO, "من اليوم تعرفون كم الباقي"),
    ("cta", ZADO, "زاد. تدبير ذكي لبيت هادئ"),
    ("teta", (F, "-18Hz", "-8%"), "احكم إنت. مين المتهم في بيتكم؟"),
]
OUT = os.path.join(os.path.dirname(__file__), "..", "public", "voice", "sa", "ep01")


async def main():
    for key, (voice, pitch, rate), text in LINES:
        path = os.path.join(OUT, f"{key}.mp3")
        if os.path.exists(path) and os.path.getsize(path) > 2000:
            continue
        for attempt in range(6):  # الخدمة بتقفل الاتصال أحياناً
            try:
                await edge_tts.Communicate(text, voice, pitch=pitch, rate=rate).save(path)
                print("ok", key, flush=True)
                break
            except Exception as e:
                print("retry", key, type(e).__name__, flush=True)
                if os.path.exists(path):
                    os.remove(path)
                await asyncio.sleep(5 * (attempt + 1))
        else:
            print("FAILED", key)


asyncio.run(main())

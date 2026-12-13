"""Makes the two reference clips (warm female Gemini voice, 6-10 s) every cloning model copies. Usage: python make_refs.py refs"""
import os, sys, pathlib
sys.path.insert(0, os.path.dirname(__file__))
from common import gemini_pcm, write_pcm

TEXTS = {
    "eg": "صباح الخير يا حبيبتي، النهارده الجو حلو أوي، وأنا جنبك في كل خطوة، قوليلي أقدر أساعدك بإيه النهارده؟",
    "sa": "هلا والله يا حبيبتي، اليوم الجو حلو مرة، وأنا معك في كل خطوة، قولي وش تحتاجين وأنا أساعدك اليوم؟",
}
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for d, t in TEXTS.items():
    secs = write_pcm(out / f"ref_{d}.wav", gemini_pcm(t, d, os.environ["GEMINI_KEY"]))
    (out / f"ref_{d}.txt").write_text(t, encoding="utf-8")
    print(d, f"{secs:.1f}s", "OK" if 6 <= secs <= 10 else "OUTSIDE 6-10s (still used)")

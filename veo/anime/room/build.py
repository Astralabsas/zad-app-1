"""Build the owner's shot page from film.json. usage: build.py FFMPEG OUT id ...   (ids = clips whose pictures are approved; the first one comes first)"""
import json, os, shutil, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, f"{here}/..")
from run import film, ref, words

NAMES = {"c1": ("العين", "عين زادو تفتح، والكاميرا تدخل جواها"), "c2": ("العاصفة", "طيران فوق الرمل والعيلة بتتفرق"), "c3": ("آخر نبتة", "ريم تلاقي الورقتين"),
         "c4": ("آخر قطرة", "الوقت يقف والكاميرا تلف حوالين القطرة"), "c5": ("قيام زادو", "التل يتشق ويطلع منه العملاق"), "c6": ("الخيوط", "الكاميرا تجري ورا خيوط النور"),
         "c7": ("البيت", "طيران من فوق النخل لجوه البيت")}
to, ready = sys.argv[2], sys.argv[3:]
os.makedirs(to, exist_ok=True)
shots = []
for k in ready + [k for k in NAMES if k not in ready]:
    j = film["jobs"][k]
    s = {"id": k, "name": NAMES[k][0], "what": NAMES[k][1], "sec": int(j["s"]), "p": words(j)}
    for key, side in (("start", "first"), ("end", "last")) if k in ready else ():
        if side in j:
            s[key] = os.path.basename(shutil.copy(ref(j[side]), to))
    shots.append(s)
page = open(f"{here}/page.html").read().replace("__SHOTS__", json.dumps(shots, ensure_ascii=False).replace("<", "\\u003c"))
open(f"{to}/index.html", "w").write(page)
subprocess.run([sys.argv[1], "-y", "-v", "error", "-i", ref("k7a"), "-q:v", "5", f"{to}/family.jpg"], check=True)
print(len(ready), "ready of", len(shots), sorted(os.listdir(to)))

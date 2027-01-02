"""Hand film.json pictures to the slower, unlimited drawing workflow (promo-photos.yml, same FLUX model on the CPU).

usage: to_photos.py FFMPEG "id seed" ...   adds the shots and their reference pictures to veo/photos and fills its run.txt
"""
import json, os, re, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
photos = os.path.join(here, "../photos")
film, book = json.load(open(f"{here}/film.json")), json.load(open(f"{photos}/prompts.json"))
ids = []
for line in sys.argv[2:]:
    name, seed = line.split()
    j = film["jobs"][name]
    text = re.sub(r"\{(reem|zado):(\d)\}", lambda m: re.sub(r"\{[rz]\}", m[2], film[m[1]]), j["p"])
    for r in j["refs"]:
        src = next(p for d in ("ref", "key") for p in [f"{here}/{d}/{r}.jpg"] if os.path.exists(p))
        subprocess.run([sys.argv[1], "-y", "-v", "error", "-i", src, "-vf", "scale=896:896:force_original_aspect_ratio=decrease:flags=lanczos", f"{photos}/ref/film_{r}.png"], check=True)
    ids.append(f"film_{name}_{seed}")
    book["shots"] = [s for s in book["shots"] if s["id"] != ids[-1]] + [{"id": ids[-1], "plain": 1, "raw": 1, "p": text if j.get("raw") else f"{text} {film['style']}",
                                                                        "w": 592, "h": 1024, "ref": [f"film_{r}" for r in j["refs"]], "seed": int(seed)}]
json.dump(book, open(f"{photos}/prompts.json", "w"), ensure_ascii=False, indent=1)
open(f"{photos}/run.txt", "w").write("\n".join(ids) + "\n")
print(ids)

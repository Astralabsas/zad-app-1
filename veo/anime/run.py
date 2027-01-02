"""Run the jobs listed in run.txt ("id" or "id seed") from film.json, results in out/. One failure never stops the others."""
import concurrent.futures as cf, json, os, re, sys, time
import gemini, hf

here = os.path.dirname(os.path.abspath(__file__))
film = json.load(open(f"{here}/film.json"))


def ref(name):
    return next(p for d in ("ref", "key") for p in [f"{here}/{d}/{name}.jpg"] if os.path.exists(p))


def words(j):
    text = re.sub(r"\{(reem|zado):(\d)\}", lambda m: re.sub(r"\{[rz]\}", m[2], film[m[1]]), j["p"])  # {reem:2} = Reem, as drawn in image 2
    return text if j.get("raw") or j["tool"] != "picture" else f"{text} {film['style']}"


def one(line):
    name, *seed = line.split()
    j, seed, t = film["jobs"][name], int(seed[0]) if seed else 7, time.time()
    out = f"out/{name}{f'_{seed}' if seed != 7 else ''}"
    text = words(j)
    if j["tool"] == "picture":
        refs, ratio = [ref(r) for r in j["refs"]], j.get("ratio", "9:16")
        if gemini.KEY:
            gemini.picture(refs, text, out + ".jpg", ratio)
        else:  # free: FLUX.2 klein, in the exact shape Wan wants (480x832 for the tall ones)
            hf.edit(refs, text, out + ".webp", *((1024, 576) if ratio == "16:9" else (592, 1024)), seed)
    elif j["tool"] == "music":
        gemini.music(text, out + ".mp3")
    elif j["tool"] == "clip" and not j.get("wan"):
        gemini.video([ref(j[k]) for k in ("first", "last") if k in j], text, out + ".mp4", j["s"])
    else:
        hf.move(ref(j["first"]), text, out + ".mp4", j["s"], seed, ref(j["last"]) if "last" in j else None)
    return f"{out} {time.time() - t:.0f}s"


def guard(line):
    try:
        print("ok  ", one(line), flush=True)
        return True
    except Exception as e:
        print("FAIL", line, type(e).__name__, str(e)[:300], flush=True)
        return False


if __name__ == "__main__":
    os.makedirs("out", exist_ok=True)
    lines = [l.strip() for l in open(f"{here}/run.txt") if l.strip()]
    clips = [l for l in lines if film["jobs"][l.split()[0]]["tool"] == "clip"]
    rest = [l for l in lines if l not in clips]
    with cf.ThreadPoolExecutor(4 if gemini.KEY else 1) as ex:  # free GPU jobs go one at a time: each must fit in what is left of the day
        ok = list(ex.map(guard, rest))
    ok += [guard(l) for l in clips]
    print(f"spent at most ${gemini.spent:.2f}")
    sys.exit(0 if all(ok) else 1)

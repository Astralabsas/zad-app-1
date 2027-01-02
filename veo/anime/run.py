"""Run the jobs listed in run.txt ("id" or "id seed") from film.json, results in out/. One failure never stops the others."""
import concurrent.futures as cf, json, os, sys, time
import gemini, hf

here = os.path.dirname(os.path.abspath(__file__))
film = json.load(open(f"{here}/film.json"))
os.makedirs("out", exist_ok=True)


def ref(name):
    return next(p for d in ("ref", "key") for p in [f"{here}/{d}/{name}.jpg"] if os.path.exists(p))


def one(line):
    name, *seed = line.split()
    j, seed, t = film["jobs"][name], int(seed[0]) if seed else 7, time.time()
    out = f"out/{name}{f'_{seed}' if seed != 7 else ''}"
    text = j["p"].replace("{reem}", film["reem"]).replace("{zado}", film["zado"])
    if j["tool"] == "picture":
        gemini.picture([ref(r) for r in j["refs"]], text if j.get("raw") else f"{text} {film['style']}", out + ".jpg", j.get("ratio", "9:16"))
    elif j["tool"] == "music":
        gemini.music(text, out + ".mp3")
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
    lines = [l.strip() for l in open(f"{here}/run.txt") if l.strip()]
    clips = [l for l in lines if film["jobs"][l.split()[0]]["tool"] == "clip"]
    rest = [l for l in lines if l not in clips]
    ok = []
    if rest:
        ok.append(guard(rest[0]))  # the first one finds the key with paid access
        with cf.ThreadPoolExecutor(4) as ex:
            ok += ex.map(guard, rest[1:])
    ok += [guard(l) for l in clips]  # one at a time: each must fit in what is left of the day's free GPU time
    print(f"spent at most ${gemini.spent:.2f}, paid key number: {None if gemini.good is None else gemini.good + 1}")
    sys.exit(0 if all(ok) else 1)

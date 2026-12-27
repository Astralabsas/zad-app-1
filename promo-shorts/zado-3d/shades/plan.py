import json, os
H = os.path.dirname(os.path.abspath(__file__)); c = json.load(open(H + "/run.json")); from shots import SHOTS
out, n = [], c.get("chunk", 12)
if c["mode"] == "preview": jobs = [(s, w, f) for s, w, f in c["jobs"]]
else:
    jobs = []
    for s in c.get("shots") or SHOTS:
        a, b = SHOTS[s]["range"]
        for w in SHOTS[s]["worlds"]: jobs += [(s, w, f"{i}-{min(i + n - 1, b)}") for i in range(a, b + 1, n)]
print("matrix=" + json.dumps({"include": [dict(id=i, shot=s, world=w, frames=f, pct=c["pct"], samples=c["samples"]) for i, (s, w, f) in enumerate(jobs)]}))
print("mode=" + c["mode"])

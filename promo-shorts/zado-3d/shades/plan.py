import json, os
H = os.path.dirname(os.path.abspath(__file__)); c = json.load(open(H + "/run.json")); from shots import SHOTS, slice_of
out, n = [], c.get("chunk", 12)
if c["mode"] == "edit": jobs = []      # only cut again, from the passes of an earlier run: {"mode": "edit", "from": RUN_ID}
elif c["mode"] == "preview": jobs = [(s, w, f) for s, w, f in c["jobs"]]
else:
    jobs = []
    for s in c.get("shots") or SHOTS:
        a, b = SHOTS[s]["range"]
        for w in SHOTS[s]["worlds"]:
            fs = [f for f in range(a, b + 1) if s != "split" or slice_of(w, f)]
            jobs += [(s, w, ",".join(map(str, fs[i:i + n]))) for i in range(0, len(fs), n)]
print("matrix=" + json.dumps({"include": [dict(id=i, shot=s, world=w, frames=f, pct=c["pct"], samples=c["samples"]) for i, (s, w, f) in enumerate(jobs)]}))
print("mode=" + c["mode"]); print("src=" + str(c.get("from", "")))

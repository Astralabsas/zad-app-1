import json, os
c = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "run.json")))
fr = c.get("frames", [])
if c["mode"] == "full":
    n, k = c["end"], c.get("jobs", 20)      # interleaving is not needed: neighbouring frames share the scene cache
    step = -(-n // k)
    fr = [f"{a}-{min(a + step - 1, n)}" for a in range(1, n + 1, step)]
print("mode=" + c["mode"])
print("matrix=" + json.dumps({"include": [{"id": i, "frames": f, "pct": c.get("pct", 50), "samples": c.get("samples", 24)} for i, f in enumerate(fr)] or [{"id": 0, "frames": "1", "pct": 10, "samples": 1}]}))

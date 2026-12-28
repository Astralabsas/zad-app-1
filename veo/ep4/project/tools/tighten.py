"""Shortens every silence longer than KEEP seconds and moves the word times with it.  tighten.py in.wav in.json out.wav out.json KEEP"""
import json, sys
import numpy as np
from scipy.io import wavfile
wi, ji, wo, jo, keep = *sys.argv[1:5], float(sys.argv[5]); r, a = wavfile.read(wi); f = a.astype(float) / 32768; h = int(r * .01)
e = np.array([np.sqrt(np.mean(f[i:i + h] ** 2)) for i in range(0, len(f) - h, h)]); q = e < max(.004, np.percentile(e, 95) * .035); drop = np.zeros(len(a), bool); n = 0
while n < len(q):
    m = n
    while m < len(q) and q[m]: m += 1
    if (m - n) * .01 > keep: k = int(keep / 2 * 100); drop[(n + k) * h:(m - k) * h] = True
    n = max(m, n + 1)
gone = np.cumsum(drop) / r; at = lambda t: float(t - gone[min(int(t * r), len(gone) - 1)]); W = json.load(open(ji)); wavfile.write(wo, r, a[~drop])
json.dump([dict(word=w["word"], start=at(w["start"]), end=at(w["end"])) for w in W], open(jo, "w"), ensure_ascii=False); out = (~drop).sum() / r
assert out < len(a) / r + .01 and all(at(w["end"]) <= out + .05 for w in W); print(round(len(a) / r, 1), "->", round(out, 1))

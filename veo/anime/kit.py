"""Instruments and the final mix shared by the scores of the anime short. The timeline file name comes from TL (default timeline.json)."""
import json, os, sys, wave
import numpy as np
from dsp import *
here = os.path.dirname(os.path.abspath(__file__)); tl = json.load(open(here + "/" + os.environ.get("TL", "timeline.json")))
cut = {n: a for n, a, b in tl["shots"]}; END = tl["end"]; B = 0.5
mus, fx, vo = Bus(), Bus(), Bus()

def taiko(big=1.0):
    d = 1.1; return np.tanh(1.6 * (drop(d, 150, 46, 0.05) * env(d, 0.002, 0.28 * big) + 0.35 * noise(d, 150, 1800) * env(d, 0.001, 0.03)))
def shime(): return noise(0.12, 900, 7000) * env(0.12, 0.001, 0.02) + 0.5 * osc(0.12, 420) * env(0.12, 0.001, 0.03)
def boom(): return np.tanh(2 * drop(2.6, 110, 30, 0.12) * env(2.6, 0.002, 0.8)) + 0.4 * noise(2.6, 60, 3000) * env(2.6, 0.001, 0.25)
def strings(m, d, cut_=2200, a=0.25): return sum(filt(saw(d, hz(m), k * 0.004), 120, cut_) for k in (-2, -1, 1, 2)) / 3 * gate(d, a, 0.3)
def brass(m, d):
    x = sum(saw(d, hz(m), k * 0.003) for k in (-1, 0, 1)) / 2; b, br = filt(x, 90, 900), filt(x, 90, 3800); e = np.clip(tt(d) / 0.12, 0, 1)
    return (b * (1 - e) + br * e) * gate(d, 0.03, 0.12) * 0.8
def chord(ms, t, d, g, kind=strings, **k):
    for i, m in enumerate(ms): mus.add(kind(m, d, **k), t, g, (i / max(len(ms) - 1, 1) - 0.5) * 0.9, -10)

# voices, level matched, music ducks under them
def load(p):
    w = wave.open(p); assert w.getframerate() == SR and w.getnchannels() == 1
    x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768; on = np.where(np.abs(x) > 0.02)[0]; x = x[max(on[0] - 960, 0):on[-1] + 4800]
    e = uniform_filter1d(np.abs(x), 960); q = e < 0.006; keep = np.ones(len(x), bool)                 # pauses inside a line: 0.2 s at most
    for i in np.flatnonzero(np.diff(np.r_[False, q, False].astype(int))).reshape(-1, 2):
        if i[1] - i[0] > 9600 and i[1] < len(x): keep[i[0] + 4800:i[1] - 4800] = False
    x = filt(x[keep], 80); return x / np.sqrt(np.mean(x[np.abs(x) > 0.03] ** 2)) * 0.16
def finish():
    duck = np.ones(N); pick = tl.get("pick", {}); times = {}
    for n, t in tl["voice"]:
        c = sorted(f for f in os.listdir(sys.argv[1]) if f.startswith(n + "-") and f.endswith(".wav")); f = pick.get(n, c[0][:-4]) + ".wav"
        x = load(os.path.join(sys.argv[1], f))
        if n in ("rosette", "unite"): x = resample_poly(x, 20, 19); x = x + 0.2 * np.interp(np.arange(len(x)) * 0.5, np.arange(len(x)), x)       # a second, lower throat
        d = len(x) / SR; assert t + d < END, (n, t + d); times[n] = [t, round(t + d, 2)]
        vo.add(x, t, 1 if n in ("zado2", "end") else 0, 0, -9 if n in ("rosette", "zado2", "unite") else -20)
        i = int(t * SR); duck[max(i - 4800, 0):i + len(x) + 4800] = 0.25
    json.dump(times, open(os.path.splitext(sys.argv[2])[0] + ".json", "w")); print(times)
    duck = uniform_filter1d(duck, 9600)[:, None]
    g = lambda b, k: b.dry + reverb(b.send) * k
    mix = g(mus, .9) * 0.8 * duck + g(fx, .9) * 0.8 * (.45 + .55 * duck) + g(vo, .9) * 1.5
    fade = np.clip((END - np.arange(N) / SR) / 0.5, 0, 1)[:, None]; mix = np.tanh(mix * 1.15 * fade); mix *= 0.89 / np.abs(mix).max()
    w = wave.open(sys.argv[2], "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype("<i2").tobytes()); w.close()
    assert not np.isnan(mix).any()

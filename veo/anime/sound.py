"""Original score and effects for the anime short: python3 sound.py VOICE_DIR OUT.wav. Cut times come from timeline.json."""
import json, os, sys, wave
import numpy as np
from dsp import *
here = os.path.dirname(os.path.abspath(__file__)); tl = json.load(open(here + "/timeline.json"))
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

# 1. threat: D minor pulse, taiko, low strings, koto figure in the Japanese hirajoshi scale
for i in range(int(cut["down"] / B)):
    t = i * B
    if cut["home"] <= t < cut["chains"]: continue
    mus.add(taiko(1.2 if i % 4 == 0 else 0.7), t, -7 if i % 2 == 0 else -13)
    if t >= cut["chains"]:
        for q in (0.25, 0.375): mus.add(shime(), t + q, -19, 0.4 if i % 2 else -0.4)
    mus.add(synth(38 if i % 8 < 6 else 34, 0.24, 700), t, -15); mus.add(synth(38, 0.2, 700), t + 0.25, -19)
for t, m in zip(np.arange(cut["home"], cut["chains"], 0.375), (74, 70, 69, 65, 64, 62, 57, 58)): mus.add(pluck(m, 1.6), t, -13, 0.3, -8)
chord((38, 45, 50), cut["home"], 3.0, -22); chord((50, 53, 57), cut["chains"], 3, -20); chord((46, 53, 58), cut["leap"], 1.5, -17)
chord((50, 57, 62, 65), cut["slam"], 2, -16, brass); chord((51, 57, 63), cut["orb"], 1.95, -17)
# 2. silence: rain only, then one fragile melody for the girl
for t, m in zip(np.arange(cut["down"] + 1.2, cut["rise"] - 0.2, 0.75), (62, 65, 69, 70, 69, 65)): mus.add(piano(m, 2.2), t, -14, 0, -7)
# 3. reversal: heartbeat, riser, then full D major lift
for k in range(4): mus.add(drop(0.4, 80, 42, 0.05) * env(0.4, 0.003, 0.12), cut["rise"] + 0.1 + k * 0.6, -6)
r = cut["ring"] - cut["rise"]; fx.add(sweep(r, (200, 900, 6000)) * swell(r, 0.98, 2.5), cut["rise"], -13)
for i in range(int((cut["dawn"] - cut["ring"]) / B)):
    t = cut["ring"] + i * B; mus.add(taiko(1.3), t, -6); mus.add(taiko(0.6), t + 0.25, -13, 0.3)
    for q in (0.125, 0.375): mus.add(shime(), t + q, -17, -0.4 if i % 2 else 0.4)
prog = ((cut["ring"], (46, 53, 58, 62, 65)), (cut["ring"] + 1.5, (48, 55, 60, 64, 67)), (cut["blast"], (50, 57, 62, 66, 69)), (cut["fall"], (43, 55, 59, 62, 67)), (cut["fall"] + 1, (45, 57, 61, 64, 69)))
for (t, ms), t2 in zip(prog, [p[0] for p in prog[1:]] + [cut["dawn"]]):
    chord(ms, t, t2 - t, -17, strings, cut_=4500, a=0.05); chord(ms[:3], t, t2 - t, -19, brass); mus.add(synth(ms[0] - 12, t2 - t, 500), t, -14)
for t, m, d in ((22, 74, .5), (22.5, 77, .5), (23, 81, .5), (23.5, 79, 1.5), (25, 81, .75), (25.75, 78, .25), (26, 86, 1), (27, 83, .5), (27.5, 86, .5), (28, 88, 1)):
    mus.add(strings(m, d + 0.1, 6000, 0.03), t, -15, 0.15, -9); mus.add(brass(m - 12, d), t, -20, -0.15, -9)
# 4. dawn: the girl's melody again, now in major
chord((50, 57, 62, 66), cut["dawn"], END - cut["dawn"], -24, strings, cut_=1800, a=0.8)
for t, m in zip(np.arange(cut["dawn"] + 0.3, END - 1.6, 0.5), (62, 66, 69, 74, 73, 69, 66, 69)): mus.add(piano(m, 2.4), t, -13, 0.1, -7)
mus.add(bell(86, 2.5, 1.0), END - 2.2, -20, 0.2, -6)

# effects
L = cut["dawn"]; rain = np.stack([noise(L, 700, 9000), noise(L, 700, 9000)], 1) * np.clip((L - tt(L)) / 0.8, 0, 1)[:, None]
lvl = np.interp(tt(L), [0, cut["home"], cut["home"] + .1, cut["chains"], cut["down"], cut["down"] + .4, cut["ring"] - .1, cut["ring"], L], [.05, .05, .025, .05, .05, .09, .07, .02, .02])
fx.dry[:len(rain)] += rain * lvl[:, None]
for n, g in (("clash", -3), ("chains", -7), ("slam", -1), ("down", -2), ("ring", -3), ("blast", 0), ("fall", -1)): fx.add(boom(), cut[n], g, 0, -10)
for n in ("home", "leap", "orb", "blast", "fall"): fx.add(sweep(0.5, (500, 5000, 900)) * swell(0.5, 0.6), max(cut[n] - 0.3, 0), -11, 0, -14)
for t in (0.05, 9.0, 12.9): fx.add(noise(2.2, 40, 420) * env(2.2, 0.02, 0.7), t, -8, 0.4, -9)                       # thunder
for k in range(70): fx.add(noise(0.07, 1800, 9000) * env(0.07, 0.004, 0.02), cut["home"] + rng.random() * 3, -21, rng.uniform(-.9, .9))   # paper
for k in range(26): fx.add(metal(int(rng.integers(82, 98)), 0.3, 0.06), cut["chains"] + 0.1 + k * 0.11, -23, rng.uniform(-.8, .8))         # chains
for k in range(18): fx.add(metal(int(rng.integers(96, 108)), 0.5, 0.12), cut["down"] - 0.35 + rng.random() * 0.4, -19, rng.uniform(-.9, .9))  # glass
fx.add(sweep(1.9, (300, 1400, 500), 1.6) * gate(1.9, .02, .3), cut["blast"], -9); fx.add(osc(1.9, 180 + 60 * np.sin(38 * tt(1.9))) * gate(1.9, .02, .3), cut["blast"], -18)
for t in (cut["rise"] + 0.15, cut["ring"]): fx.add(bell(93, 1.6, 0.5), t, -13, 0, -6)
for k in range(9):
    f = 2600 + 900 * rng.random(); d = 0.14; fx.add(osc(d, f + 700 * np.sin(2 * np.pi * 17 * tt(d))) * env(d, 0.02, 0.05), cut["dawn"] + 0.3 + k * 0.5 + rng.random() * .2, -27, rng.uniform(-.8, .8), -8)   # birds

# voices, level matched, music ducks under them
def load(p):
    w = wave.open(p); assert w.getframerate() == SR and w.getnchannels() == 1
    x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768; on = np.where(np.abs(x) > 0.02)[0]; x = x[max(on[0] - 960, 0):on[-1] + 4800]
    e = uniform_filter1d(np.abs(x), 960); q = e < 0.006; keep = np.ones(len(x), bool)                 # pauses inside a line: 0.2 s at most
    for i in np.flatnonzero(np.diff(np.r_[False, q, False].astype(int))).reshape(-1, 2):
        if i[1] - i[0] > 9600 and i[1] < len(x): keep[i[0] + 4800:i[1] - 4800] = False
    x = filt(x[keep], 80); return x / np.sqrt(np.mean(x[np.abs(x) > 0.03] ** 2)) * 0.16
duck = np.ones(N); pick = tl.get("pick", {}); times = {}
for n, t in tl["voice"]:
    c = sorted(f for f in os.listdir(sys.argv[1]) if f.startswith(n + "-") and f.endswith(".wav")); f = pick.get(n, c[0][:-4]) + ".wav"
    x = load(os.path.join(sys.argv[1], f))
    if n == "rosette": x = resample_poly(x, 20, 19); x = x + 0.2 * np.interp(np.arange(len(x)) * 0.5, np.arange(len(x)), x)       # a second, lower throat
    d = len(x) / SR; assert t + d < END, (n, t + d); times[n] = [t, round(t + d, 2)]
    vo.add(x, t, 1 if n in ("zado2", "end") else 0, 0, -9 if n in ("rosette", "zado2") else -20)
    i = int(t * SR); duck[max(i - 4800, 0):i + len(x) + 4800] = 0.25
json.dump(times, open(os.path.splitext(sys.argv[2])[0] + ".json", "w")); print(times)
duck = uniform_filter1d(duck, 9600)[:, None]
g = lambda b, k: b.dry + reverb(b.send) * k
mix = (g(mus, .9) * 0.8 + g(fx, .9) * 0.8) * duck + g(vo, .9) * 1.5
fade = np.clip((END - np.arange(N) / SR) / 0.5, 0, 1)[:, None]; mix = np.tanh(mix * 1.15 * fade); mix *= 0.89 / np.abs(mix).max()
w = wave.open(sys.argv[2], "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype("<i2").tobytes()); w.close()
assert not np.isnan(mix).any()

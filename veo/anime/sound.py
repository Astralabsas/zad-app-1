"""Original score and effects for the anime short: python3 sound.py VOICE_DIR OUT.wav. Cut times come from timeline.json."""
from kit import *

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

finish()

"""Score and effects for part two: TL=part2.json LEN=35 python3 sound2.py VOICE_DIR OUT.wav."""
from kit import *
c = cut
# 1. the memory: the girl's melody alone, then a heartbeat
for t, m in zip(np.arange(.3, c["wake"], .5), (62, 65, 69, 70, 69, 65)): mus.add(piano(m, 2.2), t, -13, 0, -7)
chord((50, 57, 62), 0, 3, -25, strings, cut_=1600, a=.8)
for k in range(5): mus.add(drop(.4, 80, 42, .05) * env(.4, .003, .12), c["wake"] + .05 + k * .5, -6)
d = c["stand"] - c["wake"]; fx.add(sweep(d, (200, 900, 6000)) * swell(d, .98, 2.5), c["wake"], -12)
# 2. he stands: his theme from part one, then the race up, a tone higher every shot
def pulse(a, b, root, heavy=1.3):
    for i in range(int(round((b - a) / B))):
        t = a + i * B; mus.add(taiko(heavy), t, -6); mus.add(taiko(.6), t + .25, -13, .3); mus.add(synth(root, .24, 700), t, -14); mus.add(synth(root, .2, 700), t + .25, -18)
        for q in (.125, .375): mus.add(shime(), t + q, -17, -.4 if i % 2 else .4)
chord((46, 53, 58, 62), c["stand"], 3, -18, strings, cut_=4200, a=.05)
for t, m, d in ((0, 62, .5), (.5, 65, .5), (1, 69, 1), (2, 70, .4), (2.4, 74, .6)): mus.add(brass(m, d), c["stand"] + t, -15, -.1, -9)
chord((37, 43, 49, 55), c["giant"], 2.5, -15, brass); pulse(c["giant"], c["dash"], 37)
pulse(c["dash"], c["ring"], 38); pulse(c["ring"], c["hit"], 41); pulse(c["hit"], c["dawn"], 43)
prog = ((c["dash"], (50, 57, 62, 65)), (c["ring"], (46, 53, 58, 62, 65)), (c["ring"] + 1.5, (48, 55, 60, 64, 67)), (c["hit"], (50, 57, 62, 66, 69)), (c["hit"] + 2.5, (43, 55, 59, 62, 67)), (c["fall"], (45, 57, 61, 64, 69)))
for (t, ms), t2 in zip(prog, [p[0] for p in prog[1:]] + [c["dawn"]]):
    chord(ms, t, t2 - t, -17, strings, cut_=4500, a=.05); chord(ms[:3], t, t2 - t, -19, brass)
for t, m, d in ((0, 74, .5), (.5, 77, .5), (1, 81, .5), (1.5, 79, 1.5), (3, 81, .75), (3.75, 78, .25), (4, 86, 1), (5.5, 83, .5), (6, 86, .5), (6.5, 88, 1.5), (8, 86, .5), (8.5, 88, .5), (9, 90, 1.2)):
    mus.add(strings(m, d + .1, 6000, .03), c["ring"] + t, -15, .15, -9); mus.add(brass(m - 12, d), c["ring"] + t, -20, -.15, -9)
# 3. dawn in major, then a cheeky koto under the joke
chord((50, 57, 62, 66), c["dawn"], c["dishes"] - c["dawn"] + .3, -23, strings, cut_=1800, a=.8)
for t, m in zip(np.arange(c["dawn"] + .3, c["dishes"] - .3, .5), (62, 66, 69, 74, 73, 69, 66, 69, 74, 78)): mus.add(piano(m, 2.4), t, -13, .1, -7)
for i, m in enumerate((62, 69, 66, 69, 64, 71, 67, 71, 62, 69, 66, 69, 61, 64)): mus.add(pluck(m, .8), c["dishes"] + i * .3, -14, .2 if i % 2 else -.2, -12)
mus.add(taiko(.8), END - .7, -6); mus.add(bell(86, 1.2, .5), END - .68, -16, .2, -6)

# effects
L = c["dawn"]; r = np.stack([noise(L, 700, 9000), noise(L, 700, 9000)], 1) * np.clip((L - tt(L)) / .8, 0, 1)[:, None]
fx.dry[:len(r)] += r * np.interp(tt(L), [0, 2.9, 3.1, c["ring"], c["ring"] + .1, L], [.015, .015, .07, .05, .02, .02])[:, None]
for n, g in (("stand", -2), ("giant", 0), ("ring", -3), ("fall", -1)): fx.add(boom(), c[n], g, 0, -10)
for n in ("dash", "ring", "hit", "fall"): fx.add(sweep(.5, (500, 5000, 900)) * swell(.5, .6), c[n] - .3, -11, 0, -14)
for t in (3.1, 8.6): fx.add(noise(2.2, 40, 420) * env(2.2, .02, .7), t, -8, .4, -9)
for k in range(16): fx.add(taiko(.4), c["dash"] + k * .17, -17, rng.uniform(-.3, .3))
h = c["hit"] + tl.get("blow", 1.5); fx.add(boom(), h, 2, 0, -6); fx.add(noise(1.8, 60, 2400) * env(1.8, .002, .5), h, -5, 0, -9)      # the punch lands, stone breaks
for k in range(40): fx.add(noise(.12, 200, 2600) * env(.12, .002, .04), h + .1 + rng.random() ** 1.5 * 3.5, -15, rng.uniform(-.9, .9))
for t in (c["wake"] + .15, c["ring"]): fx.add(bell(93, 1.6, .5), t, -13, 0, -6)
for k in range(9):
    f = 2600 + 900 * rng.random(); d = .14; fx.add(osc(d, f + 700 * np.sin(2 * np.pi * 17 * tt(d))) * env(d, .02, .05), c["dawn"] + .3 + k * .5 + rng.random() * .2, -27, rng.uniform(-.8, .8), -8)
for k in range(12): fx.add(metal(int(rng.integers(88, 100)), .25, .05), c["dishes"] + .1 + rng.random() * 4.2, -24, rng.uniform(-.8, .8))       # plates
finish()

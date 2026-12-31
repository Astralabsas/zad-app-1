"""Score and effects for part one: TL=part1.json LEN=45 python3 sound1.py VOICE_DIR OUT.wav."""
from kit import *
c = cut
# 1. hook, then the house: koto over a low chord
def pulse(a, b, heavy=1.0, root=38):
    for i in range(int(round((b - a) / B))):
        t = a + i * B; mus.add(taiko(1.2 * heavy if i % 4 == 0 else .7), t, -7 if i % 2 == 0 else -13)
        for q in (.25, .375): mus.add(shime(), t + q, -19, .4 if i % 2 else -.4)
        mus.add(synth(root if i % 8 < 6 else root - 4, .24, 700), t, -15); mus.add(synth(root, .2, 700), t + .25, -19)
pulse(0, c["home"])
for t, m in zip(np.arange(c["home"] + .2, c["chains"] - .2, .4), (74, 70, 69, 65, 64, 62, 57, 58, 62, 64, 65, 62)): mus.add(pluck(m, 1.6), t, -13, .3, -8)
chord((38, 45, 50), c["home"], 5, -22); chord((38, 44, 50), c["chains"], 4, -19, brass)
for k in range(6): mus.add(taiko(1.3), c["chains"] + k * .75, -9)
# 2. the hero lands: his theme, then three rounds, each a tone higher
chord((46, 53, 58, 62), c["land"], 3.5, -18, strings, cut_=4200, a=.05)
for t, m, d in ((0, 62, .5), (.5, 65, .5), (1, 69, 1), (2.2, 70, .4), (2.6, 74, .9)): mus.add(brass(m, d), c["land"] + t, -15, -.1, -9)
pulse(c["leap"], c["slam"], 1.1); pulse(c["slam"], c["orb"], 1.2, 40); pulse(c["orb"], c["unite"], 1.3, 42)
for n, ms in (("leap", (50, 57, 62, 65)), ("snap", (46, 53, 58, 62)), ("slam", (52, 58, 64)), ("climb", (48, 55, 60, 64)), ("orb", (54, 60, 63)), ("shield", (50, 57, 62, 66))):
    a, b = next((a, b) for m, a, b in tl["shots"] if m == n); chord(ms, a, b - a, -17, strings, cut_=4000, a=.04); mus.add(brass(ms[-1] + 12, .5), a, -16, .1, -9)
# 3. they merge: rising cluster, no drums; then the blow and silence
d = c["crush"] - c["unite"]; chord((37, 43, 49, 55), c["unite"], d + 2, -16, brass); fx.add(sweep(d, (90, 500, 3500)) * swell(d, .97, 2.2), c["unite"], -9)
for k in range(8): mus.add(taiko(1.4), c["unite"] + d * (1 - .78 ** k) / (1 - .78 ** 8), -10 + k * .5)
f = c["fallen"] - c["crush"]; fx.add(sweep(f, (2500, 900, 120)) * swell(f, .98, 2), c["crush"], -8)
for t, m in zip(np.arange(c["fallen"] + 1.4, END - 1.4, .75), (62, 65, 69, 70, 69, 65, 62)): mus.add(piano(m, 2.2), t, -14, 0, -7)
mus.add(taiko(1.4), END - 1.1, -3, 0, -6); mus.add(bell(86, 2, .8), END - 1.1, -16, 0, -6)

# effects
L = END; r = np.stack([noise(L, 700, 9000), noise(L, 700, 9000)], 1)
fx.dry[:len(r)] += r * np.interp(tt(L), [0, c["home"], c["home"] + .1, c["chains"], c["chains"] + .1, c["fallen"], c["fallen"] + .4, c["girl"], c["girl"] + .2, L], [.05, .05, .022, .022, .045, .045, .09, .08, .03, .03])[:, None]
for n, g in (("clash", -3), ("chains", -7), ("land", -2), ("snap", -2), ("slam", -1), ("shield", -4), ("unite", -5), ("fallen", 1)): fx.add(boom(), c[n], g, 0, -10)
for n in ("home", "leap", "climb", "orb", "snap"): fx.add(sweep(.5, (500, 5000, 900)) * swell(.5, .6), c[n] - .3, -11, 0, -14)
for t in (.05, 8.1, 31.2, 38.4): fx.add(noise(2.2, 40, 420) * env(2.2, .02, .7), t, -8, .4, -9)
for k in range(90): fx.add(noise(.07, 1800, 9000) * env(.07, .004, .02), c["home"] + rng.random() * 5, -21, rng.uniform(-.9, .9))
for k in range(30): fx.add(metal(int(rng.integers(82, 98)), .3, .06), c["chains"] + .1 + k * .12, -23, rng.uniform(-.8, .8))
for k in range(24): fx.add(metal(int(rng.integers(84, 104)), .6, .14), c["snap"] + .02 + rng.random() ** 2 * .9, -17, rng.uniform(-.9, .9))   # the chain breaks
for k in range(16): fx.add(taiko(.4), c["climb"] + k * .17, -17, rng.uniform(-.3, .3))                                                       # running on stone
for k in range(26): fx.add(metal(int(rng.integers(96, 110)), .5, .1), c["shield"] + .15 + rng.random() * 2.4, -20, rng.uniform(-.9, .9))      # glass on the shield
fx.add(bell(93, 1.6, .5), c["shield"], -12, 0, -6)
finish()

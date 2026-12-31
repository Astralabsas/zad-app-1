"""Score and effects of the whole 90 s film: TL=film.json LEN=90 python3 filmsound.py VOICE_DIR OUT.wav. Every sound hangs on a frame of a shot, so a retimed shot takes its sound along."""
from kit import *
c = cut; g = lambda s, f: c[s] + (f - 1) / 24
def blow(t, big, pan=0): d = .5 + big; e = env(d, .001, .25 + .4 * big); fx.add(boom()[:len(e)] * e, t, -7 + 8 * big, pan, -14); fx.add(noise(.25, 700, 6000) * env(.25, .0005, .035), t, -9 + 5 * big, pan, -16); fx.add(drop(.3, 240, 60, .03) * env(.3, .001, .09), t, -4 + 4 * big, pan)
def whoosh(t, d=.28, v=-13, pan=0): fx.add(sweep(d, (300, 2600, 700)) * swell(d, .6, 2), max(0, t - d * .7), v, pan)
def roll(t, d, v=-15, n=16): [fx.add(noise(.25, 90, 1600) * env(.25, .003, .07), t + rng.random() * d, v, rng.uniform(-.7, .7)) for _ in range(n)]   # stones
def ting(t, d, n, lo, hi, v=-19): [fx.add(metal(int(rng.integers(lo, hi)), .5, .12), t + rng.random() ** 1.6 * d, v, rng.uniform(-.9, .9)) for _ in range(n)]
def thunder(t, v=-8): fx.add(noise(2.2, 40, 420) * env(2.2, .02, .7), t, v, .3, -9)
def riser(t, d, v=-10): fx.add(sweep(d, (120, 700, 4200)) * swell(d, .97, 2.2), t, v, 0, -14)
hush = [(g(s, f) - .3, g(s, f)) for s, f in (("duel", 93), ("snap", 49), ("unite", 53), ("crush", 25), ("hit2", 47))]   # no music just before the biggest blows
quiet = lambda t: any(a <= t < b for a, b in hush)
def drums(a, b, heavy=1., root=38):
    for i in range(int(round((b - a) / .25))):
        t = a + i * .25
        if t >= b - .02 or quiet(t): continue
        mus.add(taiko((1.2 if i % 8 == 0 else .6) * heavy), t, -7 if i % 4 == 0 else -13 if i % 4 == 3 else -17); mus.add(shime(), t + .125, -22, .4 if i % 2 else -.4)
        if i % 2 == 0: mus.add(synth(root - (4 if i % 16 >= 12 else 0), .22, 700), t, -15)
def tune(t0, ns, v=-15, k=brass): [mus.add(k(m, d), t0 + t, v, -.1, -9) for t, m, d in ns]
HERO = ((0, 62, .45), (.5, 65, .45), (1, 69, .95), (2, 70, .45), (2.5, 74, 1.4))

# the city, the bills, the three
for t, m in zip(np.arange(.2, 4.8, .5), (74, 70, 69, 65, 64, 62, 57, 58, 62, 57)): mus.add(pluck(m, 1.8), t, -13, .3, -8)
chord((38, 45, 50, 53), 0, 5.2, -21); [mus.add(taiko(1.3), t, -8) for t in (0, 2, 4, 4.5)]
chord((38, 44, 50, 56), c["trio"], 4.6, -18, brass); [mus.add(taiko(1.4), c["trio"] + k * .75, -7) for k in range(6)]; whoosh(c["trio"], .5, -10); fx.add(boom(), c["trio"], -5, 0, -10); fx.add(boom(), g("trio", 37), -8, 0, -10)
# he lands: his theme
whoosh(g("land", 24), .9, -5); blow(g("land", 25), 1.); roll(g("land", 27), 1.2); chord((46, 53, 58, 62), g("land", 25), 3.2, -18, strings, cut_=4200, a=.05); tune(g("land", 61) - .3, HERO[:3])
# four rounds, each a step higher
drums(c["charge"], c["snap"], 1., 38); drums(c["snap"], c["slam"], 1.05, 38); drums(c["slam"], c["dash"], 1.1, 40); drums(c["dash"], c["unite"], 1.15, 42)
for s, ms, n in (("charge", (50, 57, 62, 65), 1), ("duel", (46, 53, 58, 62), 3), ("snap", (50, 57, 62, 65), 2), ("slam", (52, 59, 64, 67), 2), ("climb", (48, 55, 60, 64), 1), ("dash", (54, 61, 66, 69), 1), ("orbs", (50, 57, 62, 66), 2)):
    b = next(y for m, x, y in tl["shots"] if m == s); d = (b - c[s]) / n
    for i in range(n): k = (0, -2, 3)[i]; chord([m + k for m in ms], c[s] + i * d, d, -18, brass if i else strings); mus.add(brass(ms[-1] + 12 + k, .5), c[s] + i * d, -17, .1, -9)
tune(c["climb"], [(t, m + 2, d) for t, m, d in HERO], -16); tune(c["dash"], [(t, m + 4, d) for t, m, d in HERO], -16)
[fx.add(taiko(.4), c["charge"] + k * .16, -16, rng.uniform(-.3, .3)) for k in range(14)]; blow(g("charge", 53), .5); whoosh(g("charge", 60), .5, -7)
for n, b in ((13, .25), (39, 1.), (57, .5), (75, .95), (93, 1.)): whoosh(g("duel", n), pan=-.3); blow(g("duel", n), b)
whoosh(g("duel", 27), .4, -8, .4); ting(g("duel", 39), .5, 5, 78, 92); roll(g("duel", 80), .9)
for i, n in enumerate(range(107, 148, 6)): blow(g("duel", n), .2 + .08 * i, .35 * (-1) ** i); whoosh(g("duel", n), .16, -16, .35 * (-1) ** i)
ting(g("snap", 1), 1.6, 16, 82, 98, -23); riser(g("snap", 20), 1.1, -13); blow(g("snap", 49), 1.); ting(g("snap", 49), 1., 26, 84, 104, -16); roll(g("snap", 75), .6)
riser(g("slam", 14), 1.0, -14); blow(g("slam", 41), 1.); roll(g("slam", 43), 1.6, -13, 26); blow(g("slam", 53), .3)
[fx.add(taiko(.4), c["climb"] + k * .16, -15, rng.uniform(-.3, .3)) for k in range(9)]; whoosh(g("climb", 46), .5, -8); blow(g("climb", 57), 1.); roll(g("climb", 59), 1., -14, 20)
for i, n in enumerate((14, 26, 38, 50)): whoosh(g("dash", n), .3, -10, .5 * (-1) ** i); blow(g("dash", n), .25, .5 * (-1) ** i); ting(g("dash", n), .2, 4, 96, 110, -21)
whoosh(g("dash", 66), .4, -7); blow(g("dash", 67), .9); ting(g("dash", 67), .8, 14, 92, 108, -18)
fx.add(bell(93, 1.6, .5), g("orbs", 23), -12, 0, -6); ting(g("orbs", 25), 1.8, 30, 96, 110, -19); riser(g("orbs", 58), .55, -11); blow(g("orbs", 71), 1.); ting(g("orbs", 71), .9, 14, 92, 108, -18)
# they merge: a rising cluster, a held breath, one blow
chord((37, 43, 49, 55), c["unite"], 2, -16, brass); chord((36, 42, 48, 54), g("unite", 53), 3.4, -16, brass); riser(c["unite"], g("unite", 53) - c["unite"] - .2, -8); blow(g("unite", 53), 1.); fx.add(boom(), g("unite", 53), 0, 0, -6); roll(g("unite", 56), 1.8, -13, 26); fx.add(boom(), g("unite", 91), -4, 0, -8)
[mus.add(taiko(1.4), g("unite", 66) + k * .5, -9) for k in range(6)]; whoosh(g("crush", 23), .5, -6); blow(g("crush", 25), 1.); fx.add(boom(), g("crush", 25), 1, 0, -6); roll(g("crush", 27), 1.2, -13, 26); blow(g("crush", 49), .35)
# down in the rain; his name; the heart
[mus.add(piano(m, 2.4), c["fallen"] + .3 + i * .7, -13, 0, -7) for i, m in enumerate((62, 65, 69, 70, 69, 65, 74))]; chord((50, 57, 62), g("fallen", 65), 2.8, -23)
for t in np.arange(c["wake"], g("wake", 37), .75): fx.add(drop(.3, 90, 45, .04) * env(.3, .003, .1), t, -5); fx.add(drop(.3, 80, 42, .04) * env(.3, .003, .08), t + .22, -9)
blow(g("wake", 45), .5); drums(g("wake", 45), c["hit2"], 1.1, 38); tune(g("wake", 45), HERO); riser(g("wake", 84), .8, -10); blow(g("wake", 105), 1.); chord((46, 53, 58, 62, 65), g("wake", 45), 2.6, -18); chord((50, 57, 62, 66, 69), g("wake", 105), 1.4, -16, brass)
blow(g("ring", 37), .9); [whoosh(g("ring", n), .3, -14, p) for n, p in ((12, -.6), (22, .6), (32, 0))]; fx.add(bell(86, 2, .8), g("ring", 40), -13, 0, -6); chord((55, 59, 62, 67, 71), c["ring"], 3.5, -17); tune(g("ring", 40), [(t, m + 5, d) for t, m, d in HERO], -15); fx.add(taiko(1.2), g("ring", 71), -6)
# everything he has
riser(c["hit2"], g("hit2", 40) - c["hit2"], -8); drums(c["hit2"], g("hit2", 40), 1.2, 43); blow(g("hit2", 47), .8); d = 3.2; fx.add(sweep(d, (900, 260, 180), 1.6) * gate(d, .02, .8), g("hit2", 47), -7, 0, -12); blow(g("hit2", 57), 1.); fx.add(boom(), g("hit2", 57), 2, 0, -6); roll(g("hit2", 60), 2.2, -13, 30); chord((50, 57, 62, 66, 69, 74), g("hit2", 57), 2.8, -16, brass); drums(g("hit2", 57), c["fall"], 1.2, 38)
blow(g("fall", 21), 1.); fx.add(boom(), g("fall", 21), 0, 0, -6); roll(g("fall", 24), 2., -12, 40); chord((55, 62, 67, 71, 74), g("fall", 40), 2.2, -19, strings, a=.8)
# morning
for i, ms in enumerate(((55, 62, 67, 71), (52, 59, 64, 67), (48, 55, 64, 67), (50, 57, 62, 66))): chord(ms, c["dawn"] + 2 * i, 2.2, -19, strings, a=.4)
[mus.add(pluck(m, 1.8), c["dawn"] + .1 + i * .5, -13, .3, -7) for i, m in enumerate((74, 79, 83, 86, 83, 79, 76, 79, 83, 79, 76, 79, 78, 81, 86, 86))]; fx.add(bell(91, 2, .6), 80., -12, 0, -6)
for k in range(28): fx.add(osc(.08, 3000 + 900 * rng.random()) * env(.08, .01, .02), c["dawn"] + rng.random() * 8, -31, rng.uniform(-.9, .9))   # birds
for i, m in enumerate((55, 62, 59, 62) * 3): mus.add(pluck(m, .5), c["dishes"] + i * .5, -12); mus.add(shime(), c["dishes"] + i * .5 + .25, -23)
for k in range(40): fx.add(osc(.06, 500 + 900 * rng.random()) * env(.06, .004, .015), c["dishes"] + rng.random() * 6, -27, rng.uniform(-.6, .6))   # suds
[mus.add(taiko(1.), 89.0 + t, -8) for t in (0, .25)]; mus.add(bell(86, 1.2, .5), 89.25, -13, 0, -6)
for s, n in (("open", 9), ("open", 55), ("trio", 3), ("trio", 81), ("charge", 5), ("snap", 77), ("slam", 3), ("unite", 9), ("fallen", 11), ("fallen", 72), ("hit2", 3)): thunder(g(s, n))
L = c["fall"] + 2; r = np.stack([noise(L, 700, 9000), noise(L, 700, 9000)], 1); fx.dry[:len(r)] += r * np.interp(tt(L), [0, c["fallen"] - .1, c["fallen"], c["wake"], c["wake"] + 1, c["fall"], L], [.035, .035, .08, .08, .035, .035, 0])[:, None]
finish()

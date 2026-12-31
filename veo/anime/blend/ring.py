"""The flying bills fall into line round him: I run the house, 3.5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="84", HIT="37", B="0,5,1")
from cast import *
W = lambda *p: Vector(p)
night((37,), door=260, mint=60); Z = [dict(f=1, at=(0., 5., 0.), turn=-6., face="set", sq=.04, L=(-.95, -.2, .75), R=(.95, -.2, .75), aura=1.), dict(f=30, sq=.12, L=(-.6, -.85, 1.0), R=(.6, -.85, 1.0)), dict(f=37, sq=-.1, turn=4., L=(-1.2, -.3, 1.5), R=(1.2, -.3, 1.5), open=(1, 1), face="shout", big=(1.3, 1.3), e="in"), dict(f=62, L=(-1.1, -.35, 1.35), R=(1.1, -.35, 1.35)), dict(f=70, open=(0, 0), R=(.55, -1.05, 1.25), L=(-.9, .1, .9), face="grit", big=(1., 1.7), lean=6., e="in"), dict(f=84)]
N_ = 30; R = random.Random(6); own_ = [obj(f"tidy{i}", [(-.13, 0, -.18), (.13, 0, -.18), (.13, 0, .18), (-.13, 0, .18)], [(0, 1, 2, 3)], pm, [(0, 0), (1, 0), (1, 1), (0, 1)]) for i in range(N_)]; far_ = [(W(R.uniform(-3, 3), R.uniform(3, 8.5), R.uniform(.4, 4)), R.uniform(0, 6)) for _ in range(N_)]
def tidy(q):   # chaos, then two clean orbits
    u = max(0, min(1, (q - 14) / 24)); s = u * u * (3 - 2 * u)
    for i, (o, (p, c)) in enumerate(zip(own_, far_)): k = i % 2; a = 2 * math.pi * i / N_ + q * (.045 if k else -.045); r = 1.55 + .45 * k; t = W(math.cos(a) * r, 5 + math.sin(a) * r, 1.05 + .55 * k - .2 + math.sin(a + k) * .28 * (1 if k else -1)); o.location = (p + W(math.sin(q * .1 + c), 0, .4 * math.cos(q * .13 + c))).lerp(t, s); o.rotation_euler = ((1 - s) * (q * .2 + c), (1 - s) * (q * .13), a + math.pi / 2 + (1 - s) * c)
TICK.append(tidy)
for k, (r, tl) in enumerate(((1.55, -.18), (2.0, .14))): o = torus(f"orbit{k}", r, .012, hue("mint")); o.location = (0, 5, .85 + .55 * k); o.rotation_quaternion = W(0, tl, 1).to_track_quat("Z", "Y"); show(o, 37)
flame(lambda q: (0, 5, 0), 37, 85, 1.0, 2.6); stomp((0, 5), 37, 3.0, "mint"); ring((0, 5, 1.0), 37, 3.0, "mint", (0, -1, .2), .02); dust((0, 5, .05), 37, 14, 2.4, .2, .4, True); scar((0, 5), 37, 1.5, "mint"); ring((.5, 4.0, 1.2), 71, 1.0, "mint", (.2, -1, .1), .02, 11)
lamp("power", "POINT", (0, 3.8, 1.2), "#4dffd0", .4, [(1, 30), (36, 60), (37, 500), (50, 200), (84, 200)])
shoot([[(1, (1.3, 1.2, .5), (0, 5, 1.05), 50, 3.7, -6), (36, (.5, 1.5, .6), (0, 5, 1.1), 48, 3.5, 0)], [(37, (0, 1.3, .55), (0, 5, 1.15), 54, 3.6, 0), (62, (-.5, .7, .6), (0, 5, 1.25), 56, 4.2, 4), (84, (-.2, 1.9, .95), (.05, 5, 1.1), 46, 2.9, 0)]], [(37, .16), (71, .06)], .015)
play(z=Z)

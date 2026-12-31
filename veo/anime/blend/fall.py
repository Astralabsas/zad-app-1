"""The giant comes apart and the storm opens, 3.5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="84", HIT="999", B="0,40,0")
from cast import *
W = lambda *p: Vector(p)
build_giant(True); night((3,), door=160, moon=110); G = [dict(f=1, at=(.7, 10.4, 0.), turn=-4., tip=-26., L=(30., 74.), R=(30., 74.)), dict(f=16, tip=-30., L=(16., 60.), R=(16., 60.)), dict(f=84, tip=-10., lift=-.5)]
Z = [dict(f=1, at=(-.7, 4.2, 0.), turn=178., L=(-.75, -.3, .75), R=(.75, -.3, .75), sq=.08, wind=.4, lean=4.), dict(f=40, sq=.0, wind=.15), dict(f=84, turn=150., lean=-3.)]
shatter(G, W(.7, 10.0, 5.6), 9, 30, (0, -.4, .3), ("body", "arm-1", "arm1", "leg-1", "leg1"), 5.); sunrise(14, 66); gone = [(o, 9 + 6 * i // max(1, len(GROUP))) for i, (o, g, c) in enumerate(GROUP) if o.name not in FREED]
TICK.append(lambda q: [setattr(o, "hide_render", q >= 21) for o, _ in gone]); blast((.7, 9.2, 3.4), 21, 3.4, "mint", (0, -1, .1), 170, 2000, 0, 18); dust((.7, 9.4, .1), 33, 34, 4.2, .42, 1.2, True); stomp((.7, 9.4), 41, 4.0, "mint")
R = random.Random(9); motes = [(W(R.uniform(-3, 4), R.uniform(5, 11), R.uniform(0, 3)), R.uniform(.012, .035), R.uniform(0, 6)) for _ in range(70)]; ms = [smooth(egg(f"mote{i}", (0, 0, 0), (r,) * 3, hue("mint"), line=0)) for i, (_, r, _) in enumerate(motes)]
def rise(q):
    for o, (p, r, c) in zip(ms, motes): o.hide_render = q < 23; o.location = p + W(.4 * math.sin(q * .08 + c), 0, max(0, q - 23) * .045 * (1 + .4 * math.sin(c)))
TICK.append(rise)
shoot([[(1, (-1.9, -.6, .8), (.3, 8.6, 3.0), 60, 5.0, 5), (40, (-1.4, -.2, .7), (.1, 9.0, 3.0), 60, 5.0, 0), (84, (-1.0, .9, .9), (-.9, 9.0, 2.5), 58, 3.4, 0)]], [(21, .14), (37, .16)], .02)
play(z=Z, g=G)

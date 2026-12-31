"""Down in the rain; somebody at the door says his name, 5.5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="132", HIT="999", B="0,40,0")
from cast import *
W = lambda *p: Vector(p)
night((11, 12 + 60), door=420, moon=90, neon=60); Z = [dict(f=1, at=(2.9, 6.3, -.03), turn=-12., roll=80., face="blink", L=(-.9, -.35, .75), R=(.75, -.5, 1.35), sq=.05), dict(f=112), dict(f=122, R=(.7, -.65, 1.2), sq=.02), dict(f=132, R=(.66, -.7, 1.25))]
sil = shine("sil", "#1c0f1a", 1); hem = shine("rimw", "#ffd98a", 1.3)
def child(m, k, y):   # a girl in the lit doorway, only her outline: hair in two tails, a dress, one hand on the frame
    b = [egg("gh", (4.38, y, 1.13), (.15 * k, .1, .17 * k), m, line=0), egg("gt1", (4.21, y, 1.06), (.05 * k, .05, .13 * k), m, (0, .5, 0), line=0), egg("gt2", (4.55, y, 1.06), (.05 * k, .05, .13 * k), m, (0, -.5, 0), line=0)]
    v = [(4.38 + s * w * k, y, z) for z, w in ((.99, .05), (.94, .12), (.72, .11), (.32, .24)) for s in (-1, 1)]; b.append(obj("gd", v, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(3)], m)); [b.append(pipe_(p, r * k, m)) for p, r in ((((4.28, y, .92), (4.12, y, .8), (4.0, y, .95)), .028), (((4.48, y, .92), (4.56, y, .72), (4.55, y, .58)), .028), (((4.3, y, .34), (4.3, y, .1), (4.3, y, .02)), .035), (((4.46, y, .34), (4.46, y, .1), (4.46, y, .02)), .035))]; return b
def pipe_(p, r, m): v, f = sweep(p, (r, r), 8, 8); return smooth(obj("gp", v, f, m))
child(sil, 1, 8.62); G = [x for x in child(hem, 1.09, 8.66)]
lamp("leafglow", "POINT", (2.2, 5.4, .7), "#4dffd0", .3, [(1, 0), (100, 0), (118, 60), (132, 130)]); lamp("spill", "POINT", (4.2, 8.0, 1.4), "#ffb35c", .4, [(1, 160), (132, 160)])
shoot([[(1, (.9, 1.7, 3.0), (2.9, 6.2, .4), 46, 5.0, -8), (64, (1.4, 2.5, .55), (3.2, 6.6, .75), 42, 4.0, -3)], [(65, (2.1, 3.9, .32), (3.7, 7.9, .85), 44, 4.9, 2), (104, (2.0, 3.8, .32), (3.6, 7.8, .85), 42, 4.8, 2), (132, (1.95, 3.7, .32), (3.4, 7.6, .8), 40, 2.8, 2)]], 0, .012)
play(z=Z)

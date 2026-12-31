"""He opens his eyes and stands, 5.5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="132", HIT="45", B="0,5,1")
from cast import *
W = lambda *p: Vector(p)
night((45, 101), door=260, mint=60); P = (0., 5., 0.)
Z = [dict(f=1, at=(0., 5., -.03), turn=-12., roll=80., face="blink", sq=.05, L=(-.9, -.35, .75), R=(.75, -.5, 1.35)), dict(f=13), dict(f=15, face="grit", sq=.02, e="cut"), dict(f=36, R=(.7, -.6, 1.2)), dict(f=37, roll=26., turn=-20., sq=.3, L=(-.75, -.5, .35), R=(.8, -.4, .5), lean=18., e="cut"), dict(f=45, roll=8., sq=.26, e="out"), dict(f=66, roll=0., lean=8., sq=.12, wind=-.2), dict(f=84, turn=0., lean=-4., sq=-.08, L=(-.95, -.3, .85), R=(.95, -.3, .85), face="set", e="out"), dict(f=101, sq=.08), dict(f=105, sq=-.12, face="shout", L=(-1.05, -.1, .7), R=(1.05, -.1, .7), big=(1.3, 1.3), wind=-.4, e="in"), dict(f=132, sq=-.06)]
flame(lambda q: (0, 5, 0), 45, 133, .95, 3.4); stomp(P, 45, 2.0, "mint"); stomp(P, 67, 2.4, "mint"); stomp(P, 105, 3.2, "mint"); blast((0, 5, .2), 105, 1.8, "mint", (0, 0, 1), 110, 800, 0); dust((0, 5, .05), 105, 16, 2.6, .2, .4, True); scar((0, 5), 105, 1.6, "mint")
R = random.Random(8)
for i in range(26):   # pebbles leave the floor
    o = solid("peb", R.uniform(.03, .1), grey, .35); a = R.uniform(0, 6.28); r = R.uniform(.9, 2.6); t = 50 + R.randrange(30); show(o, 1)
    for f in range(1, 133, 2): u = max(0, f - t) / 80; key(o, "location", f, (math.cos(a + u) * r, 5 + math.sin(a + u) * r, .04 + 2.6 * u * u * R.uniform(.98, 1.02) + (1.5 * (1 - math.exp(-(f - 105) / 8)) if f > 105 else 0))); key(o, "rotation_euler", f, (u * 5 + i, u * 7, i))
    step(o)
lamp("power", "POINT", (0, 4.0, 1.0), "#4dffd0", .4, [(1, 8), (12, 10), (15, 60), (44, 60), (45, 420), (60, 200), (104, 220), (105, 700), (132, 260)])
shoot([[(1, (-.35, 2.5, .5), (.35, 5., .5), 34, 2.0, 4), (36, (-.2, 2.9, .5), (.35, 5., .5), 27, 1.8, 6)], [(37, (1.9, 1.8, .3), (0, 5, .85), 48, 3.5, -7), (84, (-.5, 1.3, .25), (0, 5, 1.0), 48, 3.4, 3), (100, (-.8, 1.6, .25), (0, 5, 1.05), 46, 3.2, 5)], [(101, (0, 2.3, .6), (0, 5, 1.05), 44, 2.3, 0), (105, (0, 2.1, .6), (0, 5, 1.08), 48, 2.1, 0), (132, (0, .4, .4), (0, 5, 1.4), 52, 3.9, -3)]], [(45, .08), (105, .16)], .015)
play(z=Z)

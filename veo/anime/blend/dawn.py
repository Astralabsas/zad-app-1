"""Morning. The family comes out to him, and everything is in order, 8 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="192", HIT="999", B="0,40,0")
from cast import *
W = lambda *p: Vector(p)
night((), door=60, moon=0, neon=0, rimk=60); sunrise(1, 1); dk = shine("sil", "#5a2f3a", 1)
Z = [dict(f=1, at=(.1, 9.6, 0.), turn=196., face="smile", L=(-.85, -.2, .7), R=(.85, -.2, .7), aura=0.), dict(f=40, sq=.03), dict(f=95, turn=176.), dict(f=97, at=(0., 5.2, 0.), turn=-8., L=(-.9, -.3, .8), R=(.8, -.6, 1.1), open=(0, 0), e="cut"), dict(f=112, sq=.1), dict(f=122, sq=-.05, R=(1.0, -.5, 1.75), open=(0, 1), turn=4., e="out"), dict(f=150, sq=.02), dict(f=192, turn=-2.)]
[person(x, y, h, dk, k, 0, a) for x, y, h, k, a in ((-1.15, 9.9, 1.82, "man", 0.), (-.62, 9.7, 1.66, "woman", .1), (.95, 9.5, 1.08, "girl", .9))]
R = random.Random(5); stack = [block(f"pile{i}", (-1.62 + R.uniform(-.015, .015), 4.7 + R.uniform(-.015, .015), .0 + i * .045), (-1.16 + R.uniform(-.015, .015), 5.0, .038 + i * .045), pm, .006, 0) for i in range(14)]
lamp("face", "AREA", (-1.6, 1.4, 2.6), "#ffe2c0", 2.4, [(1, 90), (192, 90)]).rotation_euler = (1.0, 0, -.4)
shoot([[(1, (1.7, 4.2, 1.0), (-.1, 12, 2.0), 56, 5.6, 0), (96, (.6, 5.0, 1.15), (-.4, 12, 2.3), 52, 4.8, 0)], [(97, (.9, 1.7, .75), (-.05, 5.2, 1.25), 52, 3.4, 3), (140, (.25, 1.3, .8), (0, 5.2, 1.45), 54, 3.8, 0), (192, (0, .9, .8), (0, 5.2, 1.6), 54, 4.2, 0)]], 0, .008)
play(z=Z)

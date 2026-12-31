"""Portraits of the cast for checking the models: frames 1 3 5 the titan, 7 9 11 the armoured one, 13 15 the pale one, 17 19 21 23 Zado, 25 the merged one (DARK=1)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="26", HIT="99", B="0,30,3")
from cast import *
far = 60.; build_giant(dark=25 in FR); build_orb(); night((1,), moon=220); V3 = lambda x, y, z, tx, ty, tz, fov, d: [(x, y, z), (tx, ty, tz), fov, d, 0]
C = {1: V3(0, -2, 1.6, 0, 9, 2.7, 40, 10), 3: V3(-4.5, 0, 1.2, 0, 9, 2.8, 42, 9), 5: V3(-.6, 4.2, 4.0, 0, 9, 4.3, 42, 3.8), 7: V3(0, -.6, 1.4, 0, 6, 1.75, 34, 6.4), 9: V3(-3, 1.4, 1.2, 0, 6, 1.8, 40, 5.4), 11: V3(-.7, 3.3, 2.2, 0, 6, 2.5, 34, 2.6), 13: V3(0, 2.6, 2.1, 0, 6, 2.1, 42, 3.1), 15: V3(-.6, 4.0, 2.2, 0, 6, 2.2, 32, 1.8), 17: V3(0, 1.0, 1.0, 0, 5, .95, 32, 3.5), 19: V3(-2.6, 2.0, .7, 0, 5, 1.0, 34, 3.4), 21: V3(-.5, 2.4, 1.1, 0, 5, 1.05, 34, 2.0), 23: V3(2.6, 6.6, 1.2, 0, 5, 1.0, 36, 2.6), 25: V3(-2, -2, 1.4, 0, 9, 2.8, 42, 10)}
shoot([[(f, *v), (f + 1, *v)] for f, v in C.items()], 0, 0)
at = lambda a, b, p: [dict(f=1, at=(0., far, 0.), e="cut")] + [dict(f=a, at=p, e="cut"), dict(f=b, at=(0., far, 0.), e="cut")]
g = [dict(f=1, at=(0., 9., 0.), L=(10., 10.), R=(10., 10.), tip=4.), dict(f=3, L=(75., 12.), R=(12., 14.), e="cut"), dict(f=7, at=(0., far, 0.), e="cut"), dict(f=25, at=(0., 9., 0.), L=(30., 20.), R=(60., 20.), e="cut")]
play(g=g, f=at(7, 13, (0., 6., 0.)), o=at(13, 17, (0., 6., 2.1)), z=[dict(f=1, at=(0., far, 0.), face="grit"), dict(f=17, at=(0., 5., 0.), e="cut"), dict(f=19, face="shout", L=(-.75, -.9, 1.2), R=(.95, .1, 1.05), sq=.05, e="cut"), dict(f=21, face="set", L=(-.8, -.4, 1.), R=(.8, -.4, 1.), e="cut"), dict(f=23, L=(-.75, -.9, 1.3), e="cut"), dict(f=25, at=(0., far, 0.), e="cut")])

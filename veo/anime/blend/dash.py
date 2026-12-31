"""Through a rain of black shards to the ball, 3.5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="84", HIT="67", B="0,8.4,2.6")
from cast import *
W = lambda *p: Vector(p)
build_orb(); night((3, 67), moon=190); P = [(1, -.2, .4), (13, -1.4, 1.7), (25, 1.2, 3.0), (37, -1.1, 4.3), (49, .7, 5.4)]
Z = [dict(f=1, at=(-.2, .4, 0.), turn=180., run=1., lean=20., face="grit", wind=.5)]
for (f0, x0, y0), (f1, x1, y1) in zip(P, P[1:]): Z += [dict(f=f0 + 4, at=(x0, y0 + .25, 0.), sq=.2, roll=0.), dict(f=f1 - 3, at=(x1, y1, 0.), sq=-.05, roll=(14. if x1 > x0 else -14.), turn=180. + (22. if x1 < x0 else -22.), e="out")]
Z += [dict(f=53, at=(.5, 5.6, 0.), run=0., roll=0., sq=.32, turn=186.), dict(f=67, at=(.1, 7.35, 2.0), sq=-.2, R=W(.05, 8.0, 2.65), L=(-1., .3, .8), big=(1., 2.1), face="shout", lean=16., e="in"), dict(f=84, at=(.0, 7.2, 1.7), e="out")]
O = [dict(f=1, at=(0., 9.6, 2.7)), dict(f=53, at=(0., 9.0, 2.6)), dict(f=67, at=(0., 8.7, 2.65), tilt=0.), dict(f=80, at=(.4, 12.2, 3.4), tilt=70., e="out"), dict(f=84, at=(.45, 12.5, 3.3))]
S = []
for (f, x, y) in P[1:]: S += [((.6 * k, 9.2, 3.2 + .3 * abs(k)), (x + k * .55 + .3, y + .5 * (k % 2), 0), f - 9 + abs(k), f + 1 + abs(k)) for k in (-2, -1, 0, 1, 2)]
spikes(S)
for f, x, y in P[1:]: rocks((x + .3, y + .2, 0), f + 1, 6, 1.4, 3.); dust((x + .3, y + .2, .05), f + 1, 5, .8, .13, .4, True); ring((x + .3, y + .2, .04), f + 1, 1.0, "violet", (0, 0, 1), .015, 10)
trail(lambda q: Vector(pose(Z, q, ZB)[0]("at")) + W(0, .1, .85), 3, 68, .45, "mint", 11); blast((.05, 8.1, 2.65), 67, 1.7, "mint", (.1, -1, .2), 120, 1000, 6); stomp((.5, 5.6), 55, 1.5, "mint")
shoot([[(1, (.3, -2.6, 1.0), (-.2, 3.6, 1.1), 58, 3.2, -8), (26, (.1, -.6, .7), (.2, 5.0, 1.2), 60, 3.6, 8), (49, (-.5, 1.6, .5), (.3, 7.0, 1.5), 60, 3.8, -5)], [(50, (-2.9, 4.6, .5), (.2, 7.0, 1.7), 60, 3.6, 8), (67, (-2.5, 5.0, .9), (.1, 8.0, 2.4), 56, 3.8, 0), (84, (-1.9, 4.4, 1.2), (.2, 9.0, 2.6), 58, 4.4, -5)]], [(f + 1, .05) for f, _, _ in P[1:]] + [(67, .2)], .03)
play(z=Z, o=O)

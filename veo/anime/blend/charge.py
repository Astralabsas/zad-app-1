"""Zado runs at him through the rain and leaps, 3 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="72", HIT="999", B="0,40,0")
from cast import *
W = lambda *p: Vector(p)
night((5, 47), moon=200)
Z = [dict(f=1, at=(-.3, -3.2, 0.), turn=184., run=1., lean=16., face="grit", wind=.5), dict(f=40, at=(.1, 1.6, 0.), e="lin"), dict(f=41, at=(.0, 1.9, 0.), turn=176., e="cut"), dict(f=52, at=(.1, 4.0, 0.), sq=.3, run=.4, e="lin"), dict(f=57, at=(.15, 5.0, 1.1), sq=-.2, run=0., face="shout", L=(-1., -.3, 1.2), R=(1., .6, 1.3), big=(1., 1.5), lean=20., e="out"), dict(f=72, at=(.4, 6.7, 1.75), big=(1., 2.), lean=28., e="lin")]
F = [dict(f=1, at=(.9, 8.8, 0.), turn=6., back=4., L=(-.8, -.4, 1.7), R=(.8, -.4, 1.7)), dict(f=41, back=-6.), dict(f=60, L=(-.35, -.8, 2.3), R=(.4, -.75, 2.45), back=10., feet=((-.35, -.35, .1), (.4, .4, .1)), e="out"), dict(f=72, back=14.)]
for i in range(9): f = 3 + i * 6; p = pose(Z, f, ZB)[0]("at"); p[2] < .1 and (dust((p[0], p[1], .05), f, 4, .7, .1, .3, True), ring((p[0], p[1], .04), f, .8, "mint", (0, 0, 1), .012, 9))
stomp((.1, 4.0), 53, 1.6, "mint"); rocks((.1, 4.0, 0), 53, 12, 1.4, 3.4); trail(lambda q: Vector(pose(Z, q, ZB)[0]("at")) + W(0, 0, .9), 53, 73, .4, "mint", 9)
keylight([(1, (.45, .7, .55)), (41, FRONT)]); lamp("near", "POINT", (.6, 3.4, 1.4), "#4dffd0", .4, [(1, 0), (50, 10), (56, 90), (72, 60)])
shoot([[(1, (.5, -.3, .4), (-.1, -3.2, .95), 62, 2.9, -7), (40, (-.5, 4.5, .35), (.1, 1.6, 1.0), 60, 2.9, 7)], [(41, (-3.0, 1.0, .5), (.35, 2.9, 1.1), 62, 3.8, 6), (57, (-2.6, 2.6, .5), (.4, 5.4, 1.6), 62, 3.8, 0), (72, (-2.1, 3.7, .6), (.5, 7.2, 1.9), 62, 4.0, -7)]], [(53, .09)], .03)
play(z=Z, f=F)

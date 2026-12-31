"""Up the giant's arm and into its face, 3.5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="84", HIT="57", B="1.45,8.2,3.9")
from cast import *
W = lambda *p: Vector(p)
build_giant(); night((7, 57), moon=210); E1 = W(1.45, 8.15, 3.75)
G = [dict(f=1, at=(1.6, 9.6, 0.), turn=0., L=(62., 0.), R=(-30., 16.), tip=22., reach=(1.45, 1.)), dict(f=40, L=(58., 0.), tip=20.), dict(f=57, tip=6., L=(40., 10.)), dict(f=66, tip=-20., L=(30., 30.), R=(40., 40.), at=(1.7, 10.1, 0.), e="out"), dict(f=84, tip=-14.)]
up = lambda t: (lambda a, b: a.lerp(b, t))(cfist(1, G, -1) + W(-.05, .1, .62), cmat(1, G)["arm-1"] @ W(-2.2, 0, 4.1) + W(-.1, 0, .1))
Z = [dict(f=1, at=tuple(up(.02)), turn=212., run=1., lean=-14., face="grit", wind=.4), dict(f=34, at=tuple(up(.95)), e="lin"), dict(f=38, run=0., sq=.3, turn=170., lean=0.), dict(f=48, at=(.7, 6.9, 5.2), sq=-.15, turn=120., spin=-200., R=(.9, .3, 1.5), big=(1., 1.4), e="out"), dict(f=57, at=(1.0, 7.25, 3.0), spin=-360., turn=140., R=E1, L=(-.95, .3, .8), big=(1., 2.1), face="shout", sq=-.2, wind=.5, e="in"), dict(f=70, at=(.8, 6.8, 3.3), wind=.1), dict(f=84, at=(.4, 5.9, 2.2), sq=0., big=(1., 1.4))]
blast(E1 + W(-.05, -.2, .1), 57, 1.9, "mint", (-.2, -.9, .3), 130, 1100, 12); shatter(G, E1 + W(0, .3, 0), 57, 1.35, (-.5, -3.5, 1.)); trail(lambda q: Vector(pose(Z, q, ZB)[0]("at")) + W(0, 0, .9), 3, 58, .35, "mint", 8)
for t in (6, 14, 22, 30): k = up(t / 34); dust(tuple(k), t, 3, .5, .09, .3)
lamp("near", "POINT", (-1.5, 5.5, 3.2), "#4dffd0", .4, [(1, 60), (84, 60)])
shoot([[(1, (-3.6, 4.7, 1.7), (-.5, 7.6, 2.2), 50, 4.2, 9), (38, (-3.4, 5.2, 3.6), (-.35, 8.3, 4.1), 48, 4.2, 5)], [(39, (-1.0, 3.6, 2.2), (.9, 8.0, 4.0), 58, 4.6, -8), (57, (-.6, 4.3, 2.5), (1.1, 8.0, 3.9), 54, 4.2, -3), (84, (-1.3, 3.2, 1.9), (1.1, 8.4, 3.5), 60, 5.2, 2)]], [(57, .22)], .02)
play(z=Z, g=G)

"""Zado comes down between them and the house, 4 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="96", HIT="25", B="0,5.6,.2")
from cast import *
W = lambda *p: Vector(p)
P = W(0, 5.6, .06); night((25, 61), mint=60); blast(P + W(0, -.2, .3), 25, 1.5, "mint", (0, 0, 1), 120, 1100); stomp(P, 25, 2.2, "mint"); scar(P, 25, 1.7, "mint"); dust(P, 25, 22, 2.6, .24, .5, True); rocks(P, 25, 24, 2.6, 5.5)
Z = [dict(f=1, at=(0., 5.6, 19.), face="grit", lean=0., L=(-.95, .1, 1.6), R=(.6, -.6, .3), big=(1., 1.6), wind=0., sq=-.18), dict(f=25, at=(0., 5.6, 0.), e="lin", sq=.34, wind=.5), dict(f=33, sq=.3, R=(.55, -.75, .22), L=(-1., .2, 1.4), wind=-.3, lean=16.), dict(f=60, sq=.24, wind=0., lean=14.), dict(f=74, sq=-.04, lean=-3., L=(-.9, -.35, .95), R=(.9, -.45, 1.0), face="set", big=(1., 1.05), e="out"), dict(f=96, sq=0., lean=0.)]
at = lambda q: Vector(pose(Z, q, ZB)[0]("at")) + W(0, 0, 1); trail(at, 1, 27, .5, "mint", 7, (1, 0, 0)); trail(at, 1, 27, .3, "mint", 9, (.4, .9, 0)); lamp("comet", "POINT", (0, 5.0, 1.4), "#4dffd0", .3, [(1, 0), (14, 20), (25, 260), (50, 70), (96, 40)])
shoot([[(1, (1.3, -.8, .25), (0, 5.6, 7.4), 60, 12, 0), (18, (1.0, .6, .25), (0, 5.6, 4.6), 62, 7, 4)],
       [(19, (1.9, .7, .5), (0, 5.6, 1.9), 56, 5.2, -5), (25, (1.8, .9, .45), (0, 5.6, 1.1), 52, 5.0, -5), (58, (1.2, 1.7, .4), (0, 5.6, .95), 48, 4.1, -2)],
       [(59, (-1.3, 2.6, .28), (.05, 5.6, .9), 48, 3.2, 7), (96, (-.55, 2.9, .5), (.02, 5.6, 1.05), 42, 2.8, 3)]], [(25, .2)])
play(z=Z)

"""The stone one strikes the roof, 4 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="96", HIT="41", B="-.6,7.8,.2")
from cast import *
W = lambda *p: Vector(p)
build_giant(); night((3, 41), moon=200); P = W(-.6, 7.75, .05)
G = [dict(f=1, at=(1.55, 9.7, 0.), turn=0., L=(20., 0.), R=(10., 8.)), dict(f=28, L=(168., 4.), tip=-12., R=(-20., 14.), e="out"), dict(f=34, L=(172., 4.), tip=-14.), dict(f=41, L=(36., 0.), tip=40., reach=(1.5, 1.), R=(-50., 18.), e="in"), dict(f=66, tip=38.), dict(f=96, tip=26., L=(50., 0.), reach=(1.35, 1.))]
Z = [dict(f=1, at=(-.6, 7.3, 0.), turn=14., face="set"), dict(f=22, turn=150., face="grit"), dict(f=33, sq=.3, turn=60.), dict(f=41, at=(-.9, 5.3, 1.5), spin=130., sq=-.1, turn=20., L=(-1., -.2, 1.5), R=(1., -.2, 1.5), wind=.4, e="out"), dict(f=53, at=(-.7, 3.9, 0.), spin=360., sq=.28, wind=-.3, L=(-.9, -.3, .5), R=(.8, -.4, .9), e="in"), dict(f=62, at=(-.65, 3.6, 0.), sq=.2, e="out"), dict(f=78, turn=38., sq=0., face="set", wind=0., L=(-.85, -.4, 1.), R=(.85, -.5, 1.05)), dict(f=96)]
blast(P + W(0, -.7, .25), 41, 2.1, "hot", (0, 0, 1), 130, 1200, 0); stomp(P, 41, 2.6, "hot"); scar(P, 41, 2.4); rocks(P + W(0, -.6, 0), 41, 40, 3.2, 6.5, (.05, .22)); dust(P, 41, 30, 3.0, .32, .7, True); dust((-.7, 3.9, .05), 53, 8, .9, .13, .3, True)
shoot([[(1, (-1.7, 3.6, .4), (.2, 9.2, 2.5), 60, 4.6, -4), (30, (-1.3, 3.2, .3), (.2, 9.2, 3.2), 66, 5.0, -7), (41, (-.7, 1.6, .5), (-.1, 8.4, 2.0), 62, 4.6, 0), (62, (-.4, .5, .6), (-.25, 7.6, 1.8), 58, 3.6, 2), (96, (.2, .3, .75), (-.35, 7.2, 1.75), 54, 3.4, 4)]], [(41, .3), (53, .06)], .02)
play(z=Z, g=G)

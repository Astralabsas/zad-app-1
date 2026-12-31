"""The three stand on the family's roof, 4.5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="108", HIT="37", B="0,30,3")
from cast import *
W = lambda *p: Vector(p)
build_giant(); build_orb(); night((3, 37, 81), moon=220)
shoot([[(1, (1.5, 2.6, .2), (-.75, 6.6, .5), 44, 4.4, 8), (36, (1.1, 1.9, .45), (-.7, 6.7, 2.5), 50, 5.0, 4)],                # from the wet floor up his coat to the light in his head
       [(37, (-2.6, 1.4, .45), (.1, 8.4, 2.3), 60, 6.6, -6), (108, (1.0, .2, .8), (.05, 8.4, 2.55), 58, 7.0, 3)]], [(37, .05), (81, .06)], .02)
play(f=[dict(f=1, at=(-.75, 6.5, 0.), turn=6., L=(-.8, -.25, 1.6), R=(.7, -.15, 1.6)), dict(f=60, back=4., nod=0.), dict(f=76, L=(-.95, -.75, 2.15), nod=-8., back=-4., e="out"), dict(f=108, turn=14.)],
     g=[dict(f=1, at=(-.1, 10.8, 0.), turn=-6., L=(8., 6.), R=(8., 6.)), dict(f=60), dict(f=84, L=(60., 16.), R=(60., 16.), tip=8., e="out"), dict(f=108, tip=4.)],
     o=[dict(f=1, at=(1.35, 6.9, 1.9), turn=-14.), dict(f=60, at=(1.3, 6.7, 2.2)), dict(f=108, at=(1.25, 6.4, 2.1), turn=8., tilt=6.)])

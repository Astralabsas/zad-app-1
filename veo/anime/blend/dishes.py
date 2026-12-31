"""The three of them at the sink, 6 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="144", HIT="999", B="0,40,0")
from cast import *
W = lambda *p: Vector(p)
build_giant(); build_orb(); night((), door=80, moon=0, neon=0, rimk=60); sunrise(1, 1); wood = cel("wood", "#6a3d2a", "#a5683f", "#d79a62", "#ffd9a0", grain=.5, streak=(1, 9, 9)); chinam = cel("china", "#8fa6bd", "#dfe9f2", "#ffffff", "#ffffff", gloss=.3, rough=.1); foam = cel("foam", "#a9d4e6", "#e9f8ff", "#ffffff", "#ffffff", lit=.1)
block("top", (-1.9, 5.6, .86), (2.1, 6.4, .98), wood); [block(f"tl{i}", (x, y, 0), (x + .12, y + .12, .86), wood) for i, (x, y) in enumerate(((-1.8, 5.65), (1.88, 5.65), (-1.8, 6.2), (1.88, 6.2)))]
plate_ = lambda n, p, r=.2: loft(n, [(p[0], p[1], p[2], r * .5, r * .5), (p[0], p[1], p[2] + .012, r * .62, r * .62), (p[0], p[1], p[2] + .04, r, r), (p[0], p[1], p[2] + .046, r * .97, r * .97)], chinam, 28, .008)
for i in range(13): plate_(f"st{i}", (1.6 + .015 * math.sin(i * 2.3), 5.95 + .015 * math.cos(i * 1.7), .98 + i * .042))
for i in range(5): plate_(f"su{i}", (-1.6, 5.95, .98 + i * .042), .17)
drum("tub", (-.05, 5.98, .98), .52, .26, metal, .014, 48); R = random.Random(2); suds = [smooth(solid(f"sud{i}", R.uniform(.05, .14), foam, .05, 3, .05)) for i in range(46)]; sp = [(R.uniform(0, 6.28), R.uniform(0, .5), R.uniform(0, 1), i > 33, R.uniform(0, 60)) for i in range(46)]
held = plate_("held", (0, 0, 0), .22)
def wash(q):
    for o, (a, r, z, up, t) in zip(suds, sp): u = ((q + t) % 60) / 60; o.location = (-.05 + math.cos(a) * r, 5.98 + math.sin(a) * r, 1.27 + .1 * z * (1 - r)) if not up else (-.05 + math.cos(a) * r + .15 * math.sin(q * .1 + a), 5.7 + math.sin(a) * .3, 1.35 + u * 1.5); o.scale = (1,) * 3 if not up else (.45 * (1 - u ** 6),) * 3
    p = fhand(q, F, "L") + W(.12, -.12, .1); held.location = p; held.rotation_mode = "XYZ"; held.rotation_euler = (1.25, .25 * math.sin(q * .5), .2)
TICK.append(wash)
F = [dict(f=1, at=(-.15, 7.0, 0.), turn=2., back=-12., L=(-.3, -.85, 1.75), R=(.18, -.95, 1.72), nod=10.)] + [dict(f=f, R=(.05 + .16 * (i % 2), -.95 - .03 * (i % 2), 1.62 + .16 * ((i // 2) % 2))) for i, f in enumerate(range(7, 98, 6))] + [dict(f=108, turn=16., nod=-6., back=-2.), dict(f=144)]
O = [dict(f=1, at=(-1.55, 6.9, 1.75), turn=14., size=.62), dict(f=60, at=(-1.5, 6.9, 1.85)), dict(f=73, at=(-1.1, 7.0, 2.75), turn=6., e="cut"), dict(f=144, at=(-1.1, 7.0, 2.65))]
G = [dict(f=1, at=(1.6, 7.9, 0.), turn=-8., size=.46, L=(48., -8.), R=(48., -8.), tip=10.)] + [dict(f=f, L=(48. + 8 * (i % 2), -8.), R=(56. - 8 * (i % 2), -8.)) for i, f in enumerate(range(11, 100, 10))] + [dict(f=112, turn=-20., tip=0.), dict(f=144)]
Z = [dict(f=1, at=(0., far_ := -30., 0.), face="smile", aura=0.), dict(f=73, at=(-.55, 4.0, 0.), turn=-14., face="smile", L=(-.7, -.6, .85), R=(.7, -.6, .85), e="cut"), dict(f=88, sq=.08), dict(f=98, sq=-.06, turn=10., R=(1.05, -.2, 1.45), open=(0, 1), e="out"), dict(f=120, sq=.02), dict(f=144, turn=2.)]
lamp("face", "AREA", (-1.8, 1.8, 3.0), "#ffe2c0", 2.4, [(1, 110), (144, 110)]).rotation_euler = (1.0, 0, -.4)
shoot([[(1, (1.5, 1.7, 1.5), (.5, 6.4, 1.6), 50, 3.2, 3), (72, (-1.0, 1.7, 1.6), (-.3, 6.6, 1.75), 54, 3.7, -2)], [(73, (.3, -.9, 1.3), (0, 5.6, 1.5), 56, 4.2, 2), (144, (.1, -.5, 1.3), (0, 5.6, 1.55), 55, 3.8, 0)]], 0, .01)
play(z=Z, f=F, o=O, g=G)

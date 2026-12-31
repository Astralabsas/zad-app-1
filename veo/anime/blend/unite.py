"""Three become one, 5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="120", HIT="53", B="0,9.5,3")
from cast import *
W = lambda *p: Vector(p)
build_giant(True); build_orb(); night((9, 53, 83), door=80, moon=120); C = W(0, 9.4, 3.2)
F = [dict(f=1, at=(-1.5, 7.6, 0.), turn=25., L=(-1., -.4, 2.0), R=(1., -.4, 2.0)), dict(f=20, at=(-1.4, 7.6, .4), back=14., L=(-1.1, -.2, 2.9), R=(1.1, -.2, 2.9), blow=.3), dict(f=51, at=(-.1, 9.2, 1.9), turn=300., back=30., blow=1., e="in")]
O = [dict(f=1, at=(1.4, 7.2, 1.9)), dict(f=20, at=(1.5, 7.4, 2.9), size=1.), dict(f=51, at=(.1, 9.2, 3.3), turn=300., size=.45, e="in")]
G = [dict(f=1, at=(0., 9.9, 0.), turn=0., tip=26., L=(30., 6.), R=(30., 6.), lift=-.5), dict(f=53), dict(f=78, tip=-8., L=(20., 50.), R=(20., 50.), lift=0., e="out"), dict(f=90, L=(155., 26.), R=(155., 26.), tip=-12., e="out"), dict(f=120, L=(160., 22.), R=(160., 22.), tip=-6.)]
vor = [torus(f"vor{i}", 1, .035, hue("violet")) for i in range(6)]
gem = smooth(egg("gem", (0, 0, 0), (1, 1, 1), hue("violet"), line=0)); gs = [x for x, _, _ in GROUP]
blast(C, 53, 3.6, "violet", (0, -1, .15), 160, 2600, 0, 12); stomp((0, 9.2), 53, 4.5, "violet"); scar((0, 9.0), 53, 3.4, "violet"); rocks((0, 8.4, 0), 53, 34, 3.4, 7, (.06, .24)); dust((0, 8.9, .05), 53, 30, 3.6, .36, .9, True); stomp((0, 9.0), 91, 3.6, "violet")
lamp("core", "POINT", (0, 7.6, 3.4), "#9a4dff", .6, [(1, 30), (30, 160), (52, 700), (53, 1500), (62, 420), (90, 260), (120, 260)]); lamp("under", "POINT", (0, 7.0, .4), "#ff5a3c", .5, [(1, 0), (60, 0), (76, 160), (120, 160)])
def also(q):
    hide(gs, q < 53); hide([x for x, _ in V] + [x for x, _ in ORB], q >= 53); gem.hide_render = not 25 <= q < 57; s = .1 + 1.0 * max(0, (q - 25) / 28) ** 1.6; gem.location = C; gem.scale = (s,) * 3
    for i, o in enumerate(vor): a = q * .11 + i; r = (.9 + i * .95) * (1 + .05 * math.sin(q * .5 + i)); o.location = (0, 10.5, 9.6 - i * .28); o.rotation_quaternion = Vector((.12 * math.cos(a), -.34 + .1 * math.sin(a), 1)).to_track_quat("Z", "Y"); o.scale = (r, r, .7)
shoot([[(1, (.9, 1.5, .5), (0, 8.2, 2.0), 58, 6.4, -5), (52, (.2, 2.4, .7), (0, 9.2, 3.0), 60, 6.8, 3)], [(53, (-1.3, 3.2, .3), (0, 9.2, 1.4), 66, 6, -6), (66, (-1.0, 3.0, .3), (0, 9.2, 1.6), 64, 6, -4), (120, (.9, 2.4, .4), (0, 9.6, 3.7), 70, 7.2, 4)]], [(53, .3), (91, .1)], .02)
play(f=F, o=O, g=G, also=also)

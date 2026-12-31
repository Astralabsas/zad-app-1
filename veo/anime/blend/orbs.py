"""The pale one's shards against his shield, 4 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="96", HIT="71", B="0,6.4,1.7")
from cast import *
W = lambda *p: Vector(p)
build_orb(); night((21, 71), door=120, mint=60); SH = W(0, 5.2, 1.0); R = random.Random(5)
O = [dict(f=1, at=(.15, 8.6, 2.2), turn=0., size=1.15), dict(f=20, at=(.1, 8.4, 2.7), tilt=-8.), dict(f=60, at=(.05, 8.0, 2.4), tilt=8.), dict(f=71, tilt=0.), dict(f=84, at=(.9, 11.2, 4.2), tilt=-40., turn=80., e="out"), dict(f=96, at=(1.0, 11.6, 3.8))]
Z = [dict(f=1, at=(0., 4.7, 0.), turn=150., face="set"), dict(f=17, turn=158., sq=.15, face="grit"), dict(f=23, L=(-.35, -1.0, 1.3), R=(.35, -1.0, 1.3), open=(1, 1), sq=.08, wind=.2, e="out"), dict(f=58, at=(0., 4.35, 0.), lean=-6., sq=.18), dict(f=66, sq=.26, L=(-.5, -.75, 1.1), R=(.5, -.75, 1.1), at=(0., 4.4, 0.)), dict(f=71, at=(0., 5.0, 0.), lean=10., sq=-.14, L=(-.3, -1.15, 1.35), R=(.3, -1.15, 1.35), big=(1.35, 1.35), face="shout", wind=.5, e="in"), dict(f=96, wind=.1, sq=0.)]
sh = []; tg = []
for i in range(34): a = R.uniform(0, 6.28); r = R.uniform(.7, 2.2); t = 21 + i * 1.35; d = W(math.cos(a), 0, math.sin(a) * .8); q = SH + (W(.15, 8.2, 2.6) + d * r - SH).normalized() * 1.22; sh.append((W(.15, 8.2, 2.6) + d * r, q, on2(int(t) - 6), on2(int(t) + 3))); tg.append((q, on2(int(t) + 3)))
spikes(sh)
for i, (p, t) in enumerate(tg):
    if i % 2 == 0: blast(p, t, .34, "violet", None, 22, 260, 0, 5)
m, N, L, S = mat("shield"); fz = N("LayerWeight", Blend=.5); r = N("ValToRGB"); r.color_ramp.interpolation = "CONSTANT"; e = r.color_ramp.elements; e.new(.5); e.new(.5)
for k, p, v in zip(e, (0, .45, .7, .88), (.05, .16, .34, .9)): k.position = p; k.color = (v, v, v, 1)
L(fz.outputs["Facing"], r.inputs[0]); x = N("MixShader"); L(r.outputs[0], x.inputs[0]); L(N("BsdfTransparent").outputs[0], x.inputs[1]); L(N("Emission", Color=lin("#7dffe0"), Strength=1.25).outputs[0], x.inputs[2]); L(x.outputs[0], S)
bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=28, radius=1); so = smooth(bpy.context.object); so.data.materials.append(m); so.visible_shadow = False; show(so, 21, 85)
def also(q): g = 1 - math.exp(-max(0, q - 20) / 3); k = 1 + 2.6 * (1 - math.exp(-max(0, q - 71) / 5)) if q >= 71 else 1; so.location = SH + W(0, -.45, 0); so.scale = (1.35 * g * k * (1 + .02 * math.sin(q * 2.1)) + .001,) * 3
blast((.1, 7.4, 2.0), 71, 1.8, "mint", (0, -1, .1), 120, 1000, 6); stomp((0, 5), 71, 2.2, "mint"); rocks((0, 5.6, 0), 71, 14)
lamp("sh", "POINT", (0, 4.6, 1.6), "#4dffd0", .5, [(1, 10), (20, 20), (24, 120), (70, 120), (71, 320), (96, 40)]); lamp("vi", "POINT", (.1, 7.4, 3.0), "#9a4dff", .5, [(1, 60), (30, 200), (71, 160), (84, 30), (96, 30)])
shoot([[(1, (1.3, 1.2, .5), (.1, 7.2, 2.0), 52, 7.2, -6), (22, (1.0, 1.4, .6), (.1, 6.6, 1.8), 54, 4.6, -4), (44, (.2, 1.3, .7), (.05, 6.2, 1.7), 52, 3.8, 0)], [(45, (-1.5, 8.0, 1.2), (.0, 4.8, 1.05), 50, 3.5, 7), (70, (-.7, 7.8, 1.0), (0, 4.8, 1.05), 46, 3.2, 4)], [(71, (2.7, 3.2, .8), (.1, 6.6, 1.8), 62, 4.2, -9), (96, (2.2, 2.6, .7), (.3, 7.4, 2.0), 58, 4.0, -4)]], [(71, .2)], .025)
play(z=Z, o=O, also=also)

# blender -b -P world.py -- OUT_DIR ASSETS VIEW pct samples   Zado and his family at home: a calm morning, one world, three lenses (home, cook, garden).
import bpy, sys, os, math, glob
import numpy as np
from mathutils import Vector, Matrix
A = sys.argv[sys.argv.index("--") + 1:]; OUT, AS, VIEW = A[:3]; PCT, SPP = int(A[3]), int(A[4])
g = np.random.default_rng(11); K = 6.6
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; C = S.collection
def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]; return tuple(v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4 for v in c) + (1,)
def mat(name, c="#808080", rough=.5, coat=0, sss=0, attr=None, trans=0, emit=0):
    m = bpy.data.materials.new(name); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(c); b.inputs["Roughness"].default_value = rough; b.inputs["Coat Weight"].default_value = coat; b.inputs["Coat Roughness"].default_value = .03
    b.inputs["Subsurface Weight"].default_value = sss; b.inputs["Subsurface Radius"].default_value = (1, .5, .3); b.inputs["Subsurface Scale"].default_value = .12
    b.inputs["Emission Color"].default_value = lin(c); b.inputs["Emission Strength"].default_value = emit; src = None
    if attr: a = n.new("ShaderNodeAttribute"); a.attribute_name = attr; src = a.outputs["Color"]; l.new(src, b.inputs["Base Color"])
    if trans:
        t, x = n.new("ShaderNodeBsdfTranslucent"), n.new("ShaderNodeMixShader"); x.inputs[0].default_value = trans; t.inputs[0].default_value = lin(c)
        if src: l.new(src, t.inputs[0])
        l.new(b.outputs[0], x.inputs[1]); l.new(t.outputs[0], x.inputs[2]); l.new(x.outputs[0], n["Material Output"].inputs[0])
    return m
def mesh(name, V, F, m, col=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(map(int, f)) for f in F]); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); me.materials.append(m)
    if col is not None: a = me.color_attributes.new("col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[col, np.ones(len(col))].astype("f4").ravel())
    o = bpy.data.objects.new(name, me); C.objects.link(o); return o
def gridF(nu, nv, wrap):
    return [(i * nv + j, (i + 1) % nu * nv + j, (i + 1) % nu * nv + j + 1, i * nv + j + 1) for i in range(nu if wrap else nu - 1) for j in range(nv - 1)]
def tube(pts, r, m):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = 1; cu.bevel_resolution = 6; cu.use_fill_caps = True; sp = cu.splines.new("NURBS"); sp.points.add(len(pts) - 1); sp.use_endpoint_u = True; sp.order_u = 4
    for q, p, k in zip(sp.points, pts, np.broadcast_to(r, len(pts))): q.co = (*map(float, p), 1); q.radius = float(k)
    o = bpy.data.objects.new("t", cu); C.objects.link(o); cu.materials.append(m); return o

from mathutils import Euler
def H(x, y): x, y = np.asarray(x, float), np.asarray(y, float); r = np.hypot(x, (y - 4) * .9); f = np.clip((r - 9) / 14, 0, 1); f = f * f * (3 - 2 * f); return f * (1.6 + 1.1 * np.sin(x * .13 + 1.2) + .9 * np.sin(y * .10 + x * .06)) + .055 * np.maximum(y - 22, 0)
def on(x, y, z=0): return np.array([x, y, float(H(x, y)) + z])
PROF = np.array([[.001, .07], [.32, .07], [.66, .13], [.90, .25], [1.02, .43], [1.065, .66], [1.06, .90], [.99, 1.18], [.845, 1.47], [.62, 1.73], [.33, 1.93], [.001, 2.0]])
def cat(p, n):
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); o = []
    for t in np.linspace(0, len(p) - 1.0001, n):
        i = int(t); u = t - i; a, b, c, d = q[i:i + 4]; o.append(.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    o = np.array(o); o[:, 0] = np.maximum(o[:, 0], .001); return o
SP = cat(PROF, 120); DEP = .95
def ballT(nu=40, nv=22): T, Q = np.meshgrid(np.linspace(0, 2 * np.pi, nu, endpoint=False), np.linspace(-np.pi / 2 + .01, np.pi / 2 - .01, nv), indexing="ij"); return np.stack([np.cos(T) * np.cos(Q), np.sin(T) * np.cos(Q), np.sin(Q)], -1).reshape(-1, 3), np.array(gridF(nu, nv, True))
B, BF = ballT(); LB, LBF = ballT(14, 9)
def E(r): return np.array(Euler(r).to_matrix())
def ell(p, s, m, r=(0, 0, 0)): return mesh("e", B * s @ E(r).T + np.array(p, float), BF, m)
def many(name, V, F, P, R, s, m, col=None):   # one mesh out of many copies; col is one colour per copy
    n = len(P); W = np.einsum("nij,nvj->nvi", R, V[None] * s[:, None]) + P[:, None]; FF = (F[None] + (np.arange(n) * len(V))[:, None, None]).reshape(-1, F.shape[1]); return mesh(name, W.reshape(-1, 3), FF, m, None if col is None else np.repeat(col, len(V), 0))
def lathe(pr, at, m, r=(0, 0, 0), k=1.0, n=48, sm=True): p = cat(np.array(pr, float), n) if sm else np.array(pr, float); n = len(p); t = np.linspace(0, 2 * np.pi, 64, endpoint=False); V = np.stack([np.outer(np.cos(t), p[:, 0]), np.outer(np.sin(t), p[:, 0]), np.tile(p[:, 1], (64, 1))], -1).reshape(-1, 3); return mesh("l", V * k @ E(r).T + np.array(at, float), gridF(64, n, True), m)
def box(c, s, m, bevel=.05, r=(0, 0, 0)):
    V = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]) * s; o = mesh("b", V, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], m); o.location = c; o.rotation_euler = r; b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 5; return o
WOOD, WOODL, CREAM, WHITE, BLACK, GLOW, STONE = mat("wood", "#7B4B2B", .7), mat("woodl", "#C08A55", .65), mat("cream", "#F7E8CC", .85), mat("white", "#FFFDF6", .6, sss=.2), mat("black", "#161B22", .3, .4), mat("glow", "#FFC867", emit=5), mat("stone", "#C9BEA8", .85)
RED, ORANGE, GREEN = mat("tomato", "#E2432F", .25, .5, .2), mat("carrot", "#F28A2E", .5, 0, .2), mat("green", "#4FA548", .5, .2, .2)

# ---------- the family, from the app's own wardrobe (companion_catalog.dart): same body, own colour, build and crest ----------
FAM = dict(zado=("#4ED8A2", "#1E9D6E", 1, 1), fella=("#FFC2D6", "#E77FA6", 1, 1), felfool=("#F25B46", "#B32A1C", .92, 1.1), toota=("#A881FF", "#6A45C4", 1, 1), maamoul=("#EBC793", "#B5874A", 1.12, .88))
def skin(x, z, off=0): r = np.interp(z, SP[12:, 1], SP[12:, 0]); return np.array([x, -math.sqrt(max(r * r - x * x, 1e-6)) * DEP - off, z])
def who(name, at, k=1.0, yaw=0, arms=(0, 0), lean=0, eyes="happy"):
    before = set(S.objects); c1, c0, wx, hz = FAM[name]; G1, G0 = np.array(lin(c1)[:3]), np.array(lin(c0)[:3]); G2 = G1 * .45 + .55 * np.array([1, .98, .93]); pk = np.array(lin("#FF8DA0")[:3]) if name != "felfool" else np.array(lin("#FFB199")[:3])
    m = mat(name, rough=.52, coat=.12, sss=.22, attr="col"); b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Coat Roughness"].default_value = .3; b.inputs["Sheen Weight"].default_value = .35; b.inputs["Sheen Roughness"].default_value = .45; b.inputs["Subsurface Radius"].default_value = (.6, .6, .5)
    t = np.linspace(0, 2 * np.pi, 160, endpoint=False); V = np.stack([np.outer(np.cos(t), SP[:, 0]), np.outer(np.sin(t), SP[:, 0]) * DEP, np.tile(SP[:, 1], (160, 1))], -1).reshape(-1, 3); x, y, z = V.T; f = (y < 0)[:, None]
    h = np.clip(z / 1.1, 0, 1)[:, None]; c = G0 * (1 - h) * .55 + G1 * (1 - (1 - h) * .55); q = np.exp(-((x / .62) ** 2 + ((z - .42) / .36) ** 2))[:, None] * f * .5; c = c * (1 - q) + G2 * q
    for s in (-1, 1): q = np.exp(-(((x - s * .57) / .16) ** 2 + ((z - .74) / .095) ** 2))[:, None] * f * .62; c = c * (1 - q) + pk * q
    mesh("body", V, gridF(160, len(SP), True), m, c); lim = lambda p, s, r=(0, 0, 0): mesh("limb", B * s @ E(r).T + np.array(p, float), BF, m, np.tile(G1 * .86 + G0 * .14, (len(B), 1)))
    for s in (-1, 1):
        lim((s * .42, -.20, .09), (.25, .32, .115)); up = arms[s > 0]; lim((s * (1.06 + .08 * up), -.30 - .25 * abs(up), .68 + .45 * up), (.165, .155, .26), (.3 * up, s * (-.6 + 1.2 * up), 0))
        if eyes == "happy": tube([skin(s * .325 + .15 * math.cos(a), .95 + .175 * math.sin(a), .010) for a in np.linspace(.15, math.pi - .15, 9)], .034, BLACK)
        else: p = skin(s * .325, 1.0, -.012); ell(p, (.088, .042, .118), BLACK, (.1, 0, s * .28)); ell(skin(s * .325 + .03, 1.045, .035), (.03, .012, .036), WHITE); ell(skin(s * .325 - .03, .95, .035), (.014, .008, .016), WHITE)
        tube([skin(s * .34 + .08 * math.cos(a), 1.225 + .05 * math.sin(a), .004) for a in np.linspace(.3, math.pi - .3, 6)], .012, BLACK)
    n = 21; xs = np.linspace(-.125, .125, n); P = [skin(x, .80 - f_ * .155 * math.sqrt(max(1 - (x / .1251) ** 2, 0)), .008) for f_ in np.linspace(0, 1, 8) for x in xs]; mesh("mouth", P, [(j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1, j * n + i + 1) for j in range(7) for i in range(n - 1)], mat("mouth", "#6A1622", .45)); ell(skin(0, .683, .003), (.07, .014, .032), mat("tongue", "#FF7A93", .4, .3, .2), (-.1, 0, 0))
    if name == "zado":
        tube([(0, 0, 1.93), (.01, 0, 2.10), (0, 0, 2.27)], (.042, .034, .030), mat("stem", "#2F8F4C", .5)); lf = mat("leaf", "#55C765", .42, .15, 0, None, .35)
        for s in (-1, 1): U, W = np.meshgrid(np.linspace(0, 1, 40), np.linspace(-1, 1, 21), indexing="ij"); wd = .125 * np.sin(np.pi * np.clip(U, .001, .999) ** .8) ** .7; V = np.stack([s * U * .46, W * wd, .20 * np.sin(U * 2.3) + .05 * np.abs(W) - .02], -1).reshape(-1, 3) + [0, 0, 2.27]; mesh("leaf", V, gridF(40, 21, False), lf)
    if name == "fella":   # a jasmine flower over one ear
        for i in range(5): a = i * 2 * math.pi / 5 + .3; ell((.30 + .17 * math.cos(a), -.42, 1.86 + .17 * math.sin(a) * .9), (.14, .045, .10), WHITE, (-.5, -a, 0))
        ell((.30, -.48, 1.86), (.07, .05, .07), mat("pollen", "#F6C445", .6))
    if name == "felfool": lathe([[.001, .10], [.20, .06], [.34, -.05], [.36, -.09]], (0, 0, 1.93), GREEN); tube([(0, 0, 1.98), (.02, 0, 2.16), (.12, 0, 2.30), (.27, 0, 2.30), (.30, 0, 2.20)], (.075, .06, .05, .045, .04), GREEN)
    if name == "toota": be = mat("beret", "#F6B93B", .85); lathe([[.001, .27], [.35, .25], [.62, .13], [.64, .03], [.45, -.06], [.40, -.08]], (.06, 0, 1.76), be, (0, .16, 0)); tube([(.10, 0, 2.02), (.12, 0, 2.14)], (.035, .03), be)
    if name == "maamoul":
        lathe([[.001, .02], [.33, -.05], [.60, -.24], [.78, -.44], [.80, -.50]], (0, 0, 2.03), WHITE)
        for s in (-1, 1): tube([skin(s * .325 + .19 * math.cos(a), 1.0 + .19 * math.sin(a), .035) for a in np.linspace(0, 2 * math.pi, 24)], .014, mat("gold", "#B98A3A", .3, .5))
        tube([skin(-.13, 1.02, .045), skin(0, 1.05, .05), skin(.13, 1.02, .045)], .012, WOOD)
    e = bpy.data.objects.new(name, None); C.objects.link(e)
    for o in set(S.objects) - before - {e}: o.parent = e
    e.location, e.scale, e.rotation_euler = at, (k * wx, k * (wx + hz) / 2, k * hz), (0, lean, yaw); return e
HAZE = []
def plume(at, n, r0, r1, rise, drift, a0, c="#FFFFFF"):   # steam and chimney smoke: soft discs that always face the lens
    m = bpy.data.materials.new("puff"); m.use_nodes = True; nn, l = m.node_tree.nodes, m.node_tree.links; nn.remove(nn["Principled BSDF"]); a, t, e, x = (nn.new("ShaderNode" + k) for k in ("Attribute", "BsdfTransparent", "Emission", "MixShader")); a.attribute_name = "col"; e.inputs[0].default_value = lin(c); e.inputs[1].default_value = .85; l.new(a.outputs["Fac"], x.inputs[0]); l.new(t.outputs[0], x.inputs[1]); l.new(e.outputs[0], x.inputs[2]); l.new(x.outputs[0], nn["Material Output"].inputs[0])
    for i in range(n):
        u = i / max(n - 1, 1); R = np.linspace(0, 1, 14); T = np.linspace(0, 2 * np.pi, 32, endpoint=False); al = a0 * (1 - u) ** .8 * min(1, u * 6 + .3) * np.exp(-(R * 2.1) ** 2) * (1 - R ** 4); V = np.stack([np.outer(np.cos(T), R), np.outer(np.sin(T), R), np.zeros((32, 14))], -1).reshape(-1, 3) * (r0 + (r1 - r0) * u)
        o = mesh("puff", V, gridF(32, 14, True), m, np.repeat(np.tile(al, 32)[:, None], 3, 1)); o.location = np.array(at) + [drift * u ** 1.5 + r0 * .5 * math.sin(i * 1.7), i * .01, rise * u]; o.visible_shadow = False; HAZE.append(o)

# ---------- who does what this morning ----------
SPOTS = [(0, 0, 1.45)]
who("zado", on(0, 0), 1.0, .05, (0.15, 1.0), .03, "open")
POT = on(3.75, .25); who("fella", on(2.30, 1.55), .95, .22, (.1, .95), .03); SPOTS += [(3.75, .25, 1.15), (2.30, 1.55, 1.2)]
who("felfool", on(-2.45, .95), .84, -.26, (.55, .1), -.04); SPOTS += [(-2.45, .95, 1.1)]
SW = np.array([4.35, 6.2, 1.25]); who("toota", SW + [0, 0, .12], .72, -.45, (.75, .75), 0, "open")
who("maamoul", on(-2.55, 7.0, .72), .86, .35, (.1, .3))
# the pot on its fire, a wooden spoon, bread and vegetables on a low table
for i in range(9): a = i * 2 * math.pi / 9; ell(POT + [.60 * math.cos(a), .60 * math.sin(a), .12], (.23, .19, .17), STONE, (0, 0, a))
for a in (.3, 1.4, 2.5): tube([POT + [-.55 * math.cos(a), -.55 * math.sin(a), .12], POT + [.55 * math.cos(a), .55 * math.sin(a), .16]], .075, WOOD)
fl = mat("flame", "#FF8A24", emit=2.0)
for i in range(9): a = i * .7; lathe([[.001, 0], [.09, .05], [.10, .14], [.045, .28], [.001, .40]], POT + [.28 * math.cos(a), .28 * math.sin(a), .14], fl, (.12 * math.sin(i), .12 * math.cos(i), 0), .8 + .3 * math.sin(i * 2.1), 20)
pot = mat("pot", "#D8432F", .22, .8); lathe([[.001, 0], [.42, .01], [.62, .12], [.70, .40], [.66, .72], [.70, .78], [.64, .78], [.60, .70], [.60, .55]], POT + [0, 0, .42], pot); lathe([[.001, .015], [.3, .015], [.62, 0]], POT + [0, 0, 1.06], mat("soup", "#F2A13C", .2, .8, .3))
for i in range(11): a = i * 2.4; r = .12 + .038 * i; ell(POT + [r * math.cos(a), r * math.sin(a), 1.09], (.075, .07, .05), (RED, GREEN, ORANGE)[i % 3])
for s in (-1, 1): tube([POT + [s * .66, -.16, .98], POT + [s * .88, -.12, 1.0], POT + [s * .88, .12, 1.0], POT + [s * .66, .16, .98]], .045, pot)
tube([POT + [-.05, .0, 1.02], POT + [-.24, .22, 1.40], POT + [-.46, .46, 1.80]], (.05, .036, .045), WOODL)
plume(POT + [0, 0, 1.2], 14, .26, .60, 1.7, .5, .22)
TB = on(5.55, .35); box(TB + [0, 0, .62], (1.7, .95, .10), WOODL, .04, (0, 0, -.12)); SPOTS += [(5.55, .35, 1.1)]
for x in (-.7, .7):
    for y in (-.32, .32): tube([TB + [x, y, 0], TB + [x * .95, y * .95, .6]], .055, WOOD)
bread = mat("bread", "#D99A4E", .7, 0, .2); ell(TB + [-.42, .08, .80], (.34, .20, .16), bread, (0, 0, .3)); [tube([TB + [-.55 + .13 * i, -.08, .90], TB + [-.52 + .13 * i, .08, .965], TB + [-.47 + .13 * i, .22, .90]], .014, CREAM) for i in range(3)]
for x, y, r in ((.12, -.12, .13), (.36, -.2, .12), (.26, .06, .12)): ell(TB + [x, y, .67 + r * .9], (r, r, r * .88), RED); ell(TB + [x, y, .67 + r * 1.8], (.05, .05, .015), GREEN)
lathe([[.001, 0], [.16, .01], [.26, .16], [.28, .22], [.25, .22], [.2, .12]], TB + [.62, .12, .67], mat("bowl", "#7FB8D6", .3, .6)); [ell(TB + [.62 + .09 * math.cos(i * 2.1), .12 + .09 * math.sin(i * 2.1), .87], (.075, .075, .07), ORANGE) for i in range(3)]
# the vegetable bed, the watering can and a fence
soilm = mat("bed", "#5A3A22", .95)
for r in range(3): y = -.75 + r * .95; V = B * [1.55, .36, .17] + 0; V = V + .02 * np.sin(V @ np.array([[23, 7, 3], [5, 19, 11], [9, 13, 27.]])); mesh("row", V + on(-4.75, y, .02), BF, soilm)
SPOTS += [(-4.0, y, .8) for y in (-.7, .2, 1.1)] + [(-5.4, y, .95) for y in (-.7, .2, 1.1)]
for i in range(6): lathe([[.001, -.25], [.07, -.05], [.115, .08], [.08, .15], [.001, .16]], on(-6.0 + .5 * i, -.80, .15), ORANGE)
for i in range(4): p = on(-5.85 + .72 * i, 1.15, .1); tube([p, p + [0, 0, 1.35]], .03, WOODL); [ell(p + [.17 * math.cos(j * 2.2 + i), -.12 + .1 * math.sin(j * 2.2), .40 + .24 * j], (.115, .115, .105), RED) for j in range(4)]
can = mat("can", "#5FA9C9", .3, .6); CN = on(-3.62, .25, .72); q = (0, -.45, .2); M = lambda p: CN + np.array(p) @ E(q).T
lathe([[.001, 0], [.25, .0], [.27, .06], [.25, .40], [.20, .46], [.14, .46]], CN, can, q); tube([M((-.2, 0, .1)), M((-.42, 0, .26)), M((-.62, 0, .50))], (.06, .045, .04), can); lathe([[.001, .06], [.1, .05], [.05, -.05]], M((-.64, 0, .53)), can, (0, -1.0, .2)); tube([M((.1, 0, .46)), M((.3, 0, .62)), M((.46, 0, .36)), M((.26, 0, .1))], .03, can)
wt = mat("water", "#D9F3FF", .05, 1, emit=.35); n = 90; u = g.random(n); st = M((-.70, 0, .56)); P = st + np.c_[-.62 * u + g.normal(0, .035, n), g.normal(0, .06, n) * (1 + u), -.95 * u ** 2 + .05 * u]; many("drops", LB, LBF, P[P[:, 2] > .1], np.tile(np.eye(3), ((P[:, 2] > .1).sum(), 1, 1)), np.tile([.013, .013, .030], ((P[:, 2] > .1).sum(), 1)), wt)
for i in range(13): x = -7.6 + .42 * i; box(on(x, 2.45, .48 + .03 * math.sin(i * 2)), (.17, .06, .95), CREAM, .03, (0, .04 * math.sin(i * 3.1), 0))
for z in (.32, .70): box(on(-5.1, 2.50, z), (5.5, .05, .10), CREAM, .02)
bk = on(-1.75, -.85); lathe([[.001, 0], [.36, .01], [.47, .30], [.50, .36], [.45, .36], [.42, .28]], bk, mat("wicker", "#B98146", .85)); SPOTS += [(-1.75, -.85, .75)]; tube([bk + [-.46, 0, .34], bk + [-.3, 0, .75], bk + [.3, 0, .75], bk + [.46, 0, .34]], .035, WOOD)
for i in range(9): a = i * 2.4; r = .09 * math.sqrt(i) * 1.15; ell(bk + [r * math.cos(a), r * math.sin(a), .38 - .02 * r], (.13, .13, .12), (RED, ORANGE, GREEN)[i % 3 if i % 3 < 2 or i > 5 else 0])

# ---------- the house: plaster, bent beams, a hand-laid roof, lit windows ----------
HO = on(-1.3, 11.0); hx = lambda x, y, z: HO + np.array([x, y, z]); SPOTS += [(-3.6, 11, 3.0), (-1.3, 11, 3.0), (1.0, 11, 3.0), (-1.3, 8.0, 1.0)]
pl = mat("plaster", "#FBEBCB", .9); nn, ll = pl.node_tree.nodes, pl.node_tree.links; no, bu = nn.new("ShaderNodeTexNoise"), nn.new("ShaderNodeBump"); no.inputs["Scale"].default_value = 3.5; no.inputs["Detail"].default_value = 6; bu.inputs["Strength"].default_value = .22; ll.new(no.outputs[0], bu.inputs["Height"]); ll.new(bu.outputs[0], nn["Principled BSDF"].inputs["Normal"])
box(hx(0, 0, 1.55), (6.0, 4.4, 3.3), pl, .28)
RY = lambda v: -2.85 * (1 - v); RZ = lambda v, x: 2.75 + 3.0 * v ** 1.18 + .10 * (x / 3.4) ** 2 * (1 + v)
X, Vv = np.meshgrid(np.linspace(-3.45, 3.45, 30), np.linspace(0, 1, 20), indexing="ij")
for s in (1, -1): mesh("roof", np.stack([X + HO[0], s * RY(Vv) + HO[1], RZ(Vv, X) - .10 + HO[2]], -1).reshape(-1, 3), gridF(30, 20, False), mat("under", "#8A3B22", .9))
P, R_, sc, co = [], [], [], []; base = [np.array(lin(h)[:3]) for h in ("#BE6248", "#CB7656", "#A9543F", "#D48D68", "#9C5644")]
for r in range(17):
    v = r / 16.5
    for i in range(27): x = -3.5 + 7.0 * (i + .5 * (r % 2)) / 26.5 + g.normal(0, .02); P.append(hx(x, RY(v) - .03, RZ(v, x) + .02)); R_.append(E((math.atan2(3.54 * v ** .18, 2.85) - .16 + g.normal(0, .04), g.normal(0, .05), 0))); sc.append([.160 * g.uniform(.92, 1.05), .20, .050]); co.append(base[g.integers(5)] * g.uniform(.8, 1.12))
many("tiles", LB, LBF, np.array(P), np.array(R_), np.array(sc), mat("tile", rough=.6, attr="col", coat=.1), np.array(co)); tube([hx(x, 0, RZ(1, x) + .06) for x in np.linspace(-3.55, 3.55, 9)], .17, mat("ridge", "#A9543F", .7))
for x in (-2.95, -1.05, 1.0, 2.95): tube([hx(x, -2.22, 0), hx(x + .04, -2.25, 1.5), hx(x - .02, -2.24, 3.1)], .11, WOOD)
tube([hx(-3.05, -2.26, 2.95), hx(0, -2.28, 2.88), hx(3.05, -2.26, 2.95)], .12, WOOD)
def arch(x, z, w_, h_, m, y): t = np.linspace(0, np.pi, 20); o = [(-w_, 0), *[(-w_ * math.cos(a), h_ + w_ * math.sin(a)) for a in t], (w_, 0)]; V = [hx(x + a, y, z + b) for a, b in o]; return mesh("arch", V, [list(range(len(V)))], m), V
D = arch(-.02, .12, .62, 1.35, WOODL, -2.27)[1]; tube(D, .10, WOOD); [tube([hx(-.02 + i * .24, -2.29, .15), hx(-.02 + i * .24, -2.29, 1.95 - abs(i) * .12)], .018, WOOD) for i in (-2, -1, 0, 1, 2)]; ell(hx(.40, -2.34, 1.05), (.06, .06, .06), mat("knob", "#E2B04A", .3, .5)); ell(hx(-.02, -2.30, 1.62), (.17, .04, .17), GLOW)
for x in (-2.0, 1.98):
    W = arch(x, 1.05, .52, .72, GLOW, -2.25)[1]; tube(W + W[:1], .07, WOOD); tube([hx(x, -2.29, 1.05), hx(x, -2.29, 2.28)], .03, CREAM); tube([hx(x - .5, -2.29, 1.62), hx(x + .5, -2.29, 1.62)], .03, CREAM); box(hx(x, -2.48, .92), (1.35, .38, .28), WOODL, .05)
box(hx(1.9, -.7, 5.5), (.75, .75, 2.2), STONE, .10); box(hx(1.9, -.7, 6.6), (.95, .95, .20), STONE, .06); plume(hx(1.9, -.7, 6.9), 14, .32, 1.1, 3.2, 1.7, .34)
AT = hx(-.7, -1.95, 4.05); ell(AT + [0, .75, .02], (.80, 1.1, .80), mat("hood", "#B9583F", .7)); ell(AT + [0, -.05, 0], (.66, .36, .66), pl); ell(AT + [0, -.30, 0], (.46, .13, .46), GLOW); tube([AT + [.48 * math.cos(a), -.40, .48 * math.sin(a)] for a in np.linspace(0, 2 * math.pi, 30)], .065, WOOD); [tube([AT + [-.46 * p, -.43, -.46 * q], AT + [.46 * p, -.43, .46 * q]], .028, CREAM) for p, q in ((1, 0), (0, 1))]
box(on(-2.55, 7.05, .62), (2.0, .75, .12), WOODL, .04); [box(on(-2.55 + x, 7.05, .3), (.14, .6, .6), WOOD, .03) for x in (-.8, .8)]; SPOTS += [(-2.55, 6.9, 1.2)]
stn = [on(.35 + (-1.6) * u + .75 * math.sin(u * 5.5), 1.9 + 6.6 * u, .02) for u in np.linspace(0, 1, 13)]
for p in stn: ell(p, (.44 * g.uniform(.8, 1.15), .29, .09), STONE, (0, 0, g.normal(0, .3))); SPOTS.append((p[0], p[1], .5))

PD = np.array([.1, -5.4]); wat = mat("pond", "#2F7F86", .04, 1); t = np.linspace(0, 2 * np.pi, 80, endpoint=False); pr = 1 + .09 * np.sin(t * 3 + 1) + .05 * np.sin(t * 5); V = np.stack([PD[0] + 2.9 * pr * np.cos(t), PD[1] + 1.55 * pr * np.sin(t), 0 * t + .05], -1); mesh("pond", V, [list(range(80))], wat)
nn, ll = wat.node_tree.nodes, wat.node_tree.links; no, bu = nn.new("ShaderNodeTexNoise"), nn.new("ShaderNodeBump"); no.inputs["Scale"].default_value = 1.1; bu.inputs["Strength"].default_value = .06; ll.new(no.outputs[0], bu.inputs["Height"]); ll.new(bu.outputs[0], nn["Principled BSDF"].inputs["Normal"])
SPOTS += [(PD[0] + x, PD[1], r) for x, r in ((-1.9, 1.35), (-.95, 2.0), (0, 2.15), (.95, 2.0), (1.9, 1.35))]
for i in range(34): a = i * 2 * math.pi / 34 + g.normal(0, .05); q_ = float(np.interp(a % 6.283, t, pr)); k = g.uniform(.13, .30); ell((PD[0] + 3.0 * q_ * math.cos(a), PD[1] + 1.63 * q_ * math.sin(a), .04), (k * 1.25, k, k * .62), STONE, (0, 0, a))
pad = mat("pad", "#5FA065", .4, .3); pet = mat("lotus", "#FFC9DA", .5, 0, .3)
for x, y, k in ((-1.5, .3, .40), (-1.0, -.35, .30), (1.55, .1, .42), (1.0, .55, .27), (1.9, -.4, .26)): T_ = np.linspace(.25, 2 * np.pi - .25, 40) + x * 3; mesh("pad", [(PD[0] + x, PD[1] + y, .075)] + [(PD[0] + x + k * math.cos(a), PD[1] + y + k * math.sin(a), .085) for a in T_], [(0, i, i + 1) for i in range(1, 40)], pad)
for x, y in ((-1.4, .28), (1.6, .12)): [ell((PD[0] + x + .10 * (1 + j * .5) * math.cos(a), PD[1] + y + .10 * (1 + j * .5) * math.sin(a), .20 - .05 * j), (.05, .035, .14), pet, (0, .45 + .45 * j, a)) for j in range(2) for a in np.arange(6 + j) * 2 * math.pi / (6 + j) + j * .4]

# ---------- plants (CC0 scans, Poly Haven) ----------
SRC = {}; REAL = {"flower_gazania": .125, "rock_moss_set_01": .17}   # these two files are modelled far bigger than life
for f in sorted(glob.glob(AS + "/*/*.blend")):
    n = os.path.basename(f)[:-6]
    with bpy.data.libraries.load(f, link=False) as (a_, b_): b_.objects = a_.objects
    SRC[n] = [o for o in b_.objects if o and o.type == "MESH" and not any(k in o.name.lower() for k in ("lod1", "lod2", "lod3", "lod4", "lod5", "lod6", "geometry_nodes", "sphere", "plane"))]; assert SRC[n], n
    for o in SRC[n]: o["k"] = REAL.get(n, 1.0) * o.scale[0]; o["h"] = max((v.co.z for v in o.data.vertices), default=0)
SPA = np.array(SPOTS); free = lambda x, y, pad=0: np.min(np.hypot(SPA[:, 0] - x, SPA[:, 1] - y) - SPA[:, 2]) > pad
pick = lambda L: L[g.integers(len(L))]
def put(o, x, y, k=1.0, dz=0, tilt=.08, cap=None, z=None): q = bpy.data.objects.new(o.name, o.data); C.objects.link(q); s = K * k * o["k"]; s = min(s, cap / max(o["h"], 1e-3)) if cap else s; q.scale = (s,) * 3; q.rotation_euler = (g.normal(0, tilt), g.normal(0, tilt), g.random() * 6.283); q.location = (x, y, (float(H(x, y)) if z is None else z) + dz); return q
def strew(name, n, y0, y1, w, lo, hi, cap=None, pad=0, inner=0):
    for x, y in zip(g.uniform(-w, w, n), g.uniform(y0, y1, n)):
        if free(x, y, pad) and np.hypot(x / 1.5, y - 1) > inner: put(pick(SRC[name]), x, y, g.uniform(lo, hi), cap=cap if y < 6 and abs(x) < 6 else None)
n = 210000; y = -9 + 45 * g.random(n) ** 1.9; x = g.uniform(-1, 1, n) * (7.5 + np.maximum(y + 3, 0) * .55); k = np.ones(n, bool)   # the lawn: soft blades, two greens drifting into each other
for a, b, r in SPOTS: k &= np.hypot(x - a, y - b) > r * .72
x, y = x[k], y[k]; n = len(x); bl = np.array([[-.5, 0, 0], [.5, 0, 0], [.36, .12, .55], [-.36, .12, .55], [.05, .38, 1], [-.05, .38, 1]]); near = np.min(np.hypot(SPA[:, 0] - x[:, None], SPA[:, 1] - y[:, None]) - SPA[:, 2] * .72, 1); hh = g.uniform(.13, .32, n) * np.clip(.30 + near * .75, .3, 1) * (1 + .5 * np.clip((y - 6) / 12, 0, 1)); a = g.random(n) * 6.283; z0 = np.zeros(n); R = np.stack([np.stack([np.cos(a), -np.sin(a), z0], -1), np.stack([np.sin(a), np.cos(a), z0], -1), np.stack([z0, z0, z0 + 1], -1)], 1)
ca, cb, mix = np.array(lin("#5E9A55")[:3]), np.array(lin("#B4CF78")[:3]), np.clip(.45 + .30 * np.sin(x * .7 + np.sin(y * .5) * 1.3) + g.normal(0, .2, n), 0, 1)[:, None]
many("lawn", bl, np.array([[0, 1, 2, 3], [3, 2, 4, 5]]), np.c_[x, y, H(x, y) - .02], R, np.c_[.045 + .02 * np.clip((y - 6) / 12, 0, 1), hh * .8, hh], mat("lawn", rough=.55, attr="col", trans=.4), ca * (1 - mix) + cb * mix)
X, Y = np.meshgrid(np.linspace(-80, 80, 200), np.linspace(-16, 150, 220), indexing="ij"); u = np.clip((Y - 20) / 70, 0, 1).reshape(-1, 1); mesh("ground", np.stack([X, Y, H(X, Y)], -1).reshape(-1, 3), gridF(200, 220, False), mat("ground", rough=.95, attr="col"), np.array(lin("#4F8048")[:3]) * (1 - u) + np.array(lin("#A9CDB0")[:3]) * u)
strew("grass_bermuda_01", 1500, -7, 12, 9, .5, .9, .5, .1); strew("celandine_01", 330, -6, 14, 9, .7, 1.1, .5, .2, 1.6); strew("flower_gazania", 90, 4, 16, 10, .7, 1.1, .85, .3, 2.6)
for cx, cy, n_, nm in ((-3.6, -3.0, 16, "flower_gazania"), (3.4, -3.2, 16, "flower_gazania"), (-5.2, -4.6, 14, "celandine_01"), (4.9, -4.8, 14, "flower_gazania"), (-3.7, -6.3, 14, "flower_gazania"), (3.6, -6.6, 14, "celandine_01"), (1.6, -2.3, 7, "celandine_01"), (-1.6, -2.4, 6, "celandine_01"), (6.4, -1.8, 12, "flower_gazania"), (-7.2, -2.2, 12, "flower_gazania")):
    for _ in range(n_): x, y = cx + g.normal(0, .65), cy + g.normal(0, .5); free(x, y, .1) and put(pick(SRC[nm]), x, y, g.uniform(.8, 1.15), cap=.85); strew("periwinkle_plant", 60, 2, 16, 10, .5, .8, .8, .3, 2.5); strew("dandelion_01", 60, -6, 14, 9, .7, 1.0, .5, .2, 2.0); strew("grass_medium_01", 420, 7, 30, 16, .5, .9, None, .4)
for i in range(6): put(pick(SRC["celandine_01"]), -6.0 + .5 * i, -.80, .5, .22)
for i in range(8): put(pick(SRC["dandelion_01"]), -6.05 + .37 * i, .20, .42, .14)
for i in range(4): [put(SRC["shrub_01"][1], -5.85 + .72 * i, 1.12, .38, .10 + .36 * j) for j in range(3)]
for x in (-2.0, 1.98): [put(pick(SRC[("flower_gazania", "celandine_01")[i % 2]]), HO[0] + x - .5 + .2 * i, HO[1] - 2.52, .55, z=HO[2] + 1.0) for i in range(6)]
SH = SRC["shrub_01"][:3] + SRC["shrub_01"][-1:]
for x, y, k in ((-4.9, 8.6, .8), (-5.3, 9.6, 1.0), (2.2, 8.4, .8), (2.9, 9.2, 1.0), (-.5 - 1.9, 8.55, .45), (.35, 8.5, .45)): put(pick(SH), x, y, k)
for x, y, k in ((-6.9, 5.2, .8), (6.6, 3.4, .8), (7.4, 6.6, 1.0), (-7.6, 8.4, 1.1), (4.0, 9.0, .8)): put(pick(SRC["fern_02"]), x, y, k); put(pick(SRC["rock_moss_set_01"]), x + .9, y - .3, .45, -.1)
bark = mat("bark", "#6B4A32", .9); no = bark.node_tree.nodes.new("ShaderNodeTexNoise"); bu = bark.node_tree.nodes.new("ShaderNodeBump"); no.inputs["Scale"].default_value = 6; no.inputs["Detail"].default_value = 8; bark.node_tree.links.new(no.outputs[0], bu.inputs["Height"]); bark.node_tree.links.new(bu.outputs[0], bark.node_tree.nodes["Principled BSDF"].inputs["Normal"])
LEAF = np.array([[-.5, -.08, 0], [0, -.30, .07], [.5, -.02, 0], [-.45, .08, 0], [0, .30, .07], [.5, .02, 0]]); CORE, LEAVES, L0, L1 = mat("core", "#33613F", 1), mat("leaves", rough=.5, attr="col", trans=.4), np.array(lin("#4A8A54")[:3]), np.array(lin("#BFD87C")[:3])
def tree(x, y, h, R0, k, n, th=.5, per=700):
    b = on(x, y, -.2); tube([b, b + [.2, 0, h * .35], b + [-.12, 0, h * .7], b + [.1, 0, h]], (th * 1.5, th, th * .8, th * .5), bark)
    q = g.normal(size=(n, 3)); q /= np.linalg.norm(q, axis=1)[:, None]; ce = q * R0 * np.array([1.0, 1.0, .72]) * g.uniform(.35, .85, (n, 1)) + b + [0, 0, h + R0 * .25]; cr = R0 * g.uniform(.34, .52, n)
    many("core", LB, LBF, ce, np.tile(np.eye(3), (n, 1, 1)), np.repeat(cr[:, None] * .80, 3, 1), CORE); m = int(n * per); j = g.integers(n, size=m); d = g.normal(size=(m, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; P = ce[j] + d * (cr[j] * g.uniform(.80, 1.10, m))[:, None]
    A_ = np.linalg.qr(g.normal(size=(m, 3, 3)) * .55 + np.stack([np.cross(d, [0, 0, 1.]), np.cross(d, np.cross(d, [0, 0, 1.])), d], -1))[0]; u = np.clip(.5 + .38 * d[:, 2] + .35 * (P[:, 2] - b[2] - h) / R0 + g.normal(0, .13, m), 0, 1)[:, None]
    many("leaves", LEAF, np.array([[0, 1, 4, 3], [1, 2, 5, 4]]), P, A_, k * g.uniform(.75, 1.2, (m, 1)) * np.ones((1, 3)), LEAVES, L0 * (1 - u) + L1 * u)
tree(6.6, 7.4, 6.4, 3.3, .27, 34, .55, 1100); BR = np.array([4.55, 6.3, 5.5]); tube([(6.5, 7.4, 4.6), (5.6, 6.8, 5.35), BR + 0, BR + [-.7, -.2, .1]], (.30, .22, .16, .10), bark)   # the old tree with the swing
for s in (-1, 1): tube([SW + [s * .72, 0, 0], BR + [s * .5, 0, 0]], .028, WOODL)
box(SW + 0, (1.65, .62, .09), WOODL, .03, (0, 0, 0))
tree(-8.6, 14, 5.6, 3.2, .30, 30, .5, 900); tree(8.6, 20, 6.0, 3.4, .36, 28, .5, 700); tree(-5.5, 26, 5.5, 3.4, .42, 28, .5, 600); tree(-14, 9, 5.0, 3.0, .28, 26, .5, 900); tree(14.5, 11, 5.5, 3.2, .30, 26, .5, 900)
for i in range(34): x, y = g.uniform(-42, 42), g.uniform(36, 80); tree(x, y, 2.6, 2.8, .8, 9, .4, 160)
a, b = np.array([4.6, 7.3, 5.0]), hx(3.1, -2.6, 3.1); P = [a + (b - a) * u + [0, -.3 * math.sin(u * math.pi), -1.0 * 4 * u * (1 - u)] for u in np.linspace(0, 1, 13)]; tube(P, .02, WOOD); [ell(p - [0, 0, .13], (.09, .09, .12), GLOW) for p in P[1:-1]]
def butterfly(at, k, yaw, flap, c):
    e = bpy.data.objects.new("bf", None); C.objects.link(e); e.location = at; e.rotation_euler = (.5, 0, yaw); e.scale = (k,) * 3; m = mat("wing", c, .5, trans=.4)
    for s in (-1, 1):
        for up, r in ((.7, 1.0), (-.6, .7)): U, W = np.meshgrid(np.linspace(0, 1, 16), np.linspace(-1, 1, 17), indexing="ij"); an = up + W * .6; rr = U * r * (1 - .3 * W * W); mesh("wing", np.stack([s * rr * np.cos(an) * math.cos(flap), -rr * np.cos(an) * math.sin(flap), rr * np.sin(an)], -1).reshape(-1, 3), gridF(16, 17, False), m).parent = e
    ell((0, 0, 0), (.05, .05, .32), WOOD).parent = e
butterfly((1.05, -.75, 2.15), .24, -.5, .6, "#FFB13B"); butterfly((-1.5, .4, 2.6), .20, .6, .9, "#FFFFFF"); butterfly((-4.6, -.6, 1.6), .20, .3, .5, "#8CC7FF"); butterfly((2.9, 3.6, 2.9), .2, -.3, .8, "#FF9EC4")

# ---------- sky, light, lens ----------
cl = mat("cloud", "#FFFFFF", 1.0, emit=.42); cl.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = lin("#DCEBFF")
for x, z, k in ((-34, 47, 1.0), (24, 62, 1.35), (62, 40, .9), (-78, 66, 1.2), (4, 36, .6)):
    n = 90; P = np.c_[np.clip(g.normal(0, 7.5, n), -15, 15), g.normal(0, 2.5, n), np.clip(np.abs(g.normal(0, 4.4, n)), 0, 9)]; r = 4.4 * np.exp(-(P[:, 0] / 15) ** 2) * g.uniform(.6, 1.15, n); P[:, 2] *= np.exp(-(P[:, 0] / 10) ** 2); many("cloud", B, BF, P * k + [x, 170, z], np.tile(np.eye(3), (n, 1, 1)), np.c_[r, r, r * .82] * k, cl)
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; nn, l = w.node_tree.nodes, w.node_tree.links; e, tc, sep, ra, bg2, mx, lp = (nn.new("ShaderNode" + k) for k in ("TexEnvironment", "TexCoord", "SeparateXYZ", "ValToRGB", "Background", "MixShader", "LightPath")); e.image = bpy.data.images.load(AS + "/meadow.hdr"); l.new(e.outputs[0], nn["Background"].inputs[0]); nn["Background"].inputs[1].default_value = .75
l.new(tc.outputs["Generated"], sep.inputs[0]); l.new(sep.outputs[2], ra.inputs[0]); ra.color_ramp.elements[0].color = lin("#D8F1F7"); ra.color_ramp.elements[1].color = lin("#3E9BE0"); ra.color_ramp.elements[1].position = .55; l.new(ra.outputs[0], bg2.inputs[0]); bg2.inputs[1].default_value = 1.05; l.new(lp.outputs["Is Camera Ray"], mx.inputs[0]); l.new(nn["Background"].outputs[0], mx.inputs[1]); l.new(bg2.outputs[0], mx.inputs[2]); l.new(mx.outputs[0], nn["World Output"].inputs[0])
def light(kind, loc, aim, en, c, size): d = bpy.data.lights.new(kind, kind); d.energy, d.color = en, lin(c)[:3]; o = bpy.data.objects.new(kind, d); C.objects.link(o); o.location = loc; o.rotation_euler = (Vector(loc) - Vector(aim)).to_track_quat("Z", "Y").to_euler(); setattr(d, "angle" if kind == "SUN" else "size", size)
light("SUN", (-7, -4.5, 8), (0, 0, 0), 3.9, "#FFE6C0", math.radians(2.5)); light("AREA", (6, -9, 5), (0, 1, 1), 260, "#FFE3EC", 6)
LENS = dict(wide=((.3, -17.5, 3.6), (-.25, 3.0, 3.0), 44, 17, .035), home=((.3, -17.5, 3.9), (-.1, 3.0, 2.95), 38, 17, .035), cook=((2.2, -7.4, 2.2), (3.05, 1.0, 1.55), 42, 8.6, .06), garden=((-2.6, -7.4, 2.1), (-3.55, .6, 1.35), 42, 8.2, .06)); cam, aim, ln, fd, ap = LENS[VIEW]
c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); C.objects.link(o); S.camera = o; c.sensor_fit = "VERTICAL"; c.sensor_height = 24; c.lens = ln; c.clip_end = 600; o.location = cam; o.rotation_euler = (Vector(aim) - Vector(cam)).to_track_quat("-Z", "Y").to_euler(); c.dof.use_dof = True; c.dof.focus_distance = fd; c.dof.aperture_fstop = ln / 1000 / (ap * 2)
for h in HAZE: h.rotation_euler = o.rotation_euler
S.render.engine = "CYCLES"; Y = S.cycles; Y.samples = SPP; Y.use_denoising = True; Y.denoiser = "OPENIMAGEDENOISE"; Y.adaptive_threshold = .02; Y.max_bounces = 7; Y.diffuse_bounces = 3; Y.glossy_bounces = 2; Y.transmission_bounces = 3; Y.transparent_max_bounces = 40; Y.sample_clamp_indirect = 5
S.render.resolution_x, S.render.resolution_y, S.render.resolution_percentage = *((1920, 1080) if VIEW == "wide" else (1080, 1350)), PCT; S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Medium High Contrast"; S.view_settings.exposure = .32
S.use_nodes = True; T = S.node_tree; T.nodes.clear(); rl, gl, hs, co = (T.nodes.new("CompositorNode" + k) for k in ("RLayers", "Glare", "HueSat", "Composite")); gl.glare_type = "FOG_GLOW"; gl.quality = "HIGH"; gl.threshold = 1.2; gl.size = 8; gl.mix = -.75; hs.inputs["Saturation"].default_value = 1.06; T.links.new(rl.outputs[0], gl.inputs[0]); T.links.new(gl.outputs[0], hs.inputs["Image"]); T.links.new(hs.outputs[0], co.inputs[0])
os.makedirs(OUT, exist_ok=True); S.render.image_settings.file_format = "PNG"; S.render.filepath = os.path.join(os.path.abspath(OUT), VIEW + ".png"); bpy.ops.render.render(write_still=True); assert os.path.getsize(S.render.filepath) > 1000; print("FILM_DONE", VIEW)

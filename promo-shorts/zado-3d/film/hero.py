# blender -b -P hero.py -- OUT_DIR ASSETS VIEW [pct] [samples]   One film frame: Zado, a hand tall, in a real garden at golden hour. 1 unit = 15 cm.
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

# ---------- Zado: the app's own silhouette, colours and sprout; short plush coat, living eyes ----------
PROF = np.array([[.001, .07], [.32, .07], [.66, .13], [.90, .25], [1.02, .43], [1.065, .66], [1.06, .90], [.99, 1.18], [.845, 1.47], [.62, 1.73], [.33, 1.93], [.001, 2.0]])
def cat(p, n):
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); o = []
    for t in np.linspace(0, len(p) - 1.0001, n):
        i = int(t); u = t - i; a, b, c, d = q[i:i + 4]; o.append(.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    o = np.array(o); o[:, 0] = np.maximum(o[:, 0], .001); return o
SP = cat(PROF, 140); DEP = .95
def skin(x, z, off=0): r = np.interp(z, SP[14:, 1], SP[14:, 0]); return np.array([x, -math.sqrt(max(r * r - x * x, 1e-6)) * DEP - off, z])
EYE, MOUTH = [(-.345, 1.03), (.345, 1.03)], (0, .74)
G0, G1, G2, PINK = (np.array(lin(c)[:3]) for c in ("#2CC48A", "#62E8B4", "#D6FCE8", "#FF9AA8"))
def tint(P, r):   # colour of the coat: deep on the crown, mint on the belly, warm cheeks
    x, y, z = P.T; t = np.clip((z - .1) / 1.9, 0, 1)[:, None]; c = G1 * (1 - t * .55) + G0 * t * .55
    b = np.exp(-((x / .62) ** 2 + ((z - .42) / .38) ** 2))[:, None] * (y < 0)[:, None] * .55; c = c * (1 - b) + G2 * b
    for s in (-1, 1): k = np.exp(-(((x - s * .60) / .17) ** 2 + ((z - .77) / .11) ** 2) ** 1.3)[:, None] * (y < 0)[:, None] * .7; c = c * (1 - k) + PINK * k
    return c * r[:, None]
root = bpy.data.objects.new("zado", None); C.objects.link(root); ME = []
def part(o): o.parent = root; ME.append(o); return o
under, coat = mat("under", rough=.8, attr="col", sss=.1), mat("coat", rough=.42, attr="col", trans=.30)
def fur(name, P, N, L, col, down=.45, w=.0042):   # real strands, four points each, combed down with loose tufts
    n = len(P); f = np.sin(P @ np.array([[7.1, 3.3, -5], [-4, 8.2, 3.7], [3, -5.1, 7.9]]) + [0, 1.7, 3.1]); d = N + np.array([0, 0, -down]) + .20 * f + g.normal(0, .16, (n, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
    e = d + np.array([0, 0, -.55]) + .25 * f; e /= np.linalg.norm(e, axis=1)[:, None]; L = L[:, None]
    Q = np.stack([P - N * .01, P + d * L * .4, P + d * L * .72 + e * L * .08, P + d * L * .8 + e * L * .3], 1)
    h = bpy.data.hair_curves.new(name); h.add_curves([4] * n); h.position_data.foreach_set("vector", Q.astype("f4").ravel())
    r = h.attributes.new("radius", "FLOAT", "POINT"); r.data.foreach_set("value", np.tile(np.array([1, .9, .6, .12]) * w, n).astype("f4"))
    a = h.attributes.new("col", "FLOAT_COLOR", "CURVE"); a.data.foreach_set("color", np.c_[col, np.ones(n)].astype("f4").ravel()); h.materials.append(coat); o = bpy.data.objects.new(name, h); C.objects.link(o); return part(o)
a = np.linspace(0, 2 * np.pi, 128, endpoint=False); V = np.stack([np.outer(np.cos(a), SP[:, 0]), np.outer(np.sin(a), SP[:, 0]) * DEP, np.tile(SP[:, 1], (128, 1))], -1).reshape(-1, 3)
part(mesh("body", V, gridF(128, len(SP), True), under, tint(V, np.full(len(V), .8))))
n = 330000; seg = np.diff(SP, axis=0); ln = np.linalg.norm(seg, axis=1); wt = ln * (SP[1:, 0] + SP[:-1, 0]); i = g.choice(len(seg), n, p=wt / wt.sum()); u = g.random(n)[:, None]; q = SP[i] + seg[i] * u; t = g.random(n) * 2 * np.pi
P = np.c_[np.cos(t) * q[:, 0], np.sin(t) * q[:, 0] * DEP, q[:, 1]]; nr, nz = seg[i, 1] / ln[i], -seg[i, 0] / ln[i]; N = np.c_[np.cos(t) * nr, np.sin(t) * nr / DEP, nz]; N /= np.linalg.norm(N, axis=1)[:, None]
L = .062 * g.uniform(.65, 1.2, n); keep = np.ones(n, bool); front = P[:, 1] < 0
for ex, ez in EYE: d = np.hypot((P[:, 0] - ex) / .132, (P[:, 2] - ez) / .172); keep &= ~(front & (d < 1)); L = np.where(front, L * np.clip((d - .75) / .9, .28, 1), L)
d = np.where(P[:, 2] < .83, np.hypot(P[:, 0] / .205, (P[:, 2] - .83) / .235), np.where(np.abs(P[:, 0]) < .20, 1 + (P[:, 2] - .83) / .15, 9)); keep &= ~(front & (d < 1)); L = np.where(front, L * np.clip((d - .8) / .9, .3, 1), L)
fur("fur", P[keep], N[keep], L[keep], tint(P, g.uniform(.72, 1.25, n))[keep])
def limb(c, s, R, n=26000, L0=.05):   # hand or foot: an ellipsoid with the same coat
    v = g.normal(size=(n, 3)); v /= np.linalg.norm(v, axis=1)[:, None]; R = np.array(R.to_matrix()) if hasattr(R, "to_matrix") else np.array(R); P = v * s @ R.T + c; N = v / s @ R.T; N /= np.linalg.norm(N, axis=1)[:, None]
    fur("limb", P, N, L0 * g.uniform(.7, 1.2, n), (G1 * .75 + G0 * .25) * g.uniform(.72, 1.2, (n, 1)))
    th, ph = np.linspace(0, 2 * np.pi, 40, endpoint=False), np.linspace(-np.pi / 2 + .01, np.pi / 2 - .01, 24); T, Q = np.meshgrid(th, ph, indexing="ij"); W = np.stack([np.cos(T) * np.cos(Q), np.sin(T) * np.cos(Q), np.sin(Q)], -1).reshape(-1, 3); part(mesh("limb", W * s @ R.T + c, gridF(40, 24, True), under, np.tile(G1 * .7, (960, 1))))
from mathutils import Euler
for s in (-1, 1): limb(np.array([s * .43, -.26, .10]), np.array([.26, .34, .12]), Euler((0, 0, s * .2)))
limb(np.array([-1.02, -.42, .72]), np.array([.17, .16, .27]), Euler((.35, -.55, 0))); HAND = np.array([1.17, -.52, 1.20]); limb(HAND, np.array([.165, .155, .27]), Euler((.25, .75, 0)))
# eyes: a dark lens, a green iris that glows from below, wet light on top. Gaze goes to the butterfly
LOOK = np.array([.30, .20])
em = mat("eye", rough=.12, coat=1, attr="col"); em.node_tree.nodes["Principled BSDF"].inputs["Coat Roughness"].default_value = .01
for ex, ez in EYE:
    c = skin(ex, ez, -.075); yaw = math.atan2(ex, 1.0) * .9; R = np.array(Euler((-.10, 0, yaw)).to_matrix()); s = np.array([.182, .135, .222]); th, ph = np.linspace(0, 2 * np.pi, 96, endpoint=False), np.linspace(0, np.pi, 90); T, Q = np.meshgrid(th, ph, indexing="ij")
    W = np.stack([np.sin(Q) * np.cos(T), -np.cos(Q), np.sin(Q) * np.sin(T)], -1).reshape(-1, 3); r = np.hypot(W[:, 0] - LOOK[0] * .55, W[:, 2] - LOOK[1] * .55); front = W[:, 1] < 0; k = lambda a, b: np.clip((r - a) / (b - a), 0, 1)[:, None]
    ray = .8 + .2 * np.sin(np.arctan2(W[:, 2] - .11, W[:, 0] - .16) * 34)[:, None]; low = np.clip(.62 - (W[:, 2] - .11) * .9, .12, 1.4)[:, None]; iris = np.array(lin("#1FBF85")[:3]) * low * ray
    col = np.array([.004, .006, .007]) * (1 - k(.36, .44)) + iris * k(.36, .44) * (1 - k(.62, .76)) + np.array([.006, .012, .011]) * k(.62, .76); col = np.where(front[:, None], col, .005); part(mesh("eye", W * s @ R.T + c, gridF(96, 90, True), em, col))
    gl = mat("glint", "#FFFFFF", emit=2.2)
    for (hx, hz, hr) in ((.30, .46, .20), (-.34, -.38, .085)):
        y = -math.sqrt(1 - hx * hx - hz * hz); W2 = np.array([hx, y, hz]); cc = (W2 * s * 1.0) @ R.T + c; v = np.stack([np.sin(Q) * np.cos(T), -np.cos(Q) * .16, np.sin(Q) * np.sin(T)], -1).reshape(-1, 3) * hr * .19; part(mesh("glint", v @ np.array(Euler((0, 0, yaw + math.asin(hx) * .8)).to_matrix()).T + cc, gridF(96, 90, True), gl))
brow = mat("brow", "#0C4B36", .7)
for ex, ez in EYE: part(tube([skin(ex + x, ez + .335 + .05 * math.cos(x * 9) + .03 * (ex > 0), .075) for x in np.linspace(-.12, .12, 7)], [.008, .019, .024, .025, .024, .019, .008], brow))
nx = 25; xs = np.linspace(-.185, .185, nx); rows = 12; V = []   # the open smile, with a hollow behind the coat
for j in range(rows):
    for x in xs: f = j / (rows - 1); w = math.sqrt(max(1 - (x / .1851) ** 2, 0)); z = .825 - .03 * (1 - w) * 0 - f * .215 * w; V.append(skin(x, z, .014))
part(mesh("mouth", V, [(j * nx + i, (j + 1) * nx + i, (j + 1) * nx + i + 1, j * nx + i + 1) for j in range(rows - 1) for i in range(nx - 1)], mat("mouth", "#5A0F1C", .35, .4)))
th = np.linspace(0, 2 * np.pi, 40, endpoint=False); ph = np.linspace(-np.pi / 2 + .01, np.pi / 2 - .01, 20); T, Q = np.meshgrid(th, ph, indexing="ij"); B20 = np.stack([np.cos(T) * np.cos(Q), np.sin(T) * np.cos(Q), np.sin(Q)], -1).reshape(-1, 3)
part(mesh("tongue", B20 * [.105, .05, .055] + skin(0, .665, .0), gridF(40, 20, True), mat("tongue", "#F0607A", .3, .5, .3)))
# the sprout: two real leaves with a fold, a droop and veins
stem = mat("stem", "#4F9A3A", .45, .2, .2); part(tube([(0, 0, 1.92), (.02, 0, 2.08), (.01, .01, 2.22), (.0, .0, 2.34)], [.058, .042, .036, .034], stem))
lf = mat("leaf", "#58B83F", .35, .35, 0, None, .45); nn, ll = lf.node_tree.nodes, lf.node_tree.links; at = nn.new("ShaderNodeAttribute"); at.attribute_name = "col"; bs = nn["Principled BSDF"]; ll.new(at.outputs["Color"], bs.inputs["Base Color"]); [ll.new(at.outputs["Color"], x.inputs[0]) for x in nn if x.type == "BSDF_TRANSLUCENT"]
for s, ro, ln_ in ((-1, .10, .62), (1, -.16, .70)):
    U, W = np.meshgrid(np.linspace(0, 1, 60), np.linspace(-1, 1, 41), indexing="ij"); wd = .185 * np.sin(np.pi * U ** .72) ** .85 * (1 - .25 * U); x = U * ln_; y = W * wd; vein = np.abs(np.sin((U * 9 - np.abs(W) * 1.6) * np.pi)) ** 10
    z = .30 * np.sin(U * 1.9) * ln_ - .16 * U ** 3 + .10 * np.abs(W) * wd / .185 * .55 + .006 * vein; V = np.stack([s * x, y, z], -1).reshape(-1, 3) @ np.array(Euler((ro, 0, s * .12)).to_matrix()).T + [0, 0, 2.33]
    c = np.array(lin("#4DB53A")[:3]) * (1 - .35 * vein[..., None]) + np.array(lin("#C9E88A")[:3]) * (.35 * vein[..., None] + .55 * np.exp(-(W / .06) ** 2)[..., None]); part(mesh("leaf", V, gridF(60, 41, False), lf, c.reshape(-1, 3)))
root.rotation_euler = (-.03, .045, .20); root.location = (.12, 0, .02)
bpy.context.view_layer.update(); MW = root.matrix_world
# butterfly, just landed on his hand
def butterfly(at, k, yaw, flap):
    e = bpy.data.objects.new("bf", None); C.objects.link(e); e.location = at; e.rotation_euler = (.35, 0, yaw); e.scale = (k,) * 3; wm = mat("wing", rough=.5, attr="col", trans=.45)
    for s in (-1, 1):
        for up in (1, 0):
            U, W = np.meshgrid(np.linspace(0, 1, 40), np.linspace(-1, 1, 41), indexing="ij"); an = (.75 if up else -.55) + W * (.62 if up else .55); rr = U * (1.0 if up else .72) * (1 - .25 * W * W + .05 * np.cos(W * 14)); x, z = rr * np.cos(an), rr * np.sin(an); ed = np.clip((U - .74) / .1, 0, 1); ve = np.abs(np.sin(W * 3.5 * np.pi / 1.0)) ** 24 * (U > .2)
            dot = (np.hypot((U - .88) / .05, (np.abs(W * 3) % 1 - .5) / .28) < 1); c = np.array(lin("#FF8A1E")[:3]) * (1.15 - .5 * U[..., None]) ; kk = np.maximum(ed, ve * .9)[..., None]; c = c * (1 - kk) + .008 * kk; c = np.where(dot[..., None], .8, c)
            V = np.stack([s * x * math.cos(flap), -x * math.sin(flap) * 1.0 + .02 * np.sin(U * 3), z], -1).reshape(-1, 3); o = mesh("wing", V, gridF(40, 41, False), wm, c.reshape(-1, 3)); o.parent = e
    bk = mat("bf", "#17110D", .6); o = mesh("bfb", B20 * [.045, .05, .36], gridF(40, 20, True), bk); o.parent = e
    for s in (-1, 1): o = tube([(0, 0, .32), (s * .08, -.05, .5), (s * .2, -.08, .66)], [.009, .008, .016], bk); o.parent = e
butterfly(MW @ Vector(HAND + [.16, -.06, .42]), .36, -.55, .75); butterfly((-1.75, 2.2, 3.35), .30, .7, 1.0)

# ---------- the real garden ----------
def H(x, y): x, y = np.asarray(x, float), np.asarray(y, float); r = np.hypot(x, y); return np.clip((r - 1.3) / 5, 0, 1) * (.22 * np.sin(x * .8 + 1) + .20 * np.sin(y * .6 + x * .4)) + .045 * np.maximum(y - 3, 0) ** 1.15
SRC = {}; REAL = {"flower_gazania": .125, "rock_moss_set_01": .17}   # these two files are modelled far bigger than life
for f in sorted(glob.glob(AS + "/*/*.blend")):
    n = os.path.basename(f)[:-6]
    with bpy.data.libraries.load(f, link=False) as (a_, b_): b_.objects = a_.objects
    SRC[n] = [o for o in b_.objects if o and o.type == "MESH" and not any(k in o.name.lower() for k in ("lod1", "lod2", "lod3", "lod4", "lod5", "lod6", "geometry_nodes", "sphere", "plane"))]
    print("ASSET", n, [(o.name, [round(d, 3) for d in o.dimensions], len(o.data.polygons)) for o in SRC[n]][:12])
    assert SRC[n], n
    for o in SRC[n]: o["k"] = REAL.get(n, 1.0) * o.scale[0]; o["h"] = max((v.co.z for v in o.data.vertices), default=0)
for im in bpy.data.images:
    if im.source == "FILE" and not os.path.exists(bpy.path.abspath(im.filepath)): print("MISSING", im.filepath)
def put(o, x, y, k=1, yaw=None, tilt=.08, dz=0):
    q = bpy.data.objects.new(o.name, o.data); C.objects.link(q); s = K * k * o["k"]
    if y < -1: top, room = float(H(x, y)) + dz + o["h"] * s, CAM.z + (.25 - CAM.z) * (y - CAM.y) / 13.2 - (.0 if abs(x) < .9 else -.35); s *= min(1, max(.15, room / max(top, 1e-3)))   # nothing may stand between the lens and Zado
    q.scale = (s,) * 3; q.rotation_euler = (g.normal(0, tilt), g.normal(0, tilt), g.random() * 6.283 if yaw is None else yaw); q.location = (x, y, float(H(x, y)) + dz); return q
CAM = Vector((-.35, -13.2, 1.25)); AIM = Vector((-.12, 0, 2.05))
def spots(n, y0, y1, clear=1.25, pw=1.0):   # random places the lens can see
    y = y0 + (y1 - y0) * g.random(n) ** pw; d = y - CAM.y; x = CAM.x + (AIM.x - CAM.x) * d / 13.2 + (g.random(n) * 2 - 1) * (.215 * d + .9); k = np.hypot((x - .12) / 1.25, (y + .1) / 1.15) > clear; return zip(x[k], y[k])
def strew(name, n, y0, y1, lo, hi, clear=1.25, pw=1.0, dz=0, tilt=.1):
    L = SRC[name]
    for x, y in spots(n, y0, y1, clear, pw): put(L[g.integers(len(L))], x, y, g.uniform(lo, hi), dz=dz, tilt=tilt)
X, Y = np.meshgrid(np.linspace(-26, 26, 160), np.linspace(-14, 46, 180), indexing="ij"); so = mat("soil", "#2E3A17", .95); mesh("ground", np.stack([X, Y, H(X, Y)], -1).reshape(-1, 3), gridF(160, 180, False), so)
strew("moss_01", 1500, -5, 7, .9, 1.5, .0, dz=-.02); strew("grass_bermuda_01", 3800, -5, 14, .55, 1.0, .82); strew("grass_medium_01", 1700, 3.0, 30, .5, .9, 1.6, 1.3); strew("grass_medium_01", 60, -4, 1.5, .28, .42, 1.5)
strew("celandine_01", 700, -3, 18, .7, 1.15, 1.25); strew("dandelion_01", 26, -3, 12, .7, 1.05, 1.7); strew("flower_gazania", 34, -3, 14, .7, 1.1, 1.6); strew("periwinkle_plant", 46, 1.2, 18, .55, .9, 1.9)
F, R_, D_, PW, SH = (SRC[k] for k in ("fern_02", "rock_moss_set_01", "dandelion_01", "periwinkle_plant", "shrub_01")); pick = lambda L: L[g.integers(len(L))]
for x, y, k in ((-2.7, 1.6, .75), (2.9, 2.2, .85), (-3.6, 5, 1.1), (3.9, 6, 1.2), (.6, 7.5, 1.0), (-1.7, 9, 1.2), (5.0, 11, 1.5), (-5.2, 12, 1.5)): put(pick(F), x, y, k)
for x, y, k in ((-2.05, .9, .30), (2.25, .75, .24), (3.3, 4.2, .6), (-4.2, 7.5, .8)): put(pick(R_), x, y, k, dz=-.12)
for x, y, k in ((-1.62, -.25, .62), (1.80, -.55, .52), (-1.95, -1.6, .7)): put(pick(D_), x, y, k)
for x, y, k in ((-2.2, .5, .62), (2.35, 1.4, .72), (1.9, 3.0, .8), (-2.9, 3.0, .85)): put(pick(PW), x, y, k)
for x, y, k in ((-6, 15, 1.3), (6.4, 17, 1.4), (-2.4, 19, 1.4), (2.6, 21, 1.4)): put(pick(SH), x, y, k)
for x, y, k, L in ((-1.75, -6.3, .30, F), (1.6, -6.0, .28, F), (1.45, -5.0, .5, D_), (-1.6, -4.6, .5, PW)): put(pick(L), x, y, k)   # soft shapes close to the lens
v = g.normal(size=(170, 3)) * [2.6, 5, 1.1] + [0, 3, 2.3]; gm = mat("mote", "#FFE9B0", emit=6)   # pollen in the light
for p in v[(v[:, 2] > .4) & ((np.abs(v[:, 0]) > 1.6) | (v[:, 2] > 2.9) | (v[:, 1] > 1.5))]: o = mesh("m", B20[::1] * g.uniform(.006, .016) + p, gridF(40, 20, True), gm)

# ---------- his world behind him: a mushroom-roofed home with lit windows, a stone path to its door, old trees ----------
def lathe(name, pr, at, m, sq=1.0, col=None):
    p = cat(np.array(pr, float), 60); t = np.linspace(0, 2 * np.pi, 72, endpoint=False); V = np.stack([np.outer(np.cos(t), p[:, 0]), np.outer(np.sin(t), p[:, 0]) * sq, np.tile(p[:, 1], (72, 1))], -1).reshape(-1, 3); return mesh(name, V + at, gridF(72, 60, True), m)
HX, HY = -3.5, 17.0; h0 = np.array([HX, HY, float(H(HX, HY)) - .2]); wall, roof, wood, lamp = mat("wall", "#F6E3C0", .8), mat("roof", "#D8503A", .45, .3, .2), mat("wood", "#7A4A2A", .7), mat("lamp", "#FFC45C", emit=9)
lathe("wall", [[1.5, 0], [1.62, .8], [1.55, 1.8], [1.35, 2.9], [1.2, 3.3]], h0, wall); lathe("roof", [[.02, 2.75], [1.3, 2.7], [2.55, 2.62], [2.8, 2.95], [2.35, 3.9], [1.35, 4.9], [.55, 5.45], [.02, 5.6]], h0, roof)
for a_, z_, k in ((-1.9, 3.5, .34), (-1.35, 4.3, .30), (-1.0, 3.45, .26), (-2.5, 4.1, .25), (-1.6, 5.05, .2)): rr = float(np.interp(z_, [2.95, 3.9, 4.9, 5.45], [2.8, 2.35, 1.35, .55])); mesh("dot", B20 * [k, k, k] + h0 + [math.cos(a_) * rr, math.sin(a_) * rr, z_], gridF(40, 20, True), wall)
for x, z, w_, h_, m in ((-.75, 1.75, .30, .36, lamp), (.95, 1.75, .28, .34, lamp), (.15, .85, .46, .95, wood), (.15, 1.35, .17, .17, lamp)): mesh("win", B20 * [w_, .10, h_] + h0 + [x, -math.sqrt(1.58 ** 2 - x * x) - (.06 if w_ < .2 else 0), z], gridF(40, 20, True), m)
tube([h0 + [1.2, .3, 4.4], h0 + [1.25, .3, 5.3], h0 + [1.3, .3, 5.9]], [.24, .24, .30], wall)
stone = mat("stone", "#CDBFA4", .8)
for i, u in enumerate(np.linspace(0, 1, 26)): x = 1.5 * (1 - u) + (HX + .15) * u + 1.5 * math.sin(u * 5.2); y = 2.0 + (HY - 4.0) * u; mesh("st", B20 * [.42 * g.uniform(.8, 1.2), .30, .10] + [x, y, float(H(x, y)) + .05], gridF(40, 20, True), stone)
bark = mat("bark", "#5B4029", .9)
for x, y, hh, k in ((5.6, 23, 6.5, 6.5), (-9.0, 25, 7.5, 7.5), (0.8, 33, 7.0, 8.0), (9.5, 34, 8.0, 9.0), (-6.5, 38, 8.0, 9.0)):
    z = float(H(x, y)); tube([(x, y, z - .3), (x + .3, y, z + hh * .35), (x - .1, y, z + hh * .7), (x + .2, y, z + hh)], [.75, .5, .42, .25], bark)
    for i in range(15): t = g.normal(size=3); t /= np.linalg.norm(t); q = put(pick(SH[:2] + SH[-1:]), x + t[0] * 2.6, y + t[1] * 2.2, k * g.uniform(.45, .7), tilt=.6); q.location.z = z + hh * .8 + t[2] * 1.7
L = SRC["flower_gazania"]   # flowers framing him, off his face
for x, y, k in ((-2.3, -1.9, .85), (-2.7, -1.2, 1.0), (2.2, -2.0, .8), (2.75, -1.0, 1.0), (-1.9, .6, 1.1), (2.3, .7, 1.15)): put(pick(L), x, y, k)

# ---------- light, air, lens ----------
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; n, l = w.node_tree.nodes, w.node_tree.links; e, mp, tc = n.new("ShaderNodeTexEnvironment"), n.new("ShaderNodeMapping"), n.new("ShaderNodeTexCoord"); e.image = bpy.data.images.load(AS + "/meadow.hdr")
mp.inputs["Rotation"].default_value = (0, 0, -math.pi / 2); l.new(tc.outputs["Generated"], mp.inputs[0]); l.new(mp.outputs[0], e.inputs[0]); l.new(e.outputs[0], n["Background"].inputs[0]); n["Background"].inputs[1].default_value = .55
def light(kind, loc, aim, e, c, size): d = bpy.data.lights.new(kind, kind); d.energy, d.color = e, lin(c)[:3]; o = bpy.data.objects.new(kind, d); C.objects.link(o); o.location = loc; o.rotation_euler = (Vector(loc) - Vector(aim)).to_track_quat("Z", "Y").to_euler(); setattr(d, "angle" if kind == "SUN" else "size", size); return o
light("SUN", (5.5, 9, 6.2), (0, 0, 1), 8.5, "#FFCB82", math.radians(1.2)); light("AREA", (-5.5, -7, 5), (0, 0, 1.1), 520, "#FFE9D2", 4); light("AREA", (4, -9, 1.5), (0, 0, 1), 130, "#CFE9FF", 4)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 14, 7)); b = bpy.context.object; b.scale = (44, 34, 18); vm = bpy.data.materials.new("air"); vm.use_nodes = True; n = vm.node_tree.nodes; n.remove(n["Principled BSDF"]); vs = n.new("ShaderNodeVolumeScatter"); vs.inputs["Color"].default_value = lin("#FFF0D2"); vs.inputs["Density"].default_value = .0045; vs.inputs["Anisotropy"].default_value = .72; vm.node_tree.links.new(vs.outputs[0], n["Material Output"].inputs["Volume"]); b.data.materials.append(vm)
c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); C.objects.link(o); S.camera = o; c.sensor_fit = "VERTICAL"; c.sensor_height = 24; c.lens = 50; c.dof.use_dof = True; c.clip_end = 500
if VIEW == "face": CAM = Vector((-.9, -9, 1.35)); AIM = Vector((.15, 0, 1.22)); c.lens = 88
o.location = CAM; o.rotation_euler = (AIM - CAM).to_track_quat("-Z", "Y").to_euler(); c.dof.focus_distance = (Vector((.0, -.95, 1.05)) - CAM).length; c.dof.aperture_fstop = c.lens / 1000 / .17
S.render.engine = "CYCLES"; Y = S.cycles; Y.samples = SPP; Y.use_denoising = True; Y.denoiser = "OPENIMAGEDENOISE"; Y.adaptive_threshold = .02; Y.max_bounces = 8; Y.diffuse_bounces = 3; Y.glossy_bounces = 3; Y.transmission_bounces = 4; Y.volume_bounces = 0; Y.transparent_max_bounces = 16; Y.sample_clamp_indirect = 5; Y.volume_step_rate = 4
S.render.resolution_x, S.render.resolution_y, S.render.resolution_percentage = 1080, 1350, PCT; S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Medium High Contrast"; S.view_settings.exposure = .3
S.use_nodes = True; T = S.node_tree; T.nodes.clear(); rl, gl, hs, co = (T.nodes.new("CompositorNode" + k) for k in ("RLayers", "Glare", "HueSat", "Composite")); gl.glare_type = "FOG_GLOW"; gl.quality = "HIGH"; gl.threshold = 1.3; gl.size = 8; gl.mix = -.72; hs.inputs["Saturation"].default_value = 1.12; T.links.new(rl.outputs[0], gl.inputs[0]); T.links.new(gl.outputs[0], hs.inputs["Image"]); T.links.new(hs.outputs[0], co.inputs[0])
dg = bpy.context.evaluated_depsgraph_get()   # what the lens really sees at Zado's chest
hit = S.ray_cast(dg, CAM, (MW @ Vector((0, -.9, .5)) - CAM).normalized()); print("ASSET lens sees", hit[4] and hit[4].name, (Vector(hit[1]) - CAM).length)
os.makedirs(OUT, exist_ok=True); S.render.image_settings.file_format = "PNG"; S.render.filepath = os.path.join(os.path.abspath(OUT), VIEW + ".png"); bpy.ops.render.render(write_still=True); assert os.path.getsize(S.render.filepath) > 1000; print("FILM_DONE", VIEW)

# blender -b -P gardens.py -- OUT_DIR WORLD [pct] [samples]   Concept stills for the website: the app's own Zado (no suit), one garden per feature.
import bpy, sys, os, math
import numpy as np
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]
OUT, WORLD = A[0], A[1]
PCT, SAMPLES = int(A[2]) if len(A) > 2 else 100, int(A[3]) if len(A) > 3 else 96
WORLDS = ["hero", "money", "kitchen", "medicine", "family", "download"]
assert WORLD in WORLDS, WORLD
g = np.random.default_rng(WORLDS.index(WORLD) + 5)
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene

def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4 for v in c) + (1,)

def mat(c, rough=.5, c2=None, emit=0, sss=0, metal=0, coat=0, trans=0):   # c2: each instance picks its own shade between c and c2
    m = bpy.data.materials.new(c); m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links; b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(c); b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal; b.inputs["Coat Weight"].default_value = coat; b.inputs["Coat Roughness"].default_value = .15
    if sss: b.inputs["Subsurface Weight"].default_value = sss; b.inputs["Subsurface Radius"].default_value = (.3, .5, .3); b.inputs["Subsurface Scale"].default_value = .25
    b.inputs["Emission Color"].default_value = lin(c); b.inputs["Emission Strength"].default_value = emit
    if c2:
        geo, r = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeValToRGB")
        r.color_ramp.elements[0].color, r.color_ramp.elements[1].color = lin(c), lin(c2)
        l.new(geo.outputs["Random Per Island"], r.inputs[0]); l.new(r.outputs[0], b.inputs["Base Color"])
        if emit: l.new(r.outputs[0], b.inputs["Emission Color"])
    if trans:   # thin leaves let the sun through
        t, x = n.new("ShaderNodeBsdfTranslucent"), n.new("ShaderNodeMixShader"); x.inputs[0].default_value = trans
        t.inputs[0].default_value = lin(c2 or c)
        if c2: l.new(r.outputs[0], t.inputs[0])
        l.new(b.outputs[0], x.inputs[1]); l.new(t.outputs[0], x.inputs[2]); l.new(x.outputs[0], n["Material Output"].inputs[0])
    return m

def add(name, V, F, m, smooth=True):   # F: (n,4) quads
    V, F = np.asarray(V, "f4"), np.asarray(F, "i4"); me = bpy.data.meshes.new(name)
    me.vertices.add(len(V)); me.vertices.foreach_set("co", V.ravel())
    me.loops.add(F.size); me.loops.foreach_set("vertex_index", F.ravel())
    me.polygons.add(len(F)); me.polygons.foreach_set("loop_start", np.arange(0, F.size, 4, dtype="i4"))
    me.polygons.foreach_set("use_smooth", np.full(len(F), smooth))
    me.update(calc_edges=True); me.validate(); me.materials.append(m)
    o = bpy.data.objects.new(name, me); S.collection.objects.link(o); return o

def gridF(nu, nv, wrap=True):
    i, j = np.meshgrid(np.arange(nu if wrap else nu - 1), np.arange(nv - 1), indexing="ij"); k = (i + 1) % nu
    return np.stack([i * nv + j, k * nv + j, k * nv + j + 1, i * nv + j + 1], -1).reshape(-1, 4)

def lathe(prof, nu=64):   # prof: (r, z) from bottom to top
    p = np.asarray(prof, float); a = np.linspace(0, 2 * np.pi, nu, endpoint=False)
    return np.stack([np.outer(np.cos(a), p[:, 0]), np.outer(np.sin(a), p[:, 0]), np.tile(p[:, 1], (nu, 1))], -1).reshape(-1, 3), gridF(nu, len(p))

def ball(nu=12, nv=8):
    t = np.linspace(-np.pi / 2, np.pi / 2, nv); return lathe(np.c_[np.maximum(np.cos(t), 1e-3), np.sin(t)], nu)

def rot(rx, ry, rz):
    rx, ry, rz = np.broadcast_arrays(*(np.atleast_1d(np.asarray(v, float)) for v in (rx, ry, rz)))
    cx, sx, cy, sy, cz, sz = np.cos(rx), np.sin(rx), np.cos(ry), np.sin(ry), np.cos(rz), np.sin(rz)
    return np.stack([np.stack([cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx], -1),
                     np.stack([sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx], -1),
                     np.stack([-sy, cy * sx, cy * cx], -1)], -2)

def inst(name, T, P, Rm, s, m, smooth=True):   # many copies of template T in one mesh
    V, F = T; P = np.atleast_2d(np.asarray(P, float)); n = len(P)
    s = np.asarray(s, float); s = s.reshape(-1, 1) if s.ndim == 1 and len(s) == n and n != 3 else np.atleast_2d(s)
    s = np.broadcast_to(s, (n, 3)); Rm = np.broadcast_to(Rm, (n, 3, 3))
    W = np.einsum("nij,nvj->nvi", Rm, V[None] * s[:, None]) + P[:, None]
    return add(name, W.reshape(-1, 3), (F[None] + (np.arange(n) * len(V))[:, None, None]).reshape(-1, 4), m, smooth)

def ell(p, s, m, r=(0, 0, 0), hi=True): return inst("e", ball(48, 32) if hi else ball(), [p], rot(*r), np.array([s], float), m)

def tube(pts, r, m, cyclic=False, res=12):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = 1; cu.bevel_resolution = 6; cu.use_fill_caps = True; cu.resolution_u = res
    sp = cu.splines.new("NURBS"); sp.points.add(len(pts) - 1); sp.use_endpoint_u = True; sp.order_u = min(4, len(pts)); sp.use_cyclic_u = cyclic
    rr = np.broadcast_to(r, len(pts))
    for q, p, k in zip(sp.points, pts, rr): q.co = (*p, 1); q.radius = float(k)
    o = bpy.data.objects.new("t", cu); S.collection.objects.link(o); cu.materials.append(m); return o

def box(c, s, m, bevel=.05, r=(0, 0, 0)):
    V = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]) * s
    o = add("b", V, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], m, True)
    o.location = c; o.rotation_euler = r
    if bevel: b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 6
    return o

def lathe_at(prof, p, m, s=1, r=(0, 0, 0)): return inst("l", lathe(prof), [p], rot(*r), np.array([[s] * 3], float), m)

# ---------- Zado, measured from the app's own picture ----------
PROF = np.array([[.001, .07], [.32, .07], [.66, .13], [.90, .25], [1.02, .43], [1.065, .66], [1.06, .90], [.99, 1.18], [.845, 1.47], [.62, 1.73], [.33, 1.93], [.001, 2.0]])
def smooth_prof(p, n=60):   # Catmull-Rom through the measured points
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); o = []
    for t in np.linspace(0, len(p) - 1.0001, n):
        i = int(t); u = t - i; a, b, c, d = q[i:i + 4]
        o.append(.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    o = np.array(o); o[:, 0] = np.maximum(o[:, 0], .001); return o
SP = smooth_prof(PROF); DEPTH = .94
def skin(x, z, off=0):   # point on the front of the body
    r = np.interp(z, SP[8:, 1], SP[8:, 0]); return (x, -math.sqrt(max(r * r - x * x, 0)) * DEPTH - off, z)

BLACK = mat("#14181F", .25, coat=.6); WHITE = mat("#FFFFFF", .3); LEAFY = mat("#45BF68", .4, trans=.25); STEM = mat("#2E8B4A", .5)
def zado(at=(0, 0, 0), k=1, yaw=0, c="#2FC488", limb="#27B57C", eyes="happy", arms=(0, 0), hat=None, crest=True):
    before = set(S.objects); body, lm = mat(c, .34, sss=.18, coat=.35), mat(limb, .36, sss=.15, coat=.3)
    V, F = lathe(SP, 96); V[:, 1] *= DEPTH; add("body", V, F, body)
    for s in (-1, 1):
        ell((s * .42, -.18, .09), (.25, .32, .115), lm)
        up = arms[0 if s < 0 else 1]   # 0 at rest .. 1 straight up
        ell((s * (1.08 + .10 * up), -.24, .68 + .42 * up), (.165, .15, .25), lm, (0, s * (-.65 + 1.25 * up), 0))
        if eyes == "happy":
            tube([skin(s * .32 + .155 * math.cos(a), .93 + .20 * math.sin(a), .012) for a in np.linspace(.12, math.pi - .12, 9)], .036, BLACK)
        else:
            p = skin(s * .32, .98); ell(p, (.105, .05, .14), BLACK, (.12, 0, s * .28))
            ell(skin(s * .32 + .035, 1.04, .045), (.034, .016, .04), WHITE); ell(skin(s * .32 - .035, .92, .045), (.017, .01, .019), WHITE)
        tube([skin(s * .34 + .085 * math.cos(a), 1.215 + .055 * math.sin(a), .006) for a in np.linspace(.3, math.pi - .3, 6)], .013, BLACK)
        ell(skin(s * .57, .735, -.030), (.135, .045, .085), mat("#FF9DAE", .6, sss=.1), (.05, 0, s * .62))
    n = 14; a = np.linspace(math.pi, 2 * math.pi, n); top = np.linspace(-.13, .13, n)   # open smile
    P = [skin(x, .80, .010) for x in top] + [skin(.13 * math.cos(q), .80 + .17 * math.sin(q), .012) for q in a]
    add("mouth", P, [[i, i + n, i + n + 1, i + 1] for i in range(n - 1)], mat("#6A1622", .4))
    ell(skin(0, .672, .008), (.075, .012, .034), mat("#FF6F8E", .4))
    if crest:
        tube([(0, 0, 1.93), (.01, 0, 2.12), (0, 0, 2.27)], (.042, .034, .030), STEM)
        for s in (-1, 1): ell((s * .165, 0, 2.31), (.19, .085, .030), LEAFY, (0, s * -.42, 0))
    if hat == "chef":
        w = mat("#FFFFFF", .75, sss=.1); lathe_at([(.001, 0), (.42, 0), (.44, .03), (.43, .30), (.40, .32), (.001, .32)], (0, 0, 1.76), w)
        for i in range(7): q = i / 7 * 2 * math.pi; ell((.27 * math.cos(q), .27 * math.sin(q), 2.2), (.25, .25, .23), w)
        ell((0, 0, 2.32), (.32, .32, .24), w)
    e = bpy.data.objects.new("zado", None); S.collection.objects.link(e)
    for o in set(S.objects) - before - {e}: o.parent = e
    e.location, e.scale, e.rotation_euler = at, (k, k, k), (0, 0, yaw); return e

# ---------- garden ----------
def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def road(y): return .75 * np.sin((np.asarray(y) - .5) * .33) * ss(np.asarray(y), 0, 4) + .02 * np.asarray(y) * 0
def H(x, y):
    x, y = np.asarray(x, float), np.asarray(y, float); far = ss(np.hypot(x * 1.2, y), 3, 16)
    return far * (.45 * np.sin(x * .38 + 1) + .35 * np.sin(y * .31 + x * .15)) + ss(y, 14, 44) * (2.2 + 1.3 * np.sin(x * .16 + 2) + .6 * np.sin(x * .4)) + ss(np.abs(x - road(y)), 1.5, 7) * .5 * ss(y, 0, 5)
def on(x, y, up=0): return (float(x), float(y), float(H(x, y)) + up)
CAM = Vector((0, -8.6, 1.75))

def ground(c):
    x, y = np.linspace(-36, 36, 180), np.linspace(-9, 60, 180); X, Y = np.meshgrid(x, y, indexing="ij")
    add("ground", np.stack([X, Y, H(X, Y)], -1).reshape(-1, 3), gridF(180, 180, False), mat(c, .95))

def field(n, d0=3.5, d1=40, pw=1.7, clear=.62):   # random points inside what the camera sees, denser near it
    d = d0 + (d1 - d0) * g.random(n) ** pw; y = CAM.y + d; x = (g.random(n) * 2 - 1) * (.31 * d + 1.0)
    k = (np.abs(x - road(y)) > clear + .12 * np.sin(y * 3)) | (y < -1.0); return x[k], y[k], d[k]

def grass(c, c2, n=170000, tall=1.0):
    blade = np.array([[-.5, 0, 0], [.5, 0, 0], [.38, .10, .55], [-.38, .10, .55], [.06, .34, 1], [-.06, .34, 1]]), np.array([[0, 1, 2, 3], [3, 2, 4, 5]])
    x, y, d = field(n); near = 1 - .72 * np.exp(-((x / 1.25) ** 2 + ((y + .6) / 1.5) ** 2) ** 2)
    h = (.13 + .17 * g.random(len(x))) * near * tall * (1 + .02 * d); w = .020 + .0022 * d
    inst("grass", blade, np.c_[x, y, H(x, y) - .01], rot(g.normal(0, .22, len(x)), g.normal(0, .22, len(x)), g.random(len(x)) * 6.283), np.c_[w, h, h], mat(c, .6, c2, trans=.35))

def path(c, c2):
    y = np.arange(-1.6, 34, .34); q = np.concatenate([np.c_[road(y) + o + g.normal(0, .05, len(y)), y + o * .4 + g.normal(0, .05, len(y))] for o in (-.40, 0, .40)])
    s = g.uniform(.15, .20, len(q)); inst("stones", ball(14, 8), np.c_[q, H(q[:, 0], q[:, 1]) + .01], rot(0, 0, g.random(len(q)) * 6), np.c_[s, s * .8, s * .28], mat(c, .8, c2))

PET = (lambda b: (b[0] * [.5, .17, .09] + [.5, 0, .05], b[1]))(ball(8, 5))
FLOWER = np.concatenate([PET[0] @ rot(0, -.35, i * 2 * math.pi / 6)[0].T for i in range(6)]), np.concatenate([PET[1] + i * len(PET[0]) for i in range(6)])
def flowers(n, cols, size=.105, tall=(.22, .5), emit=0):
    for c, c2 in cols:
        x, y, d = field(int(n * .55), 4.6, 28, 1.15, .8); k = (np.hypot(x / 1.45, (y + .4) / 1.2) > 1) & ~((np.abs(x) < 1.0) & (y < 0)); x, y = x[k], y[k]; z = H(x, y); h = g.uniform(*tall, len(x)); s = size * g.uniform(.75, 1.3, len(x))
        R = rot(g.uniform(.2, .9, len(x)), g.normal(0, .25, len(x)), g.normal(0, .5, len(x)))
        m = mat(c, .55, trans=.25, emit=emit); inst("fl", FLOWER, np.c_[x, y, z + h], R, np.c_[s, s, s], m)
        inst("fc", ball(8, 6), np.c_[x, y, z + h] + np.einsum("nij,j->ni", R, [0, 0, 1.]) * s[:, None] * .12, R, np.c_[s, s, s * .7] * .26, mat(c2, .6, emit=emit))
        inst("fs", ball(6, 5), np.c_[x, y, z + h / 2], rot(0, 0, 0), np.c_[h * 0 + .010, h * 0 + .010, h / 2], STEM)

BARK = mat("#7A5134", .9)
LEAF = np.array([[0, 0, 0], [.34, .5, .10], [0, 1, 0], [-.34, .5, .10]]), np.array([[0, 1, 2, 3]])
def tree(x, y, k, c, c2, fruit=None, n=5200, fn=26, emit=0):   # returns crown blobs, so things can hang from them
    b = np.array(on(x, y)); tube([b + (0, 0, -.2), b + (.10 * k, 0, .9 * k), b + (-.06 * k, 0, 1.7 * k), b + (0, 0, 2.7 * k)], np.array([.24, .15, .12, .07]) * k, BARK)
    B = np.array([[0, 0, 3.15, 1.0], [-.75, -.1, 2.65, .72], [.78, .05, 2.7, .74], [.1, -.55, 2.55, .72], [-.35, .3, 3.65, .62], [.45, -.1, 3.6, .60], [0, .6, 2.7, .7]]); B[:, :3] = B[:, :3] * k + b; B[:, 3] *= k
    core = mat(c, .9)
    for q in B: ell(q[:3], (q[3] * .86,) * 3, core, hi=False)
    i = g.integers(0, len(B), n); v = g.normal(size=(n, 3)); v /= np.linalg.norm(v, axis=1)[:, None]; P = B[i, :3] + v * (B[i, 3] * g.uniform(.80, 1.07, n))[:, None]
    s = g.uniform(.15, .25, n) * k ** .5; inst("leaves", LEAF, P, rot(g.uniform(-.9, .5, n), g.normal(0, .5, n), np.arctan2(v[:, 1], v[:, 0]) - math.pi / 2 + g.normal(0, .5, n)), np.c_[s, s, s], mat(c, .5, c2, trans=.4, emit=emit))
    if fruit:
        i = g.integers(0, len(B), fn); v = g.normal(size=(fn, 3)); v[:, 1] = -abs(v[:, 1]) - .4; v[:, 2] -= .2; v /= np.linalg.norm(v, axis=1)[:, None]
        r = np.full((fn, 3), .115 * k ** .5); inst("fruit", ball(20, 14), B[i, :3] + v * (B[i, 3] * 1.05)[:, None], rot(0, 0, 0), r, mat(fruit, .28, coat=.5, sss=.1))
    return B

def clouds(at, c="#FFFFFF", emit=.12):
    m = mat(c, 1, sss=.3, emit=emit)
    for x, y, z, k in at:
        for i in range(8): ell((x + (i - 3.5) * .55 * k, y + g.normal(0, .3) * k, z + (.42 * math.sin((i + .5) / 8 * math.pi) + g.normal(0, .06)) * k), np.array([.62, .5, .44 + .2 * math.sin((i + .5) / 8 * math.pi)]) * k, m, hi=True)

def island(x, y, z, k, c, c2):   # a floating piece of garden: the next world, seen from this one
    lathe_at([(.001, -1.5), (.18, -1.2), (.42, -.8), (.80, -.35), (1.02, -.08), (1.0, .02), (.001, .10)], (x, y, z), mat("#A9805A", .95), k)
    ell((x, y, z + .02 * k), (1.03 * k, 1.03 * k, .15 * k), mat(c, .8)); n = 1300
    a, r = g.random(n) * 6.283, np.sqrt(g.random(n)) * k; s = g.uniform(.08, .16, n) * k; inst("ig", LEAF, np.c_[x + np.cos(a) * r, y + np.sin(a) * r, np.full(n, z + .10 * k)], rot(g.uniform(.9, 1.6, n), 0, g.random(n) * 6.3), np.c_[s, s, s], mat(c, .6, c2, trans=.3))
    for dx, q in ((-.4, .7), (.35, .5)): tube([(x + dx * k, y, z), (x + dx * k, y, z + q * k)], .05 * k, BARK); ell((x + dx * k, y, z + (q + .3) * k), (.36 * k, .36 * k, .42 * k), mat(c2, .7), hi=True)

COIN = [(.001, -.07), (.92, -.07), (1, -.05), (1, .05), (.96, .07), (.84, .07), (.80, .035), (.001, .035)]
def coins(P, s, R=None, m=None):
    T = lathe(COIN, 40); n = len(P); return inst("coins", T, P, rot(math.pi / 2 + g.normal(0, .15, n), 0, g.normal(0, .5, n)) if R is None else R, np.c_[s, s, s], m or GOLD)
GOLD = mat("#FFC02E", .26, metal=.55, coat=.5)

def motes(n, c, k, r=(.012, .03)):
    d = g.uniform(9.8, 20, n); s = g.uniform(*r, n); inst("motes", ball(8, 6), np.c_[(g.random(n) * 2 - 1) * .32 * d, CAM.y + d, g.uniform(.3, 5.5, n)], rot(0, 0, 0), np.c_[s, s, s], mat(c, .5, emit=k))

def petals(n, c, c2, lo=.6, hi=5.2):
    d = g.uniform(5, 15, n); s = g.uniform(.05, .10, n); inst("petals", LEAF, np.c_[(g.random(n) * 2 - 1) * .32 * d, CAM.y + d, g.uniform(lo, hi, n)], rot(*(g.random((3, n)) * 6.3)), np.c_[s, s, s], mat(c, .5, c2, trans=.4))

def butterfly(p, c, k=.2, yaw=0):
    m = mat(c, .5, trans=.3)
    for s in (-1, 1): ell((p[0] + s * k * .55, p[1], p[2] + k * .35), (k * .55, k * .03, k * .42), m, (0, s * -.5, yaw)); ell((p[0] + s * k * .4, p[1], p[2] - k * .22), (k * .36, k * .03, k * .3), m, (0, s * .5, yaw))
    ell(p, (k * .07, k * .07, k * .4), BLACK)

def sky(top, mid, low, k=1):
    w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; n, l = w.node_tree.nodes, w.node_tree.links
    t, x, r = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeValToRGB"); e = r.color_ramp.elements
    e[0].position, e[0].color = 0, lin(low); e[1].position, e[1].color = .42, lin(top); q = e.new(.14); q.color = lin(mid)
    l.new(t.outputs["Generated"], x.inputs[0]); l.new(x.outputs[2], r.inputs[0]); l.new(r.outputs[0], n["Background"].inputs[0]); n["Background"].inputs[1].default_value = k

def sun(e, c, elev, az, soft=3):   # az 0 = from behind the camera, + = from the right, 180 = into the lens
    d = bpy.data.lights.new("sun", "SUN"); d.energy, d.color, d.angle = e, lin(c)[:3], math.radians(soft); o = bpy.data.objects.new("sun", d); S.collection.objects.link(o)
    a, b = math.radians(az), math.radians(elev); o.rotation_euler = Vector((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b))).to_track_quat("Z", "Y").to_euler()

def lamp(p, e, c, r=.3):
    d = bpy.data.lights.new("p", "POINT"); d.energy, d.color, d.shadow_soft_size = e, lin(c)[:3], r; o = bpy.data.objects.new("p", d); o.location = p; S.collection.objects.link(o)

HAZE = ("#DDF3F0", .55)
G1, G2 = "#3E9B4F", "#8CCB5E"
if WORLD == "hero":
    sky("#5DB8E8", "#A9DEEF", "#FFF1D2"); sun(4.2, "#FFE9C4", 38, 55); ground("#3F8F47"); grass(G1, "#9AD362"); path("#F4E6CB", "#DCC7A0")
    zado(arms=(.15, 1), eyes="happy")
    tree(-3.0, 3.2, 1.0, "#2F8F4C", "#7CCB5C", "#FF7A3D"); tree(3.3, 4.6, 1.1, "#F29AB4", "#FFD3DC"); tree(-5.2, 11, 1.3, "#F2B04A", "#FFD98A"); tree(5.6, 13, 1.4, "#2F8F4C", "#8AD063", "#E8413C"); tree(-1.9, 18, 1.3, "#F29AB4", "#FFD3DC"); tree(3.0, 24, 1.6, "#3D9D55", "#8AD063")
    flowers(420, [("#FFFFFF", "#F6B93B"), ("#FF8FB0", "#FFE08A"), ("#FFC845", "#C96A1E")]); clouds([(-5.5, 26, 11.2, 1.5), (6.5, 30, 9.5, 1.8), (1, 44, 14.5, 2.2)])
    island(-2.6, 15, 6.6, .9, G1, "#F2B02E"); island(3.4, 17, 7.6, 1.15, G1, "#A78BFA"); petals(70, "#FFB7C9", "#FFE3EA"); butterfly((-1.55, -1.2, 1.9), "#FFB52E", .17); butterfly((1.7, -.2, 2.7), "#7FA8FF", .14)
elif WORLD == "money":
    HAZE = ("#FFE6B0", .50); sky("#FF9E6B", "#FFD08A", "#FFF3CF", 1.1); sun(3.6, "#FFD08A", 22, 128, 2); sun(2.3, "#FFF0D8", 40, -28, 12); ground("#7F9A3A"); grass("#6FA03A", "#D9CE55"); path("#FFE9B8", "#E8C277")
    zado(arms=(1, .1), eyes="open"); coins([(-1.28, -.36, 1.62)], np.array([.36]), rot(math.pi / 2, 0, .25))
    for x, y, k in ((-2.9, 3.0, 1.0), (3.1, 3.8, 1.08), (-5.0, 10, 1.3), (5.2, 12, 1.4), (-1.6, 19, 1.4), (3.2, 25, 1.6)):
        B = tree(x, y, k, "#6E9A34", "#E3CB52"); n = 26; i = g.integers(0, 7, n); v = g.normal(size=(n, 3)); v[:, 1] = -abs(v[:, 1]) - .6; v /= np.linalg.norm(v, axis=1)[:, None]; coins(B[i, :3] + v * (B[i, 3] * 1.12)[:, None], np.full(n, .165 * k))
    for x, y, n in ((1.55, -.9, 4), (1.95, -.35, 9), (2.05, -1.25, 2), (-1.75, -.2, 6), (-2.15, .5, 11)):   # savings that grow step by step
        coins(np.array([(x + g.normal(0, .015), y + g.normal(0, .015), H(x, y) + .04 + i * .075) for i in range(n)]), np.full(n, .27), rot(0, 0, 0)); s = np.array(on(x, y, .04 + n * .075)); tube([s, s + (0, 0, .16)], .012, STEM)
        for q in (-1, 1): ell(s + (q * .07, 0, .18), (.085, .04, .014), LEAFY, (0, q * -.4, 0))
    t = np.linspace(0, 1, 24); X = np.array([-.42, .42]); pap = mat("#FFFDF4", .8, trans=.2)   # the bank receipt, hung out to dry
    V = np.array([(1.95 + x, 1.9 + .22 * math.sin(q * 5), 3.35 - 1.65 * q) for q in t for x in X]); add("bill", V, [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(23)], pap)
    for i, (w, c) in enumerate(((.5, "#0B6B4E"), (.62, "#B9B3A4"), (.62, "#B9B3A4"), (.4, "#B9B3A4"), (.62, "#D95726"))): z = 3.10 - i * .25; q = (3.35 - z) / 1.65; box((1.95 + (.62 - w) / 2, 1.9 + .22 * math.sin(q * 5) - .015, z), (w, .012, .065 if i else .11), mat(c, .7), 0)
    flowers(330, [("#FFF3C9", "#E09A1F"), ("#FFB03B", "#A4511A")]); clouds([(-5, 28, 10.5, 1.6), (6, 32, 12.5, 1.9)], "#FFE2BE", .2); motes(110, "#FFD36B", 5); petals(45, "#F2C14A", "#FFE39A")
elif WORLD == "kitchen":
    HAZE = ("#E6F6DA", .55); sky("#7CC8E8", "#C6EBE2", "#FFF6DA"); sun(4.3, "#FFEBC8", 42, -50); ground("#6B8F3C"); grass("#4C9F45", "#A5D65C", tall=.85); path("#EBD3A8", "#CFA877")
    zado(arms=(.1, .9), hat="chef", crest=False)
    OR, TO, EG, GR = mat("#F47B20", .42, sss=.15, coat=.2), mat("#E5342B", .2, sss=.15, coat=.7), mat("#51265F", .18, coat=.8), mat("#3BA449", .5, trans=.2)
    def tuft(p, k, n=9):
        for i in range(n): a = i / n * 6.283; q = np.array(p); tube([q, q + np.array([.10 * math.cos(a), .10 * math.sin(a), .45]) * k, q + np.array([.34 * math.cos(a), .34 * math.sin(a), .72]) * k], np.array([.035, .035, .012]) * k, GR)
    def carrot(x, y, k, r=(0, 0, 0)): lathe_at([(.001, -1.4), (.12, -1.1), (.27, -.5), (.40, .05), (.42, .25), (.30, .40), (.001, .42)], on(x, y, .52 * k), OR, k, r); tuft(on(x, y, .9 * k), k * .95)
    def tomato(x, y, z, k):
        lathe_at([(.001, .02), (.45, 0), (.85, .2), (1, .6), (.88, 1.0), (.5, 1.22), (.15, 1.16), (.001, 1.12)], (x, y, z), TO, k)
        for i in range(5): a = i / 5 * 6.283 + .3; ell((x + .27 * k * math.cos(a), y + .27 * k * math.sin(a), z + 1.21 * k), (.32 * k, .10 * k, .035 * k), GR, (0, .12, a))
        tube([(x, y, z + 1.15 * k), (x + .05 * k, y, z + 1.45 * k)], .05 * k, STEM)
    def egg(x, y, k):
        p = on(x, y); lathe_at([(.001, 0), (.5, .06), (.74, .45), (.70, .9), (.48, 1.4), (.34, 1.75), (.2, 1.92), (.001, 1.95)], p, EG, k, (0, .12, 0)); ell((p[0] + .22 * k, p[1], p[2] + 1.84 * k), (.36 * k, .36 * k, .17 * k), GR); tube([(p[0] + .22 * k, p[1], p[2] + 1.9 * k), (p[0] + .32 * k, p[1], p[2] + 2.3 * k)], .07 * k, STEM)
    for x, y, k in ((-1.95, .1, .85), (-2.5, 1.4, 1.2), (2.6, 3.6, 1.3), (-2.0, 5.4, 1.2), (3.8, 8, 1.6), (-4.9, 9, 1.8)): carrot(x, y, k)
    tomato(1.95, .1, float(H(1.95, .1)), .52); tomato(1.45, -1.25, 0, .25); tomato(2.05, -1.0, 0, .19); tomato(-3.7, 4.2, float(H(-3.7, 4.2)), 1.1); egg(2.35, 1.6, .95); egg(-3.0, 8.5, 1.4); egg(5.4, 12, 2)
    w = mat("#FDFDFB", .4, coat=.3); box((-1.62, -1.15, .37), (.40, .40, .70), w, .03, (0, 0, .3)); box((-1.62, -1.15, .84), (.40, .10, .24), w, .03, (0, 0, .3)); box((-1.62, -1.15, .34), (.406, .406, .26), mat("#3E8EDE", .4), .02, (0, 0, .3))
    for x, y, k in ((-4.4, 14, 1.5), (4.0, 17, 1.6), (.3, 24, 1.6)): tree(x, y, k, "#2F8F4C", "#8AD063", "#FFB52E")
    flowers(300, [("#FFFFFF", "#F6B93B"), ("#FFD84D", "#C98A1E")]); clouds([(-5, 28, 11, 1.6), (6, 31, 9.8, 1.8)]); butterfly((-1.2, -1.0, 2.35), "#FF8A5C", .16)
    n = 34; a = g.random(n) * 6.283; r = g.uniform(1.4, 3.2, n); P = np.c_[r * np.cos(a), r * np.sin(a) * .5 + .8, g.uniform(3.0, 4.9, n)]; s = g.uniform(.05, .10, n)   # ingredients in the air
    inst("fly1", ball(16, 10), P[:14], rot(0, 0, 0), np.c_[s, s, s][:14], TO); inst("fly2", LEAF, P[14:], rot(*(g.random((3, 20)) * 6)), np.c_[s, s, s][14:] * 2.6, GR)
elif WORLD == "medicine":
    HAZE = ("#5B6FB8", .55); sky("#141B4D", "#34408C", "#8E8FD6", .9); sun(1.7, "#B9C8FF", 40, -140, 4); sun(.9, "#CFD8FF", 35, 25, 25); ground("#23505A"); grass("#1F6B62", "#5FB79A"); path("#C9CDF2", "#8F97D0")
    zado(eyes="open", arms=(0, .75)); lamp((1.75, -1.1, 1.75), 60, "#FFE2A8", .2); lamp((-2.6, -4.2, 3.6), 150, "#C9D6FF", 1)
    M = np.array([1.7, 30, 13.2]); moon = mat("#FFF4D2", .8, emit=1.5); inst("moon", lathe([(.001, -.2), (.95, -.2), (1, 0), (.95, .2), (.001, .2)], 96), [M], rot(math.pi / 2, 0, 0), np.array([[3.1] * 3]), moon); dk = mat("#33407F", .6)   # the moon is a clock: nine in the evening
    for i in range(12): a = i / 12 * 6.283; ell(M + (2.55 * math.sin(a), -.75, 2.55 * math.cos(a)), (.13 if i % 3 else .22, .05, .13 if i % 3 else .22), dk)
    tube([M + (0, -.8, 0), M + (0, -.8, 2.05)], .10, dk); tube([M + (0, -.8, 0), M + (-1.45, -.8, 0)], .14, dk); ell(M + (0, -.85, 0), (.24, .1, .24), dk)
    CA = [("#FF7D6B", 1), ("#6EE7B7", 1), ("#FFC95C", 1), ("#8FB4FF", 1)]; hw = mat("#F8FAFF", .25, coat=.7, emit=.25); half = [(.20, 0), (.20, .26)] + [(.20 * math.cos(a), .26 + .20 * math.sin(a)) for a in np.linspace(.2, 1.55, 8)]; low = [(r, -z) for r, z in half][::-1]
    def capsule(p, k, c, r): lathe_at(half, p, mat(c, .22, coat=.8, emit=.55), k, r); lathe_at(low, p, hw, k, r)
    for x, y, k, i in ((-1.75, -.9, .85, 0), (-2.2, .3, 1.15, 1), (1.75, -.25, 1.0, 2), (2.35, 1.0, 1.35, 3), (-2.7, 2.4, 1.6, 3), (2.7, 3.8, 1.8, 0), (-3.4, 5.6, 2.0, 2), (4.0, 7.5, 2.4, 1), (-1.9, 8.5, 2.0, 0), (1.9, 12, 2.4, 2)):   # flowers that open into capsules
        p = np.array(on(x, y)); h = 1.05 * k; q = p + (.08 * k, 0, h); tube([p, p + (-.07 * k, 0, h * .5), q], .035 * k, STEM); capsule(q + (0, 0, .42 * k), k, CA[i][0], (.15, g.normal(0, .25), 0))
        for s in (-1, 1): ell(p + (s * .20 * k, 0, h * .42), (.24 * k, .10 * k, .03 * k), LEAFY, (0, s * -.5, 0))
        for a in np.arange(5) / 5 * 6.283: ell(q + (.17 * k * math.cos(a), .17 * k * math.sin(a), .04 * k), (.20 * k, .11 * k, .035 * k), mat("#C7B8FF", .5, trans=.3), (0, -.45, a))
    for x, y, k in ((-4.6, 13, 1.5), (5, 16, 1.6), (-1.5, 24, 1.7)): tree(x, y, k, "#2B4F86", "#7C8FE0")
    capsule((1.42, -.42, 1.48), .72, "#FF7D6B", (0, .5, 0)); flowers(300, [("#CFC2FF", "#FFE9A8"), ("#9FD8FF", "#FFFFFF")], emit=.35); motes(150, "#FFF0A8", 9, (.010, .022))
    n = 260; a, b = g.uniform(-.5, .5, n), g.uniform(.03, .75, n); s = g.uniform(.04, .13, n); inst("stars", ball(6, 5), np.c_[np.sin(a) * 90, np.cos(a) * 90, 2 + np.tan(b) * 90], rot(0, 0, 0), np.c_[s, s, s], mat("#FFFFFF", .5, emit=5))
elif WORLD == "family":
    HAZE = ("#E7A7A0", .50); sky("#3B3A78", "#B9709A", "#FFC48F", .9); sun(2.4, "#FFB37A", 16, -115, 4); sun(1.0, "#E9D9FF", 45, 25, 25); ground("#3B7A4C"); grass("#367E4B", "#8DBB5A"); path("#FBE0BD", "#D9AE86")
    zado((-.62, -.5, 0), .92, .10, arms=(1, .2)); zado((1.02, -1.0, 0), .52, -.18, "#F2A25C", "#E8924A", arms=(.9, .9)); zado((1.72, -.1, 0), .62, -.2, "#F0A8BE", "#E795AF", eyes="open"); zado((-1.95, -.9, 0), .46, .25, "#8E9CF0", "#7C8BE6", arms=(1, 1))
    wall, tr, lit = mat("#F3DEC0", .85), mat("#C98B5A", .8), mat("#FFD27A", .5, emit=5)   # a house of the Najd, mud walls and stepped edge
    hx, hy = 1.0, 8.0; hz = float(H(hx, hy)) - .3
    box((hx, hy, hz + 1.5), (3.9, 2.6, 3.6), wall, .16); box((hx - 1.2, hy + .2, hz + 3.7), (1.7, 2.0, 1.7), wall, .14)
    for x0, z, w, c in ((hx, 3.42, 3.9, 9), (hx - 1.2, 4.66, 1.7, 5)):
        for i in range(c): x = x0 - w / 2 + (i + .5) * w / c; box((x, hy - (1.2 if c == 9 else .7), hz + z), (w / c * .72, .2, .22), wall, .03); box((x, hy - (1.2 if c == 9 else .7), hz + z + .2), (w / c * .36, .2, .22), wall, .03)
    for x, z, w, h in ((-1.35, 2.1, .55, .8), (1.35, 2.1, .55, .8), (.0, 2.3, .5, .7), (-1.2, 3.85, .55, .7), (-1.35, .95, .5, .55)): box((hx + x, hy - (1.30 if z < 3 else .80), hz + z), (w + .16, .1, h + .16), tr, .03); box((hx + x, hy - (1.36 if z < 3 else .86), hz + z), (w, .1, h), lit, .02); box((hx + x, hy - (1.42 if z < 3 else .92), hz + z), (.05, .06, h), tr, 0)
    box((hx + .35, hy - 1.33, hz + .98), (1.0, .12, 1.75), tr, .06); box((hx + .35, hy - 1.40, hz + .93), (.76, .12, 1.55), lit, .05); lamp((hx + .3, hy - 2.3, hz + 1.6), 260, "#FFC06A", .5); lamp((-.5, -3.6, 3.2), 110, "#FFE0C0", 1)
    BU = mat("#FFD98A", .4, emit=14)
    for a, b, sag in (((-3.2, 2.6, 4.1), (3.2, 3.2, 4.3), .75), ((-2.9, 1.2, 3.55), (.8, 6.6, 3.9), .5), ((3.0, 1.6, 3.7), (.9, 6.6, 3.9), .5)):
        t = np.linspace(0, 1, 17); P = np.outer(1 - t, a) + np.outer(t, b); P[:, 2] -= sag * 4 * t * (1 - t); tube(P, .012, BLACK); inst("bulbs", ball(12, 8), P[1:-1] - (0, 0, .08), rot(0, 0, 0), np.full((15, 3), .062) * (1, 1, 1.25), BU)
    for x, y, k in ((-3.2, 2.9, 1.05), (3.3, 3.2, 1.05), (-4.8, 11, 1.5), (5.6, 13, 1.6), (-2, 20, 1.6)): tree(x, y, k, "#2C7348", "#86B555", "#FF8A4A")
    flowers(360, [("#FFFFFF", "#F6B93B"), ("#FF9DB2", "#FFE08A")]); motes(80, "#FFDf90".upper(), 8, (.010, .022)); clouds([(-6, 30, 10.5, 1.6), (6, 34, 13.5, 1.8)], "#F6B9B0", .15)
else:
    HAZE = ("#D5F5E6", .55); sky("#58C2B0", "#A6E6D0", "#FFF6D8"); sun(4.2, "#FFEFCF", 40, 45); ground("#3F8F47"); grass(G1, "#9AD362"); path("#FFF3DC", "#E2D2AC")
    zado((-.72, -.9, 0), .95, .14, arms=(.1, 1), eyes="happy"); fr, sc = mat("#12362B", .2, coat=.8), mat("#DFFBEF", .4, emit=1.1); p = np.array([.55, 2.1, 0]); W, HH = 2.5, 4.7   # the phone is a gate
    fb = box(p + (0, 0, HH / 2 - .1), (W, .26, HH), fr, .12, (0, 0, -.10)); q = lambda x, z, d=.15: p + (x * .995 - d * .1, -d - x * .1, z)
    box(q(0, HH / 2 - .1, .10), (W - .22, .10, HH - .22), sc, .045, (0, 0, -.10)); box(q(0, HH - .42, .17), (.62, .05, .13), fr, .024, (0, 0, -.10))
    for i, (c, w) in enumerate((("#0B6B4E", 1.9), ("#FBE3B0", 1.9), ("#FFD0BD", 1.9))): box(q(0, 3.55 - i * .72, .19), (w, .08, .56), mat(c, .5, emit=.15), .038, (0, 0, -.10)); ell(q(.68, 3.55 - i * .72, .26), (.16, .05, .16), mat(("#F2B02E", "#F47B20", "#FF7D6B")[i], .3, emit=.3)); box(q(-.22, 3.63 - i * .72, .245), (.85, .02, .08), mat("#FFFFFF" if i == 0 else "#7A5A3A", .6), 0); box(q(-.02, 3.45 - i * .72, .245), (.45, .02, .06), mat("#BFE8D6" if i == 0 else "#B79A78", .6), 0)
    n = 1500; a = g.random(n); P = np.where(a < .4, -1, 1) * (W / 2 + g.uniform(-.06, .12, n)); z = g.random(n) ** 1.5 * HH; o = a > .8; P = np.where(o, (g.random(n) - .5) * W, P); z = np.where(o, HH - .12 + g.uniform(-.05, .14, n), z); s = g.uniform(.10, .20, n)   # ivy climbs it
    inst("ivy", LEAF, np.array([q(x, k, .16) for x, k in zip(P, z)]), rot(g.uniform(-1.6, .3, n), g.normal(0, .5, n), g.uniform(-1, 1, n)), np.c_[s, s, s], mat("#2F8F4C", .5, "#8AD063", trans=.35)); k = g.choice(n, 70, False); inst("ivf", FLOWER, np.array([q(P[i], z[i], .26) for i in k]), rot(1.3, 0, 0), np.full((70, 3), .10), mat("#FFFFFF", .5))
    tree(-3.1, 3.2, 1.05, "#F29AB4", "#FFD3DC"); tree(3.5, 4.6, 1.1, "#2F8F4C", "#8AD063", "#FF7A3D"); tree(-5, 11, 1.4, "#2F8F4C", "#8AD063"); tree(5.4, 13, 1.4, "#F2B04A", "#FFD98A"); flowers(430, [("#FFFFFF", "#F6B93B"), ("#FF8FB0", "#FFE08A"), ("#B9A4FF", "#FFE9A8")])
    clouds([(-5.5, 27, 10.5, 1.6), (6.5, 31, 13, 1.8)]); coins(np.array([(1.95, -.2, 2.5), (-1.75, .4, 3.7), (2.0, .6, 4.4)]), np.array([.20, .17, .15])); petals(80, "#FFB7C9", "#FFFFFF"); butterfly((-1.9, -1.0, 2.3), "#FFB52E", .17)

# ---------- camera, haze, glow ----------
c = bpy.data.cameras.new("cam"); o = bpy.data.objects.new("cam", c); S.collection.objects.link(o); S.camera = o; c.sensor_fit = "VERTICAL"; c.sensor_height = 24; c.lens = 35; c.clip_end = 300
o.location = CAM; o.rotation_euler = (Vector((0, 0, 2.12)) - CAM).to_track_quat("-Z", "Y").to_euler(); c.dof.use_dof = True; c.dof.focus_distance = 7.7; c.dof.aperture_fstop = 1.1
S.render.engine = "CYCLES"; S.cycles.samples = SAMPLES; S.cycles.use_denoising = True; S.cycles.denoiser = "OPENIMAGEDENOISE"; S.cycles.adaptive_threshold = .03; S.cycles.max_bounces = 6; S.cycles.transparent_max_bounces = 4; S.cycles.sample_clamp_indirect = 6
S.render.resolution_x, S.render.resolution_y, S.render.resolution_percentage = 1080, 1350, PCT; S.render.threads_mode = "AUTO"
S.view_settings.view_transform = "Khronos PBR Neutral"; S.view_settings.exposure = -.1
for m in bpy.data.materials:   # haze lives in the materials, by distance, so edges stay clean
    if m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value >= 1: continue
    n, l = m.node_tree.nodes, m.node_tree.links; out = n["Material Output"].inputs[0]; src = out.links[0].from_socket
    d, mr, lp, mu, e, x = (n.new("ShaderNode" + k) for k in ("CameraData", "MapRange", "LightPath", "Math", "Emission", "MixShader"))
    mr.inputs[1].default_value, mr.inputs[2].default_value, mr.inputs[4].default_value = 12, 62, HAZE[1]; mu.operation = "MULTIPLY"; e.inputs[0].default_value = lin(HAZE[0])
    l.new(d.outputs["View Distance"], mr.inputs[0]); l.new(mr.outputs[0], mu.inputs[0]); l.new(lp.outputs["Is Camera Ray"], mu.inputs[1]); l.new(mu.outputs[0], x.inputs[0]); l.new(src, x.inputs[1]); l.new(e.outputs[0], x.inputs[2]); l.new(x.outputs[0], out)
S.use_nodes = True; T = S.node_tree; T.nodes.clear(); rl, gl, co = (T.nodes.new("CompositorNode" + k) for k in ("RLayers", "Glare", "Composite"))
gl.glare_type = "FOG_GLOW"; gl.quality = "HIGH"; gl.threshold = 1.2; gl.size = 7; gl.mix = -.8; T.links.new(rl.outputs["Image"], gl.inputs[0]); T.links.new(gl.outputs[0], co.inputs[0])
os.makedirs(OUT, exist_ok=True); S.render.image_settings.file_format = "PNG"; S.render.filepath = os.path.join(os.path.abspath(OUT), WORLD + ".png"); bpy.ops.render.render(write_still=True)
assert os.path.getsize(S.render.filepath) > 1000; print("GARDEN_DONE", WORLD)

"""The cast and the effects of the fight. A shot sets END, HIT, B, does `from cast import *`, writes key poses as dicts (a key only names what changes) and calls play()."""
from villain import *
from mathutils import Quaternion, Euler
IO = {"io": lambda t: t * t * (3 - 2 * t), "in": lambda t: t ** 3, "out": lambda t: 1 - (1 - t) ** 3, "lin": lambda t: t, "cut": lambda t: 0 if t < 1 else 1}
def mix(x, y, t): return tuple(mix(i, j, t) for i, j in zip(x, y)) if isinstance(x, tuple) else x + (y - x) * t
def pose(keys, q, base):   # -> value(name), and the two keys around q; "e" on a key is how the move INTO it is eased
    full, cur = [], dict(base)
    for k in keys: cur = {**cur, "e": "io", **k}; full.append(cur)
    i = max([n for n, k in enumerate(full) if k["f"] <= q] or [0]); a, b = full[i], full[min(i + 1, len(full) - 1)]; t = 0 if a is b else IO[b["e"]](max(0, min(1, (q - a["f"]) / (b["f"] - a["f"]))))
    return (lambda n: mix(a[n], b[n], t)), a, b, t
def own(M, x): return M.inverted() @ x if isinstance(x, Vector) else Vector(x)
def hide(objs, h): [setattr(o, "hide_render", h) for o in objs]

# ---------- Zado: a tuple hand is in his own space, a Vector hand is in the world
ZB = dict(at=(0., 5., 0.), turn=0., lean=0., spin=0., roll=0., sq=0., L=(-.88, -.4, 1.), R=(.88, -.4, 1.), big=(1., 1.), open=(0, 0), face="set", run=0., wind=0., size=.88, legs=0.)
def zmat(q, Z):
    P, a, b, t = pose(Z, q, ZB); s, sq = P("size"), P("sq") + .012 * math.sin(q * .5); c = Matrix.Translation((0, 0, 1.02 * s)); r = math.radians
    return Matrix.Translation(P("at")) @ Matrix.Rotation(r(P("turn")), 4, "Z") @ Matrix.Rotation(r(P("lean")), 4, "X") @ c @ Matrix.Rotation(r(P("spin")), 4, "X") @ Matrix.Rotation(r(P("roll")), 4, "Y") @ c.inverted() @ Matrix.Diagonal((s * (1 + sq * .6), s * (1 + sq * .6), s * (1 - sq), 1))
def zado(q, Z):
    P, a, b, t = pose(Z, q, ZB); M = zmat(q, Z); root.matrix_basis = M; now = b if t > .5 else a; skinf.node_tree.nodes[skinf["face"]].image = FACE[now["face"]]; sq, run = P("sq"), P("run"); air = min(1, max(0, P("at")[2] / .3)) * (1 - min(1, run)); bg = P("big")
    for i, s in enumerate((-1, 1)):
        n = "LR"[i]; h = own(M, a[n]).lerp(own(M, b[n]), t)
        if run: h = h + Vector((0, -.45 * math.sin(q * .8 + i * math.pi), .1)) * run
        w = Vector((s * .56, -.12, 1.0)); out = (h - w).normalized(); mid = (w + h) / 2 + Vector((s * .1, .05, -.12)) * max(0, 1.1 - (h - w).length); reshape(arm[i], sweep((w, mid, h), (.17, .125))[0]); k = "open" if now["open"][i] else "fist"
        hands["open", i].hide_render = k == "fist"; hands["fist", i].hide_render = k == "open"; o = hands[k, i]; o.location = h; o.rotation_quaternion = (out.lerp(Vector((0, 0, 1)), .55).normalized() if k == "open" else out).to_track_quat("-Y", "Z"); o.scale = (bg[i],) * 3
        ph = q * .8 + i * math.pi; fx = s * (.42 + sq * .4); fy = -.06 + s * -.2 * (1 - min(1, run)) + air * (.35 if s < 0 else -.1) + run * -.62 * math.sin(ph) + P("legs") * -.7; fz = .13 - air * .12 + (.16 * air if s > 0 else 0) + run * max(0, math.cos(ph)) * .38 + P("legs") * .12; reshape(leg[i], sweep(((s * .3, 0, .52), (s * .39, fy / 2, .32), (fx, fy, fz)), (.25, .19))[0]); foot[i].location = (fx * 1.03, fy - .07, fz); foot[i].rotation_euler = (air * .7 + run * .6 * math.sin(ph) - P("legs") * 1.2, 0, 0)
        reshape(leaves[i], leafverts(s, .95 + .1 * math.sin(q * .6 + i * 2), -.1 * math.sin(q * .45 + i) - P("wind")))
    return M
ZPARTS = [body, stem, *arm, *leg, *foot, *leaves, *hands.values()]

# ---------- the armoured one: L and R like Zado's hands, feet (x, y, z)
FB = dict(at=(0., 7., 0.), turn=0., back=0., L=(-.75, -.35, 1.7), R=(.75, -.35, 1.7), feet=((-.35, -.1, .1), (.35, .1, .1)), nod=0., blow=0.)
def fmat(q, at, turn, back): return Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Translation((0, 0, 1.5)) @ Matrix.Rotation(math.radians(-back), 4, "X") @ Matrix.Translation((0, 0, -1.6 + .012 * math.sin(q * .3)))
def foe(q, F): P, a, b, t = pose(F, q, FB); at, tu, bk = P("at"), P("turn"), P("back"); M = fmat(q, at, tu, bk); hs = [own(M, a[n]).lerp(own(M, b[n]), t) for n in "LR"]; pose_villain(q, at, tu, bk, M @ hs[0], tuple(hs[1]), P("feet"), P("nod"), P("blow"))

# ---------- the stone one, and what the three become (dark=True)
CELLS = []
def stones(grp, lo, hi, n, gap=.04):
    lo, hi = Vector(lo), Vector(hi); size = hi - lo; R = random.Random(hash((grp, n)) if False else n * 31 + len(CELLS)); seeds, tries = [], 0
    while len(seeds) < n:   # spread out, near the surface
        p = Vector(R.random() for _ in range(3)); ax = R.choice((0, 1, 1, 2)); p[ax] = R.choice((.12, .88)); p = lo + Vector(p[i] * size[i] for i in range(3)); tries += 1
        if all((p - s).length > (size.x * size.y * size.z / n) ** (1 / 3) * .85 * .985 ** (tries / 20) for s in seeds): seeds.append(p)
    for i, s in enumerate(seeds):
        b = bmesh.new(); out = R.uniform(-.02, .1); bmesh.ops.create_cube(b, size=1, matrix=Matrix.Translation((lo + hi) / 2) @ Matrix.Diagonal((*(size + Vector((out,) * 3)), 1)))
        for t in seeds:
            if t is s: continue
            d = (t - s).normalized(); r = bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(s + t) / 2 - d * gap, plane_no=d, clear_outer=True); e = [x for x in r["geom_cut"] if isinstance(x, bmesh.types.BMEdge)]
            if e: bmesh.ops.contextual_create(b, geom=e)
        if len(b.verts) < 4: b.free(); continue
        bmesh.ops.dissolve_limit(b, angle_limit=.02, verts=b.verts, edges=b.edges); bmesh.ops.recalc_face_normals(b, faces=b.faces); c = sum((x.co for x in b.verts), Vector()) / len(b.verts)
        for x in b.verts: x.co = (x.co - c) * .985
        me = bpy.data.meshes.new("stone"); b.to_mesh(me); b.free(); o = bpy.data.objects.new(f"stone{len(CELLS)}", me); col.objects.link(o); me.materials.append(rock3[R.randrange(3)]); me.materials.append(edge); q = o.modifiers.new("chip", "BEVEL"); q.width = .05; q.segments = 1; q.material = 1; q.limit_method = "ANGLE"; inked(o, .022); o.rotation_mode = "QUATERNION"; CELLS.append((o, grp, c))
GROUP = []
def box(lo, hi, m, grp): x, y, z = zip(lo, hi); GROUP.append((fixn(obj("cbox", [(a, b, c) for a in x for b in y for c in z], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], m)), grp, Vector()))
def build_giant(dark=False):
    global rock3, edge
    tones = (("#17141c", "#36323f", "#565163"), ("#131118", "#2f2b38", "#4b4657"), ("#1b1721", "#3d3847", "#605a6e")) if dark else (("#3d1512", "#85301f", "#a9452a"), ("#351312", "#762a1e", "#9a3d27"), ("#451a14", "#933722", "#b85030")); rock3 = [cel(f"stone{i}", *c, None, hi=.6, lo=.1, vary=.55, lit=.3) for i, c in enumerate(tones)]; edge = cel("edge", "#2a2533", "#6b6480", "#a196b8", "#d9c8ff", vary=.2) if dark else cel("edge", "#5a2118", "#b5553a", "#dc8052", "#ffb07a", vary=.2)
    fissure, N, L, S = mat("fissure"); tc = N("TexCoord"); vo = N("TexVoronoi", feature="DISTANCE_TO_EDGE", Scale=1.7); L(tc.outputs["Object"], vo.inputs["Vector"]); cr = N("ValToRGB"); cr.color_ramp.interpolation = "CONSTANT"; e = cr.color_ramp.elements; [e.new(.5) for _ in range(3)]
    for k, p, h in zip(e, (0, .018, .045, .075, .11), ("#fff0ff", "#d58bff", "#9a3dff", "#4d1a96", "#1d0d3a") if dark else ("#fff0b0", "#ffc043", "#ff7a1a", "#a5300f", "#4a1710")): k.position = p; k.color = lin(h)
    L(vo.outputs[0], cr.inputs[0]); em = N("Emission", Strength=1.3); L(cr.outputs[0], em.inputs[0]); L(em.outputs[0], S); black, glow = shine("black", "#1a0b08", 1), shine("eyeglow", "#ff5a3c" if dark else "#ffb02e", 1.9)
    stones("body", (-1.75, -1.2, 1.55), (1.75, 1.2, 5.0), 48); box((-1.6, -1.06, 1.7), (1.6, 1.06, 4.85), fissure, "body")
    for s in (-1, 1):
        stones(f"leg{s}", (s * .95 - .42, -.45, 0), (s * .95 + .42, .45, 1.62), 6, .03); box((s * .95 - .32, -.35, 0), (s * .95 + .32, .35, 1.7), fissure, f"leg{s}")
        g = f"arm{s}"; x = s * 2.2; stones(g, (x - .4, -.5, 2.6), (x + .4, .45, 4.1), 6, .03); stones(g, (x - .55, -.75, 1.5), (x + .55, .5, 2.62), 7, .03); box((x - .3, -.36, 1.75), (x + .3, .34, 4.0), fissure, g)
        box((s * .82 - .24, -1.34, 3.2), (s * .82 + .24, -1.0, 4.35), black, "body"); box((s * .82 - .1, -1.37, 3.36), (s * .82 + .1, -1.2, 4.2), glow, "body")
    if dark:   # the silver knot crowns it, chains bind it
        for i in range(5): o = blade(f"crown{i}", 1.05, 2 * math.pi * i / 5, silver); GROUP.append((o, "crown", Vector()))
        o = egg("crownlight", (0, -.1, 0), (.2, .15, .2), core, line=0); GROUP.append((o, "crown", Vector()))
        for n, (z, tl) in enumerate(((2.15, .5), (2.7, -.55), (3.0, .2))):
            ln = link(f"wrap{n}", .15, .115, .042); per = 52
            for k in range(per):
                a = 2 * math.pi * k / per; pt = lambda a: Vector((2.0 * max(-.93, min(.93, 1.25 * math.cos(a))), 1.45 * max(-.93, min(.93, 1.25 * math.sin(a))), z + tl * math.cos(a))); o = ln if k == 0 else ln.copy()
                if k: col.objects.link(o)
                GROUP.append((o, "body", (Matrix.Translation(pt(a)) @ ((pt(a + .05) - pt(a - .05)).to_track_quat("Z", "Y") @ Quaternion((0, 0, 1), math.pi / 2 * (k % 2) + .4)).to_matrix().to_4x4())))
    GROUP[:] = GROUP + [(o, g, c) for o, g, c in CELLS]
CB = dict(at=(0., 9., 0.), turn=0., tip=0., lift=0., roll=0., L=(0., 0.), R=(0., 0.), reach=(1., 1.), step=(0., 0.), size=1.)   # L, R: how far each arm is raised to the front, and out to the side, in degrees
def cmat(q, K):
    P, a, b, t = pose(K, q, CB); r = math.radians; T = Matrix.Translation(P("at")) @ Matrix.Rotation(r(P("turn")), 4, "Z") @ Matrix.Scale(P("size"), 4); hip = Matrix.Translation((0, 0, 1.5)); g = {"body": T @ hip @ Matrix.Rotation(r(P("tip")), 4, "X") @ Matrix.Rotation(r(P("roll")), 4, "Y") @ hip.inverted() @ Matrix.Translation((0, 0, .03 * math.sin(q * .2) + P("lift")))}
    for i, s in enumerate((-1, 1)):
        up, side = P("LR"[i]); p = Matrix.Translation((s * 2.2, 0, 3.8)); g[f"arm{s}"] = g["body"] @ p @ Matrix.Rotation(r(-s * side), 4, "Y") @ Matrix.Rotation(r(-up), 4, "X") @ Matrix.Diagonal((1, 1, P("reach")[i], 1)) @ p.inverted(); p = Matrix.Translation((s * .95, 0, 1.6)); g[f"leg{s}"] = T @ p @ Matrix.Rotation(r(-P("step")[i]), 4, "X") @ p.inverted()
    g["crown"] = g["body"] @ Matrix.Translation((0, -.55, 5.75)) @ Matrix.Rotation(q * .03, 4, "Y"); return g
def giant(q, K):
    g = cmat(q, K)
    for o, grp, c in GROUP:
        if o.name in FREED and q >= FREED[o.name]: continue
        o.matrix_basis = g[grp] @ (c if isinstance(c, Matrix) else Matrix.Translation(c))
def cfist(q, K, s): return cmat(q, K)[f"arm{s}"] @ Vector((s * 2.2, -.12, 1.6))
FREED = {}
def shatter(K, at, t0, radius, push, groups=("body",), delay=2.2):   # stones near `at` break loose at t0 and Bullet takes them
    for o, grp, c in GROUP:
        if grp not in groups or not isinstance(c, Vector) or not c.length: continue
        d = cmat(t0, K)[grp] @ c - at
        if d.length > radius: continue
        t = t0 + int(d.length * delay) // 2 * 2; M = cmat(t, K)[grp] @ Matrix.Translation(c); o.rotation_quaternion = M.to_quaternion(); FREED[o.name] = t; loose(o, t, M.translation.copy(), d.normalized() * random.uniform(2, 5) + Vector(push) * random.uniform(.4, 1.2) + Vector((random.uniform(-1.5, 1.5), random.uniform(-1.5, 1.5), random.uniform(1, 4))), Vector(random.uniform(-6, 6) for _ in range(3)))

# ---------- the pale one in its black glass ball
ORB = []
def build_orb():
    fur = cel("fur", "#a08c9c", "#e6d5bd", "#fff3dc", "#ffffff", hi=.35, lo=-.15, lit=.1); peach = cel("peach", "#d99a8a", "#ffd3b8", "#ffe6d2", "#ffffff", hi=.7, lo=-.5, lit=.05); ink_ = shine("eyes", "#140c14", 1); rose = shine("rose", "#ff8f8f", 1); moon = shine("moonmark", "#8a8fb8", 1); cord = cel("cord", "#3d1a3d", "#7a3a72", "#b06aa6", "#e0a8dc", lit=.1)
    a = lambda *x, **k: ORB.append((egg(*x, **k), "in"))
    a("obody", (0, 0, -.16), (.37, .3, .36), fur); a("ohead", (0, -.02, .28), (.31, .28, .27), fur); a("oface", (0, -.13, .27), (.225, .2, .19), peach, line=.006)
    for s in (-1, 1): a(f"oarm{s}", (s * .38, -.06, -.08), (.1, .1, .2), fur, (0, s * -.5, 0)); a(f"ofoot{s}", (s * .17, -.08, -.5), (.13, .15, .1), fur); a(f"oeye{s}", (s * .095, -.325, .28), (.024, .016, .034), ink_, line=0); a(f"ochk{s}", (s * .145, -.305, .225), (.03, .012, .018), rose, line=0)
    a("omark", (0, -.315, .385), (.032, .014, .02), moon, line=0); a("omouth", (0, -.332, .21), (.03, .01, .008), ink_, line=0)
    m, N, L, S = mat("glass"); fz = N("LayerWeight", Blend=.5); tc = N("TexCoord"); vo = N("TexVoronoi", feature="DISTANCE_TO_EDGE", Scale=2.1); L(tc.outputs["Object"], vo.inputs["Vector"]); lt = N("Math", operation="LESS_THAN"); lt.inputs[1].default_value = .03; L(vo.outputs[0], lt.inputs[0]); gt = N("Math", operation="GREATER_THAN"); gt.inputs[1].default_value = .42; L(fz.outputs["Facing"], gt.inputs[0]); ck = N("Math", operation="MULTIPLY"); L(lt.outputs[0], ck.inputs[0]); L(gt.outputs[0], ck.inputs[1])
    r = N("ValToRGB"); r.color_ramp.interpolation = "CONSTANT"; e = r.color_ramp.elements; e.new(.5); e.new(.5)
    for k, p, v in zip(e, (0, .5, .74, .9), (.06, .3, .8, 1)): k.position = p; k.color = (v, v, v, 1)
    L(fz.outputs["Facing"], r.inputs[0]); rc = N("ValToRGB"); rc.color_ramp.interpolation = "CONSTANT"; e = rc.color_ramp.elements; e.new(.5)
    for k, p, h in zip(e, (0, .74, .93), ("#2a1650", "#0b0718", "#b57bff")): k.position = p; k.color = lin(h)
    L(fz.outputs["Facing"], rc.inputs[0]); x = N("MixShader"); L(r.outputs[0], x.inputs[0]); L(N("BsdfTransparent").outputs[0], x.inputs[1]); em = N("Emission"); L(rc.outputs[0], em.inputs[0]); L(em.outputs[0], x.inputs[2]); y = N("MixShader"); L(ck.outputs[0], y.inputs[0]); L(x.outputs[0], y.inputs[1]); L(N("Emission", Color=lin("#d49bff"), Strength=1.8).outputs[0], y.inputs[2]); L(y.outputs[0], S)
    o = egg("glass", (0, 0, 0), (.86,) * 3, m, line=.018); o.visible_shadow = False; ORB.append((o, "ball")); v = [(0, 0, 0)] + [(math.cos(t) * .84, 0, math.sin(t) * .84) for t in (2 * math.pi * i / 40 for i in range(40))]; o = obj("orbback", v, [(0, i + 1, (i + 1) % 40 + 1) for i in range(40)], shine("orbdark", "#120a26", 1)); ORB.append((o, "back"))
    for i in range(3): o = add_tassel(cord, i); ORB.append((o, "tail"))
def add_tassel(m, i): v, f = sweep(((0, 0, -.86), (.03 * (i - 1), 0, -1.05), (.07 * (i - 1), 0, -1.4)), (.05 if i == 1 else .03, .045), 10, 8); o = fixn(smooth(obj(f"tas{i}", v, f, m))); return inked(o, .008)
OB = dict(at=(0., 7., 2.2), turn=0., tilt=0., size=1.)
def orb(q, K):
    P, a, b, t = pose(K, q, OB); r = math.radians; p = Vector(P("at")) + Vector((0, 0, .07 * math.sin(q * .13))); T = Matrix.Translation(p) @ Matrix.Rotation(r(P("turn")), 4, "Z") @ Matrix.Rotation(r(P("tilt")), 4, "X") @ Matrix.Scale(P("size"), 4); d = (cam.matrix_world.translation - p).normalized()
    for o, k in ORB: o.matrix_basis = {"in": T @ Matrix.Rotation(.12 * math.sin(q * .16), 4, "Y"), "ball": T @ Matrix.Rotation(q * .015, 4, "Z"), "tail": T @ Matrix.Rotation(.15 * math.sin(q * .13 - 1), 4, "Y"), "back": Matrix.Translation(p - d * .4 * P("size")) @ d.to_track_quat("-Y", "Z").to_matrix().to_4x4() @ Matrix.Scale(P("size"), 4)}[k]

# ---------- effects. HUES: needles, ring, light, puffs
HUES = {"hot": (((0, "#ffb03a"), (.45, "#ffe9a8"), (.6, "#fffdf0")), "#ffb055"), "mint": (((0, "#35d9b8"), (.45, "#a6ffe9"), (.6, "#f4fffb")), "#4dffd0"), "violet": (((0, "#8a35ff"), (.45, "#cf9bff"), (.6, "#fbf2ff")), "#a050ff")}; EM = {}
def hue(h): EM[h] = EM.get(h) or energy(h, HUES[h][0], 1.5, (3, 3, 3)); return EM[h]
on2 = lambda t: t + (t + 1) % 2   # drawings change on odd frames
def blast(K, t0, size=1., h="hot", axis=(.9, -.35, .15), n=90, lampk=700, smoke=8, life=14):   # one blow: star, needles, shock ring, lumps of smoke, a flash of light
    t0 = on2(t0); K = Vector(K); o = obj("bang", star(1, 1, 0), [(0, i + 1, (i + 1) % 36 + 1) for i in range(36)], starm); o.location = K; c = o.constraints.new("TRACK_TO"); c.target = cam; c.track_axis, c.up_axis = "TRACK_NEGATIVE_Y", "UP_Z"; show(o, t0, t0 + life); sd = t0; TICK.append(lambda q: t0 <= q < t0 + life and reshape(o, star(q, size * (1.15 * math.exp(-(q - t0) / 5) + .08), sd)))
    R = random.Random(t0); nd = [(Vector((R.gauss(0, 1), R.gauss(-.2, .9), R.gauss(.25, .9))).normalized(), R.uniform(.6, 3.2) * size, R.uniform(.004, .013) * size, R.uniform(7, 22)) for _ in range(n)]
    def nv(q):
        v = []; u = max(0, q - t0 + 1); eye = cam.matrix_world.translation
        for d, far, w, lf_ in nd: k = u / lf_; x = far * (1 - math.exp(-3 * k)); l = far * .4 * max(0, 1 - k); p = K + d * x + Vector((0, 0, -.9 * k * k)); s = d.cross(p - eye).normalized() * w * (2.2 if k < 1 else 0); v += [p - d * l, p + s, p + d * l * .3, p - s]
        return v
    e = obj("needles", nv(t0), [(4 * i, 4 * i + 1, 4 * i + 2, 4 * i + 3) for i in range(n)], hue(h)); show(e, t0, t0 + 23); TICK.append(lambda q: t0 <= q < t0 + 23 and reshape(e, nv(q)))
    if axis: ring(K, t0, 1.35 * size, h, axis, .012)
    lamp("flash", "POINT", K + Vector((-.1, -.5, .15)), HUES[h][1], .3, [(1, 0), (t0 - 1, 0), (t0, lampk * size), (t0 + 5, lampk * .45 * size), (t0 + 16, 40), (max(END, t0 + 17), 0)])
    if smoke: dust(K, t0, smoke, .8 * size, .13 * size)
def ring(K, t0, r, h="mint", axis=(0, 0, 1), th=.02, life=15, m=None):
    t0 = on2(t0); o = torus("wave", 1, th, m or hue(h)); o.location = Vector(K); o.rotation_quaternion = Vector(axis).to_track_quat("Z", "Y"); show(o, t0, t0 + life)
    for f in range(t0, t0 + life + 1, 2): s = r * (.25 + .85 * (1 - math.exp(-(f - t0) / 5))); key(o, "scale", f, (s, s, s * max(.05, .5 - (f - t0) / life * .5)))
    step(o); return o
def stomp(c, t0, k=1.6, h=None): [ring((c[0], c[1], .05 + i * .03), t0 + i * 2, k * (1 + i * .35), axis=(0, 0, 1), th=.025, life=17, m=ringm if h is None else hue(h)) for i in range(3)]
smokem = []
def dust(c, t0, n, reach, big, up=.5, flat=False):
    if not smokem: smokem.extend([cel("puffs", "#2a3038", "#48525e", "#75828f", "#a9bccb", lit=.03), cel("puffl", "#3b4652", "#66747f", "#9fb0ba", "#d5e4ec", lit=.03)])
    for i in range(n):
        R = random.Random(i * 7 + t0); a = R.uniform(0, 2 * math.pi); d = Vector((math.cos(a), math.sin(a), R.uniform(.02, .35))) if flat else Vector((R.uniform(-1, 1), R.uniform(-.6, 1), R.uniform(-.2, 1))).normalized(); t = on2(t0 + R.randrange(3) * 2); life = R.randrange(14, 28); o = solid("puff", 1, smokem[i % 2], .16, 3, .03); bpy.ops.object.shade_smooth(); show(o, t, t + life); b = big * R.uniform(.6, 1.5)
        for f in range(t, t + life + 1, 2): u = (f - t) / life; z = max(.01, b * (1.15 * (1 - math.exp(-u * 5)) - 1.1 * u ** 2.2)); key(o, "location", f, Vector(c) + d * (1 - math.exp(-u * 4)) * reach * R.uniform(.98, 1.02) + Vector((0, 0, up * u))); key(o, "scale", f, (z, z, z * .86))
        step(o)
def rocks(c, t0, n, out=1.6, up=4., size=(.04, .13), m=None):
    for i in range(n): o = solid("rock", random.uniform(*size), m or grey, .35); show(o, t0); loose(o, t0, Vector(c) + Vector((random.uniform(-.5, .5), random.uniform(-.5, .5), .12)), Vector((random.uniform(-out, out), random.uniform(-out, out), random.uniform(.35, 1) * up)), Vector((1, 2, 1)))
def scar(c, t0, r, h="hot"):   # the floor splits: a black star with a glowing heart
    R = random.Random(t0 + 5); n = 44; sh = [(R.uniform(.7, 1.6) if i % 4 == 0 else R.uniform(.16, .34)) for i in range(n)]
    for k, m, z in ((1, shine("crack", "#0b0f16", 1), .010), (.55, hue(h), .014)):
        o = obj("scar", [(0, 0, 0)] + [(math.cos(2 * math.pi * i / n) * r * k * sh[i], math.sin(2 * math.pi * i / n) * r * k * sh[i], 0) for i in range(n)], [(0, i + 1, (i + 1) % n + 1) for i in range(n)], m); o.location = (c[0], c[1], z); show(o, t0, END + 1 if k == 1 else t0 + 26)
def trail(fn, a, b, w=.3, h="mint", back=9, up=(0, 0, 1)):   # a ribbon of light through where fn was
    n = 14; o = obj("trail", [(0, 0, 0)] * (2 * n), [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n - 1)], hue(h)); show(o, on2(a), b)
    def tk(q):
        if not a <= q < b: return
        v = []
        for i in range(n): u = i / (n - 1); p = Vector(fn(max(a, q - back * u))); s = Vector(up) * w * (1 - u) ** .7 * (1 + .25 * math.sin(i * 2.1 + q)); v += [p - s, p + s]
        reshape(o, v)
    TICK.append(tk)
def flame(fn, a, b, r=1.1, tall=3.2, h="mint"):   # power standing round him: two torn tubes of light
    for k in (0, 1):
        m = energy(f"flame{k}", HUES[h][0], 1.1, (1.6, 1.6, .5), .56 + .05 * k, 1.1); n = 28; J = 12
        def fv(q, k=k): return [((r * (1 + .25 * k) * (1 - .55 * j / J) * (1 + .12 * math.sin(3 * x + j * .8 - q * .9 + k))) * math.cos(x), (r * (1 + .25 * k) * (1 - .55 * j / J) * (1 + .12 * math.sin(3 * x + j * .8 - q * .9 + k))) * math.sin(x), tall * (j / J) * (1 - .2 * k)) for j in range(J + 1) for x in (2 * math.pi * i / n for i in range(n))]
        o = smooth(obj(f"flame{k}", fv(1), [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(J) for i in range(n)], m)); o.visible_shadow = False; show(o, a, b); TICK.append(lambda q, o=o, fv=fv: a <= q < b and (reshape(o, fv(q)), setattr(o, "location", Vector(fn(q)))))
def spikes(shots, h="violet"):   # black shards: (from, to, leaves at, arrives at)
    m = cel("shard", "#0a0614", "#1d1233", "#4b3380", "#c79bff", lit=.2)
    for i, (p, q, a, b) in enumerate(shots):
        p, q = Vector(p), Vector(q); d = (q - p).normalized(); o = fixn(obj(f"shard{i}", [(0, 0, .75), (.075, 0, 0), (0, .075, 0), (-.075, 0, 0), (0, -.075, 0), (0, 0, -.35)], [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)], m)); inked(o, .012); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); show(o, a, b); key(o, "location", a, p); key(o, "location", b, q)
        for fc in o.animation_data.action.fcurves:
            for k in fc.keyframe_points: k.interpolation = "LINEAR" if fc.data_path == "location" else "CONSTANT"
def night(bolts=(), door=170, moon=160, mint=20, neon=120):   # the storm's own light, and lightning at given frames
    lamp("door", "POINT", (4.2, 7.9, 1.7), "#ffa64d", .4, [(1, door), (END, door)]); lamp("neon", "POINT", (-5.5, 5.0, 2.6), "#ff4f8b", .6, [(1, neon), (END, neon)]); lamp("moon", "POINT", (2.5, 1.0, 6), "#7fb0ff", 1.0, [(1, moon), (END, moon)]); ks = {1: .25, END: .25}
    for b in bolts: ks |= {max(1, b - 1): .25, b: 4.5, b + 2: .6, b + 4: 3, b + 6: .25}
    lamp("bolt", "SUN", (0, 0, 9), "#cfe4ff", (.9, .35, .2), sorted(ks.items()))
def play(z=None, f=None, g=None, o=None, also=None):   # whoever has no keys is not in the shot
    hide(ZPARTS, z is None); hide([x for x, _ in V], f is None)
    def act(n):
        q = n - (n - 1) % 2
        if z: zado(q, z)
        if f: foe(q, f)
        if g: giant(q, g)
        if o: orb(q, o)
        if also: also(q)
    render(act)

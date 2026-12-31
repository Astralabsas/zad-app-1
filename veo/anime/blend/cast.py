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
ZB = dict(at=(0., 5., 0.), turn=0., lean=0., spin=0., roll=0., sq=0., L=(-.88, -.4, 1.), R=(.88, -.4, 1.), big=(1., 1.), open=(0, 0), face="set", run=0., wind=0., size=.88, legs=0., aura=.6)
def zmat(q, Z):
    P, a, b, t = pose(Z, q, ZB); s, sq = P("size"), P("sq") + .012 * math.sin(q * .5); c = Matrix.Translation((0, 0, 1.02 * s)); r = math.radians
    return Matrix.Translation(P("at")) @ Matrix.Rotation(r(P("turn")), 4, "Z") @ Matrix.Rotation(r(P("lean")), 4, "X") @ c @ Matrix.Rotation(r(P("spin")), 4, "X") @ Matrix.Rotation(r(P("roll")), 4, "Y") @ c.inverted() @ Matrix.Diagonal((s * (1 + sq * .6), s * (1 + sq * .6), s * (1 - sq), 1))
def zado(q, Z):
    P, a, b, t = pose(Z, q, ZB); M = zmat(q, Z); root.matrix_basis = M; e = M.inverted() @ cam.matrix_world.translation; body.rotation_euler = (0, 0, max(-.7, min(.7, .75 * math.atan2(e.x, -e.y))) if e.y < .3 * abs(e.x) else 0); now = b if t > .5 else a; skinf.node_tree.nodes[skinf["face"]].image = FACE[now["face"]]; sq, run = P("sq"), P("run"); air = min(1, max(0, P("at")[2] / .3)) * (1 - min(1, run)); bg = P("big")
    lag = M.to_3x3().inverted() @ swing(lambda k: zmat(max(1, k), Z) @ Vector((0, 0, 2)), q, .62, .11)
    for i, s in enumerate((-1, 1)):
        n = "LR"[i]; h = own(M, a[n]).lerp(own(M, b[n]), t)
        if run: h = h + Vector((0, -.45 * math.sin(q * .8 + i * math.pi), .1)) * run
        w = Vector((s * .56, -.12, 1.0)); out = (h - w).normalized(); mid = (w + h) / 2 + Vector((s * .1, .05, -.12)) * max(0, 1.1 - (h - w).length); reshape(arm[i], sweep((w, mid, h), (.165, .14), shape=ARM)[0]); k = "open" if now["open"][i] else "fist"
        hands["open", i].hide_render = k == "fist"; hands["fist", i].hide_render = k == "open"; o = hands[k, i]; o.location = h; o.rotation_quaternion = (out.lerp(Vector((0, 0, 1)), .55).normalized() if k == "open" else out).to_track_quat("-Y", "Z"); o.scale = (bg[i],) * 3
        ph = q * .8 + i * math.pi; fx = s * (.42 + sq * .4); fy = -.06 + s * -.2 * (1 - min(1, run)) + air * (.35 if s < 0 else -.1) + run * -.62 * math.sin(ph) + P("legs") * -.7; fz = .13 - air * .12 + (.16 * air if s > 0 else 0) + run * max(0, math.cos(ph)) * .38 + P("legs") * .12; reshape(leg[i], sweep(((s * .3, 0, .52), (s * .39, fy / 2, .32), (fx, fy, fz)), (.25, .2), shape=LEG)[0]); foot[i].location = (fx * 1.03, fy - .07, fz); foot[i].rotation_euler = (air * .7 + run * .6 * math.sin(ph) - P("legs") * 1.2, 0, 0)
        reshape(leaves[i], leafverts(s, .95 + .1 * math.sin(q * .6 + i * 2) + max(-1.1, min(.7, lag.z * 1.6 + s * lag.x)), -.1 * math.sin(q * .45 + i) - P("wind") + max(-.4, min(.4, lag.x)), max(-.35, min(.35, lag.y))))
    reshape(arcs, arcverts(q, M, P("aura")))
    return M
arcm = energy("arcm", ((0, "#4dffd6"), (.5, "#e9fff9")), 1.6, (4, 4, 4)); ARCS = 9; NA = 9
def arcverts(q, M, k):   # sparks of his own power crawling over him, new ones every other drawing; k is how strong
    v = []; eye = cam.matrix_world.translation
    for i in range(ARCS):
        R = random.Random((q // 4) * 31 + i); t, z = R.uniform(0, 2 * math.pi), R.uniform(.3, 1.6); dt, dz = R.uniform(-.75, .75), R.uniform(-.45, .6); on = R.random() < k * .75; pts = []
        for j in range(NA):
            u = j / (NA - 1); a, h = t + dt * u, z + dz * u; rr = .72 * math.sqrt(max(.05, 1 - ((h - 1.0) / .86) ** 2)) + .07 + .22 * math.sin(math.pi * u) * R.uniform(.6, 1.1); pts.append(M @ Vector((math.sin(a) * rr + R.uniform(-.035, .035), -math.cos(a) * rr, h + R.uniform(-.05, .05))))
        for j, p in enumerate(pts): d = pts[min(NA - 1, j + 1)] - pts[max(0, j - 1)]; w = d.cross(p - eye).normalized() * (.016 * math.sin(math.pi * (j + .4) / NA) if on else 0); v += [p - w, p + w]
    return v
arcs = obj("arcs", [(0, 0, 0)] * (ARCS * NA * 2), [(i * NA * 2 + 2 * j, i * NA * 2 + 2 * j + 1, i * NA * 2 + 2 * j + 3, i * NA * 2 + 2 * j + 2) for i in range(ARCS) for j in range(NA - 1)], arcm); arcs.visible_shadow = False
ZPARTS = [arcs, body, stem, *arm, *leg, *foot, *leaves, *hands.values()]

# ---------- the armoured one: L and R like Zado's hands, feet (x, y, z)
FB = dict(at=(0., 7., 0.), turn=0., back=0., L=(-.75, -.35, 1.7), R=(.75, -.35, 1.7), feet=((-.35, -.1, .1), (.35, .1, .1)), nod=0., blow=0.)
def fmat(q, at, turn, back): return Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Translation((0, 0, 1.5)) @ Matrix.Rotation(math.radians(-back), 4, "X") @ Matrix.Translation((0, 0, -1.6 + .012 * math.sin(q * .3)))
def fhand(q, F, n): P, a, b, t = pose(F, q, FB); M = fmat(q, P("at"), P("turn"), P("back")); return M @ own(M, a[n]).lerp(own(M, b[n]), t)   # where his fist is in the world
def foe(q, F): P, a, b, t = pose(F, q, FB); at, tu, bk = P("at"), P("turn"), P("back"); M = fmat(q, at, tu, bk); hs = [own(M, a[n]).lerp(own(M, b[n]), t) for n in "LR"]; SWAY[:] = M.to_3x3().inverted() @ swing(lambda k: Vector(pose(F, max(1, k), FB)[0]("at")), q); pose_villain(q, at, tu, bk, M @ hs[0], tuple(hs[1]), P("feet"), P("nod"), P("blow"))

# ---------- the stone one, and what the three become (dark=True)
CELLS = []
def ringpts(rows, k=2.6, n=16):   # corner points of stacked rounded sections: centre x, y, height, half width, half depth
    pw = lambda c: math.copysign(abs(c) ** (2 / k), c); return [Vector((x + rx * pw(math.cos(a)), y + ry * pw(math.sin(a)), z)) for x, y, z, rx, ry in rows for a in (2 * math.pi * i / n + .2 for i in range(n))]
def hull(pts):
    b = bmesh.new(); [b.verts.new(p) for p in pts]; bmesh.ops.convex_hull(b, input=b.verts); [b.verts.remove(x) for x in [x for x in b.verts if not x.link_faces]]; bmesh.ops.dissolve_limit(b, angle_limit=.09, verts=b.verts, edges=b.edges); bmesh.ops.recalc_face_normals(b, faces=b.faces); return b
def stone(b, grp, tone=None, chip=.05, line=.022):
    c = sum((x.co for x in b.verts), Vector()) / len(b.verts)
    for x in b.verts: x.co = (x.co - c) * .985
    me = bpy.data.meshes.new("stone"); b.to_mesh(me); b.free(); o = bpy.data.objects.new(f"stone{len(CELLS)}", me); col.objects.link(o); me.materials.append(tone or rock3[len(CELLS) * 7 % 3]); me.materials.append(edge); q = o.modifiers.new("chip", "BEVEL"); q.width = chip; q.segments = 1; q.material = 1; q.limit_method = "ANGLE"; inked(o, line); o.rotation_mode = "QUATERNION"; CELLS.append((o, grp, c))
def mass(grp, rows, n, glow, gap=.035):   # a muscle of the titan: one form cracked into n stones round a molten core
    base = hull(ringpts(rows)); R = random.Random(n * 31 + len(CELLS)); fs = base.faces[:]; ar = [f.calc_area() for f in fs]; mid = sum((v.co for v in base.verts), Vector()) / len(base.verts); vol = base.calc_volume(); seeds, tries = [], 0
    while len(seeds) < n:
        f = R.choices(fs, ar)[0]; w = [R.random() ** 1.2 for _ in f.verts]; p = sum((v.co * k for v, k in zip(f.verts, w)), Vector()) / sum(w); p = p.lerp(mid, R.uniform(.1, .2)); tries += 1
        if all((p - s).length > (vol / n) ** (1 / 3) * 1.05 * .985 ** (tries / 20) for s in seeds): seeds.append(p)
    for s in seeds:
        b = base.copy(); big = 1 + R.uniform(-.02, .05)
        for x in b.verts: x.co = mid + (x.co - mid) * big
        for t in seeds:
            if t is s: continue
            d = (t - s).normalized(); r = bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(s + t) / 2 - d * gap, plane_no=d, clear_outer=True); e = [x for x in r["geom_cut"] if isinstance(x, bmesh.types.BMEdge)]
            if e: bmesh.ops.contextual_create(b, geom=e)
        if len(b.verts) < 4: b.free(); continue
        bmesh.ops.dissolve_limit(b, angle_limit=.09, verts=b.verts, edges=b.edges); bmesh.ops.recalc_face_normals(b, faces=b.faces); stone(b, grp)
    for x in base.verts: x.co = mid + (x.co - mid) * .92
    me = bpy.data.meshes.new("molten"); base.to_mesh(me); base.free(); me.materials.append(glow); o = bpy.data.objects.new("molten", me); col.objects.link(o); GROUP.append((o, grp, Vector()))
def slab(grp, pts, tone=None, chip=.035): stone(hull([Vector(p) for p in pts]), grp, tone, chip, .02)
def spike(grp, p, tip, r, tone=None): p, tip = Vector(p), Vector(tip); d = (tip - p).normalized(); u = d.orthogonal().normalized(); w = d.cross(u); slab(grp, [p + (u * math.cos(a) + w * math.sin(a)) * r * (1 + .25 * (i % 2)) for i, a in enumerate(2 * math.pi * k / 6 for k in range(6))] + [p.lerp(tip, .55) + (u * math.cos(a) + w * math.sin(a)) * r * .55 for a in (2 * math.pi * k / 5 for k in range(5))] + [tip], tone)
GROUP = []
HORN = [((.42, -.72, 4.98), .2), ((.72, -.66, 5.12), .17), ((.98, -.7, 5.38), .125), ((1.08, -.86, 5.7), .075), ((1.02, -1.08, 5.95), .012)]   # bull horns, out and then forward
TORSO = [(0, 0, 1.95, .62, .46), (0, -.04, 2.45, .82, .6), (0, -.1, 2.85, 1.05, .74), (0, -.15, 3.3, 1.45, .92), (0, -.12, 3.9, 1.62, 1.0), (0, .05, 4.35, 1.3, .85), (0, .1, 4.62, .75, .55)]
def build_giant(dark=False):
    global rock3, edge
    tones = (("#17141c", "#36323f", "#565163"), ("#131118", "#2f2b38", "#4b4657"), ("#1b1721", "#3d3847", "#605a6e")) if dark else (("#2e1016", "#7e2c1e", "#c2552f"), ("#260e14", "#6a2419", "#a94828"), ("#35131a", "#8f3522", "#d3663a")); rock3 = [cel(f"stone{i}", *c, "#8d7bb0" if dark else "#ff9a52", hi=.6, lo=.1, vary=.55, lit=.38, grain=.45, streak=(1, 1, 1), gloss=.1, rough=.45) for i, c in enumerate(tones)]; edge = cel("edge", "#2a2533", "#6b6480", "#a196b8", "#d9c8ff", vary=.2) if dark else cel("edge", "#5a2118", "#b5553a", "#dc8052", "#ffb07a", vary=.2)
    fissure, N, L, S = mat("fissure"); tc = N("TexCoord"); vo = N("TexVoronoi", feature="DISTANCE_TO_EDGE", Scale=1.7); L(tc.outputs["Object"], vo.inputs["Vector"]); cr = N("ValToRGB"); cr.color_ramp.interpolation = "CONSTANT"; e = cr.color_ramp.elements; [e.new(.5) for _ in range(3)]
    for k, p, h in zip(e, (0, .018, .045, .075, .11), ("#fff0ff", "#d58bff", "#9a3dff", "#4d1a96", "#1d0d3a") if dark else ("#fff0b0", "#ffc043", "#ff7a1a", "#a5300f", "#4a1710")): k.position = p; k.color = lin(h)
    L(vo.outputs[0], cr.inputs[0]); em = N("Emission", Strength=1.3); L(cr.outputs[0], em.inputs[0]); L(em.outputs[0], S); black, glow = shine("black", "#1a0b08", 1), shine("eyeglow", "#ff5a3c" if dark else "#ffb02e", 1.9)
    mass("body", [(0, 0, 1.45, .5, .4), (0, 0, 1.75, .8, .55), (0, 0, 2.1, .7, .5)], 7, fissure); mass("body", TORSO[:3], 9, fissure); mass("body", TORSO[2:], 24, fissure)
    furnace, N, L, S = mat("furnace"); tc = N("TexCoord"); nz = N("TexNoise", Scale=5.0, Detail=3.0, Distortion=1.5); L(tc.outputs["Object"], nz.inputs["Vector"]); cr = N("ValToRGB"); cr.color_ramp.interpolation = "CONSTANT"; e = cr.color_ramp.elements; [e.new(.5) for _ in range(3)]
    for k, p, h in zip(e, (0, .4, .47, .53, .6), ("#14061f", "#5a1aa8", "#a040ff", "#e0a0ff", "#ffffff") if dark else ("#3a0f0c", "#c2370f", "#ff7a1a", "#ffc043", "#fff6c8")): k.position = p; k.color = lin(h)
    L(nz.outputs[0], cr.inputs[0]); em = N("Emission", Strength=1.5); L(cr.outputs[0], em.inputs[0]); L(em.outputs[0], S); TICK.append(lambda q: setattr(nz.inputs["Distortion"], "default_value", 1.5 + .5 * math.sin(q * .15)))   # the core churns
    heart = chunk("heart", [(0, -1.3, 3.5), (0, -1.16, 4.02), (.27, -1.14, 3.72), (-.27, -1.14, 3.72), (.24, -1.12, 3.25), (-.24, -1.12, 3.25), (0, -1.1, 2.95), (0, -.7, 3.5)], furnace, "-", .02, .02); GROUP.append((heart, "body", Vector()))
    for s in (-1, 1):   # chest plates like a split breastplate, the furnace shows between them
        slab("body", [(s * x, y, z) for x, y, z in ((.24, -1.2, 3.05), (.3, -1.36, 3.55), (.16, -1.25, 4.1), (1.0, -1.22, 4.2), (1.35, -1.0, 3.85), (1.2, -1.1, 3.3), (.7, -1.08, 2.95), (.3, -.8, 3.1), (1.2, -.7, 3.4), (1.2, -.7, 4.0), (.2, -.8, 4.1))]); [slab("body", [(s * x, y, z + .0) for x, y, z in ((.05, -.72 - .1 * k, 2.2 + .32 * k), (.08, -.74 - .1 * k, 2.44 + .32 * k), (.5 + .1 * k, -.62 - .1 * k, 2.3 + .32 * k), (.48 + .1 * k, -.66 - .1 * k, 2.5 + .32 * k), (.05, -.45, 2.2 + .32 * k), (.5, -.4, 2.5 + .32 * k))]) for k in range(2)]
        # head: brow, cheek and jaw round a slit of fire
        slab("body", [(s * x, y, z) for x, y, z in ((0, -1.5, 4.78), (.0, -1.38, 5.02), (.5, -1.16, 5.16), (.62, -.95, 4.98), (.5, -1.2, 4.93), (0, -.9, 5.1), (.5, -.75, 5.2))]); slab("body", [(s * x, y, z) for x, y, z in ((.14, -1.36, 4.5), (.2, -1.38, 4.66), (.52, -1.12, 4.78), (.58, -.9, 4.6), (.42, -1.12, 4.32), (.2, -.9, 4.4), (.5, -.7, 4.5))])
        eye = fixn(obj("slit", [(s * x, y, z) for x, y, z in ((.1, -1.36, 4.68), (.5, -1.1, 4.92), (.52, -1.08, 4.78), (.22, -1.33, 4.64), (.1, -1.1, 4.68), (.5, -.95, 4.92), (.52, -.95, 4.78), (.22, -1.1, 4.64))], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], glow)); GROUP.append((eye, "body", Vector()))
        [slab("body", [(s * x + math.cos(t) * r * .8, y + math.sin(t) * r, z + math.cos(t) * r * -s * .5) for (x, y, z), r in (h0, h1) for t in (2 * math.pi * u / 6 for u in range(6))], None, .02) for h0, h1 in zip(HORN, HORN[1:])]; spike("body", (s * .75, .55, 4.35), (s * .95, 1.25, 5.25), .26); spike("body", (s * .5, .8, 3.7), (s * .6, 1.6, 4.3), .24)
        g = f"leg{s}"; mass(g, [(s * .85, 0, .85, .38, .38), (s * .82, 0, 1.3, .52, .5), (s * .74, 0, 1.75, .45, .42)], 5, fissure, .03); mass(g, [(s * 1.0, -.03, .12, .52, .5), (s * .98, 0, .45, .5, .46), (s * .9, 0, .95, .36, .36)], 5, fissure, .03); slab(g, [(s * .88 + x, y, z) for x, y, z in ((-.24, -.4, .95), (.24, -.4, .95), (0, -.62, 1.05), (-.18, -.42, 1.3), (.18, -.42, 1.3), (0, -.45, .78), (0, -.2, 1.0))]); [slab(g, [(s * 1.0 + k * .32 + x, y, z) for x in (-.15, .15) for y, z in ((-.3, 0), (-.3, .34), (-.72, .2), (-.78, 0))]) for k in (-1, 0, 1)]
        g = f"arm{s}"; mass(g, [(s * 2.0, 0, 3.3, .45, .45), (s * 2.08, 0, 3.8, .74, .72), (s * 2.0, 0, 4.3, .62, .6), (s * 1.9, 0, 4.58, .3, .3)], 8, fissure); mass(g, [(s * 2.28, -.02, 2.7, .3, .3), (s * 2.2, 0, 3.05, .4, .38), (s * 2.12, 0, 3.5, .36, .36)], 4, fissure, .03); mass(g, [(s * 2.28, -.12, 1.62, .42, .42), (s * 2.34, -.1, 2.05, .62, .6), (s * 2.32, -.04, 2.55, .52, .5), (s * 2.28, 0, 2.8, .3, .3)], 9, fissure)
        spike(g, (s * 2.35, .05, 4.2), (s * 2.85, .1, 5.1), .28); spike(g, (s * 2.0, .3, 4.4), (s * 2.2, .7, 5.15), .2); spike(g, (s * 2.35, .4, 2.6), (s * 2.6, 1.0, 3.15), .2); slab(g, [(s * 2.27 + x, y, z) for x in (-.46, .46) for y, z in ((-.5, 1.7), (.32, 1.7), (-.55, 1.35), (.3, 1.3))]); [slab(g, [(s * 2.27 + (k - 1.5) * .25 + x, y, z) for x in (-.115, .115) for y, z in ((-.62, 1.5), (-.66, 1.22), (-.45, .98), (.1, .98), (.16, 1.3))]) for k in range(4)]; slab(g, [(s * 1.78 + x * s, y, z) for x, y, z in ((0, -.5, 1.62), (-.14, -.55, 1.3), (.1, -.72, 1.2), (.25, -.72, 1.42), (.1, -.2, 1.6), (0, -.2, 1.3))])
    slab("body", [(x, y, z) for x in (-1, 1) for x, y, z in ((x * .36, -1.16, 4.3), (x * .3, -1.32, 4.12), (x * .16, -1.4, 4.42), (x * .44, -.8, 4.35), (x * .3, -.8, 4.0))]); slab("body", [(-.42, -1.05, 5.1), (.42, -1.05, 5.1), (0, -1.2, 5.05), (.45, -.45, 5.15), (-.45, -.45, 5.15), (.25, -.6, 5.42), (-.25, -.6, 5.42), (.4, -.5, 4.5), (-.4, -.5, 4.5)]); GROUP.append((smooth(egg("mask", (0, -.85, 4.7), (.46, .42, .4), black, line=0)), "body", Vector()))
    if dark:   # the silver knot crowns it, chains bind it
        for i in range(5): o = blade(f"crown{i}", 1.05, 2 * math.pi * i / 5, silver); GROUP.append((o, "crown", Vector()))
        for n, (z, tl) in enumerate(((2.35, .3), (2.75, -.35), (3.1, .15))):
            ln = link(f"wrap{n}", .15, .115, .042); per = 52
            for k in range(per):
                a = 2 * math.pi * k / per; pt = lambda a: (lambda h, w: Vector((w[0] + (w[3] + .09) * math.cos(a), w[1] + (w[4] + .3) * math.sin(a), h)))(z + tl * math.cos(a), section(TORSO, z + tl * math.cos(a))); o = ln if k == 0 else ln.copy()
                if k: col.objects.link(o)
                GROUP.append((o, "body", (Matrix.Translation(pt(a)) @ ((pt(a + .05) - pt(a - .05)).to_track_quat("Z", "Y") @ Quaternion((0, 0, 1), math.pi / 2 * (k % 2) + .4)).to_matrix().to_4x4())))
    GROUP[:] = GROUP + [(o, g, c) for o, g, c in CELLS]
CB = dict(at=(0., 9., 0.), turn=0., tip=0., lift=0., roll=0., L=(0., 0.), R=(0., 0.), reach=(1., 1.), step=(0., 0.), size=1.)   # L, R: how far each arm is raised to the front, and out to the side, in degrees
def cmat(q, K):
    P, a, b, t = pose(K, q, CB); r = math.radians; T = Matrix.Translation(P("at")) @ Matrix.Rotation(r(P("turn")), 4, "Z") @ Matrix.Scale(P("size"), 4); hip = Matrix.Translation((0, 0, 1.5)); g = {"body": T @ hip @ Matrix.Rotation(r(P("tip")), 4, "X") @ Matrix.Rotation(r(P("roll")), 4, "Y") @ hip.inverted() @ Matrix.Translation((0, 0, .03 * math.sin(q * .2) + P("lift")))}
    for i, s in enumerate((-1, 1)):
        up, side = P("LR"[i]); p = Matrix.Translation((s * 2.2, 0, 3.8)); g[f"arm{s}"] = g["body"] @ p @ Matrix.Rotation(r(-s * side), 4, "Y") @ Matrix.Rotation(r(-up), 4, "X") @ Matrix.Diagonal((1, 1, P("reach")[i], 1)) @ p.inverted(); p = Matrix.Translation((s * .95, 0, 1.6)); g[f"leg{s}"] = T @ p @ Matrix.Rotation(r(-P("step")[i]), 4, "X") @ p.inverted()
    g["crown"] = g["body"] @ Matrix.Translation((0, -.3, 5.25)) @ Matrix.Rotation(q * .03, 4, "Y"); return g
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
        t = t0 + int(d.length * delay) // 2 * 2; M = cmat(t, K)[grp] @ Matrix.Translation(c); o.rotation_quaternion = M.to_quaternion(); FREED[o.name] = t
        for f in range(1, t, 2): W0 = cmat(f, K)[grp] @ Matrix.Translation(c); key(o, "location", f, W0.translation); key(o, "rotation_quaternion", f, W0.to_quaternion())   # Bullet reads the keys, so until it breaks off the stone rides on the body
        o.rotation_quaternion = M.to_quaternion(); loose(o, t, M.translation.copy(), d.normalized() * random.uniform(2, 5) + Vector(push) * random.uniform(.4, 1.2) + Vector((random.uniform(-1.5, 1.5), random.uniform(-1.5, 1.5), random.uniform(1, 4))), Vector(random.uniform(-6, 6) for _ in range(3)))

# ---------- the pale one in its black glass ball
ORB = []
def build_orb():
    fur = cel("fur", "#a08c9c", "#e6d5bd", "#fff3dc", "#ffffff", hi=.35, lo=-.15, lit=.2, grain=.25, streak=(3, 3, .8)); peach = cel("peach", "#d99a8a", "#ffd3b8", "#ffe6d2", "#ffffff", hi=.7, lo=-.5, lit=.05); ink_ = shine("eyes", "#140c14", 1); rose = shine("rose", "#ff8f8f", 1); moon = shine("moonmark", "#8a8fb8", 1); cord = cel("cord", "#3d1a3d", "#7a3a72", "#b06aa6", "#e0a8dc", lit=.1)
    a = lambda *x, **k: ORB.append((egg(*x, **k), "in")); R = random.Random(4); eyeglow = shine("eyeviolet", "#c04dff", 1.6)
    form = [(0, .0, -.62, .2, .17), (0, 0, -.5, .33, .27), (0, 0, -.28, .36, .29), (0, 0, -.05, .29, .24), (0, 0, .1, .235, .2), (0, -.02, .24, .28, .25), (0, -.02, .4, .27, .25), (0, .0, .5, .215, .21), (0, .01, .57, .13, .13), (0, .01, .6, .04, .04)]; ORB.append((loft("robe", form, fur, 28, .011), "in")); under = cel("furshade", "#8d7fb8", "#cdbfe0", "#efe2ee", "#ffffff", hi=.35, lo=-.15, lit=.2)   # violet light from below
    def tufts(name, rows, count, l, keep=lambda p, d: True):   # locks of fur lying down the form; they break its outline like brush strokes
        v, f = [], []
        while len(f) < count * 3:
            z = R.uniform(rows[0][2], rows[-1][2]); x, y, _, rx, ry = section(rows, z); t = R.uniform(0, 2 * math.pi); d = Vector((math.cos(t), math.sin(t), 0)); p = Vector((x + d.x * rx, y + d.y * ry, z))
            if not keep(p, d): continue
            w = Vector((-d.y, d.x, 0)); k = R.uniform(.7, 1.3) * l; n = len(v); v += [p - w * k * .3 - d * .01, p + w * k * .3 - d * .01, p + d * k * .16 - Vector((0, 0, k * .35)), p + d * k * .24 - Vector((0, 0, k)) + w * R.uniform(-.25, .25) * k]; f += [(n, n + 2, n + 3), (n + 2, n + 1, n + 3), (n, n + 1, n + 2)]
        o = fixn(smooth(obj(name, v, f, fur))); o.rotation_mode = "QUATERNION"; ORB.append((o, "in"))
    face = lambda p, d: not (d.y < -.35 and .08 < p.z < .47 and abs(p.x) < .23); tufts("locks", form[:8], 520, .085, face); [a(f"ear{s}", (s * .2, .03, .53), (.085, .06, .1), fur, (0, s * .5, 0), line=.009) for s in (-1, 1)]
    for s in (-1, 1):
        rows = [(s * .47, -.12, -.3, .05, .05), (s * .46, -.11, -.2, .1, .1), (s * .38, -.06, -.04, .1, .1), (s * .25, -.02, .1, .07, .07)]; ORB.append((loft(f"sleeve{s}", rows, fur, 18, .009), "in")); tufts(f"slocks{s}", rows, 70, .065); a(f"ofoot{s}", (s * .15, -.12, -.62), (.12, .16, .075), under, line=.009)
    a("hollow", (0, -.135, .275), (.225, .16, .2), shine("hoodshade", "#5b3a63", 1), line=.008); a("oface", (0, -.165, .265), (.19, .155, .165), peach, line=.005)
    def flat(name, pts, m, y): o = obj(name, [(x, y + .55 * x * x * 2.2, z) for x, z in pts], [tuple(range(len(pts)))], m); o.rotation_mode = "QUATERNION"; ORB.append((o, "in"))
    for s in (-1, 1):
        E = lambda pts, k=1: [(s * (.082 + x * k), .272 + z * k) for x, z in pts]; flat(f"lid{s}", E([(-.052, -.012), (-.03, .004), (.02, .034), (.062, .05), (.05, .018), (.052, -.004), (.02, -.034), (-.02, -.036)]), ink_, -.328); flat(f"iris{s}", E([(-.026, -.01), (.0, .004), (.034, .018), (.038, -.004), (.018, -.026), (-.012, -.027)]), eyeglow, -.334); flat(f"glint{s}", E([(.0, -.002), (.014, .006), (.016, -.008), (.002, -.012)]), core, -.339); flat(f"obrow{s}", E([(-.05, .035), (.03, .078), (.066, .084), (.03, .066)]), ink_, -.325); a(f"ochk{s}", (s * .125, -.275, .2), (.03, .012, .012), rose, line=0)
    flat("mooncut", [(.034 * math.cos(t), .388 + .034 * math.sin(t)) for t in (math.pi * (1.0 + k / 10) for k in range(11))] + [(.03 * math.cos(t), .396 + .024 * math.sin(t)) for t in (math.pi * (2 - k / 10) for k in range(11))], eyeglow, -.31); flat("smirk", [(-.034, .176), (.0, .168), (.045, .19), (.0, .176)], ink_, -.326)
    obsid = cel("obsid", "#0c0818", "#2a1c4a", "#5c3f96", "#d9b3ff", hi=.4, lo=0, lit=.2)
    for k in range(9): t = 2 * math.pi * k / 9 + .3; r_ = 1.08 + .1 * (k % 3); c = Vector((math.cos(t) * r_, .25 * math.sin(3 * t), math.sin(t) * r_)); d = Vector((-math.sin(t), .2, math.cos(t))); u = c.normalized(); l = .13 + .05 * (k % 2); ORB.append((chunk(f"shard{k}", [c + d * l * 1.4, c - d * l, c + u * l * .4, c - u * l * .35, c + Vector((0, l * .25, 0)), c - Vector((0, l * .25, 0))], obsid, "-", .008, .006), "shards"))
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
    P, a, b, t = pose(K, q, OB); r = math.radians; p = Vector(P("at")) + Vector((0, 0, .07 * math.sin(q * .13))); tl = swing(lambda k: Vector(pose(K, max(1, k), OB)[0]("at")), q); T = Matrix.Translation(p) @ Matrix.Rotation(r(P("turn")), 4, "Z") @ Matrix.Rotation(r(P("tilt")), 4, "X") @ Matrix.Scale(P("size"), 4); d = (cam.matrix_world.translation - p).normalized()
    for o, k in ORB: o.matrix_basis = {"in": T @ Matrix.Rotation(.12 * math.sin(q * .16), 4, "Y"), "ball": T @ Matrix.Rotation(q * .015, 4, "Z"), "shards": T @ Matrix.Rotation(q * .02, 4, "Y"), "tail": T @ Matrix.Rotation(.15 * math.sin(q * .13 - 1) - max(-.8, min(.8, tl.x)), 4, "Y") @ Matrix.Rotation(max(-.8, min(.8, tl.y)), 4, "X"), "back": Matrix.Translation(p - d * .4 * P("size")) @ d.to_track_quat("-Y", "Z").to_matrix().to_4x4() @ Matrix.Scale(P("size"), 4)}[k]

# ---------- effects. HUES: needles, ring, light, puffs
HUES = {"hot": (((0, "#ffb03a"), (.45, "#ffe9a8"), (.6, "#fffdf0")), "#ffb055"), "mint": (((0, "#35d9b8"), (.45, "#a6ffe9"), (.6, "#f4fffb")), "#4dffd0"), "violet": (((0, "#8a35ff"), (.45, "#cf9bff"), (.6, "#fbf2ff")), "#a050ff")}; EM = {}
def hue(h): EM[h] = EM.get(h) or energy(h, HUES[h][0], 1.5, (3, 3, 3)); return EM[h]
on2 = lambda t: t + (t + 1) % 2   # drawings change on odd frames
def blast(K, t0, size=1., h="hot", axis=(.9, -.35, .15), n=90, lampk=700, smoke=4, life=14):   # one blow: star, needles, shock ring, lumps of smoke, a flash of light
    t0 = on2(t0); K = Vector(K); o = obj("bang", star(1, 1, 0), [(0, i + 1, (i + 1) % 36 + 1) for i in range(36)], starm); o.location = K; c = o.constraints.new("TRACK_TO"); c.target = cam; c.track_axis, c.up_axis = "TRACK_NEGATIVE_Y", "UP_Z"; show(o, t0, t0 + life); sd = t0; TICK.append(lambda q: t0 <= q < t0 + life and reshape(o, star(q, size * 1.2 * max(0, 1 - (q - t0) / life) ** 2.2, sd)))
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
        for i in range(n): u = i / (n - 1); p = Vector(fn(max(a, q - back * u))); s = Vector(up) * w * (1 - u) ** .7 * min(1, u * 4 + .05) * (1 + .25 * math.sin(i * 2.1 + q)); v += [p - s, p + s]
        reshape(o, v)
    TICK.append(tk)
def keylight(ks):   # [(from frame, direction)]: in the cuts that look the other way the drawn light moves with the lens
    def tk(q): v = Vector([d for f, d in ks if f <= q][-1]).normalized(); [setattr(n.inputs[1], "default_value", v) for n in KEYDOT]
    TICK.append(tk)
FRONT, BEHIND = (-.5, -.62, .6), (.5, .62, .6)
def flame(fn, a, b, r=1.1, tall=3.2, h="mint"):   # power standing round him: two torn tubes of light
    for k in (0, 1):
        m = energy(f"flame{k}", HUES[h][0], 1.1, (1.6, 1.6, .5), .56 + .05 * k, 1.1); t = m.node_tree; ou = next(x for x in t.nodes if x.type == "OUTPUT_MATERIAL"); was = ou.inputs[0].links[0].from_socket; ge = t.nodes.new("ShaderNodeNewGeometry"); mx = t.nodes.new("ShaderNodeMixShader"); t.links.new(ge.outputs["Backfacing"], mx.inputs[0]); t.links.new(t.nodes.new("ShaderNodeBsdfTransparent").outputs[0], mx.inputs[1]); t.links.new(was, mx.inputs[2]); t.links.new(mx.outputs[0], ou.inputs[0]); n = 28   # only the far half burns, so it stands behind him and never over his face; J = 12
        def fv(q, k=k): return [((r * (1 + .25 * k) * (1 - .55 * j / J) * (1 + .12 * math.sin(3 * x + j * .8 - q * .9 + k))) * math.cos(x), (r * (1 + .25 * k) * (1 - .55 * j / J) * (1 + .12 * math.sin(3 * x + j * .8 - q * .9 + k))) * math.sin(x), tall * (j / J) * (1 - .2 * k)) for j in range(J + 1) for x in (2 * math.pi * i / n for i in range(n))]
        o = fixn(smooth(obj(f"flame{k}", fv(1), [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(J) for i in range(n)], m))); o.visible_shadow = False; show(o, a, b); TICK.append(lambda q, o=o, fv=fv: a <= q < b and (reshape(o, fv(q)), setattr(o, "location", Vector(fn(q)))))
def spikes(shots, h="violet"):   # black shards: (from, to, leaves at, arrives at)
    m = cel("shard", "#0a0614", "#1d1233", "#4b3380", "#c79bff", lit=.2)
    for i, (p, q, a, b) in enumerate(shots):
        p, q = Vector(p), Vector(q); d = (q - p).normalized(); o = fixn(obj(f"shard{i}", [(0, 0, .75), (.075, 0, 0), (0, .075, 0), (-.075, 0, 0), (0, -.075, 0), (0, 0, -.35)], [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)], m)); inked(o, .012); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); show(o, a, b); key(o, "location", a, p); key(o, "location", b, q)
        for fc in o.animation_data.action.fcurves:
            for k in fc.keyframe_points: k.interpolation = "LINEAR" if fc.data_path == "location" else "CONSTANT"
def beam(A, tip, fire, hit, stop, k=1.):   # the great blast from A to tip: white heart, mint skin, dark rim, a halo and three ribbons, its outline boiling on twos
    A, tip = Vector(A), Vector(tip); LEN = (tip - A).length; rot = (tip - A).to_track_quat("Z", "Y"); n, J = 40, 60; m, N, L, S = mat("beam"); fz = N("LayerWeight", Blend=.5); cr = N("ValToRGB"); cr.color_ramp.interpolation = "CONSTANT"; e = cr.color_ramp.elements; [e.new(.5) for _ in range(2)]
    for x, p, h in zip(e, (0, .3, .52, .78), ("#ffffff", "#c4fff0", "#52ecca", "#18a590")): x.position = p; x.color = lin(h)
    L(fz.outputs["Facing"], cr.inputs[0]); em = N("Emission"); L(cr.outputs[0], em.inputs[0]); L(em.outputs[0], S)
    hm, N, L, S = mat("halo"); fz = N("LayerWeight", Blend=.5); g = N("MapRange"); [g.inputs[a].__setattr__("default_value", v) for a, v in ((1, .1), (2, .95), (3, .34), (4, 0))]; L(fz.outputs["Facing"], g.inputs[0]); x = N("MixShader"); L(g.outputs[0], x.inputs[0]); L(N("BsdfTransparent").outputs[0], x.inputs[1]); L(N("Emission", Color=lin("#4df0cf"), Strength=.8).outputs[0], x.inputs[2]); L(x.outputs[0], S)
    fade = lambda q: 1 if q < stop - 12 else max(.04, (stop - q) / 12)
    def bv(q):
        grow = max(.05, min(1, (q - fire + 1) / (hit - fire))); v = []
        for j in range(J + 1):
            t = j / J; r = k * (.15 + .3 * t ** .6) * fade(q) * (1.3 if hit <= q < hit + 6 else 1) * (1 + .06 * math.sin(t * 13 - q * 1.7) + .05 * math.sin(t * 41 - q * 2.9)) * min(1, .25 + t * 14) * (min(1, ((1 - t) * 9) ** .5 + .02) if grow < 1 else 1)
            v += [(math.cos(x) * r * (1 + .1 * math.sin(3 * x + t * 14 - q)), math.sin(x) * r * (1 + .1 * math.sin(3 * x + t * 14 - q)), LEN * grow * t) for x in (2 * math.pi * i / n for i in range(n))]
        return v
    def rv(i, q):
        v = []; g = min(1, (q - fire + 1) / (hit - fire))
        for j in range(61): t = j / 60; an = i * 2.094 + t * 9 - q * .55; r = k * (.3 + .42 * t ** .6) * fade(q); w = .05 * k * math.sin(math.pi * min(1, t * 1.02)) + .001; v += [(math.cos(an) * r, math.sin(an) * r, LEN * g * t - w), (math.cos(an) * (r + .02), math.sin(an) * (r + .02), LEN * g * t + w)]
        return v
    bf = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(J) for i in range(n)]; all_ = [(smooth(obj("beam", bv(hit), bf, m)), bv, 1), (smooth(obj("halo", bv(hit), bf, hm)), bv, 2.4)] + [(obj(f"rib{i}", rv(i, hit), [(2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2) for j in range(60)], hue("mint")), lambda q, i=i: rv(i, q), 1) for i in range(3)]
    for o, fn, w in all_: o.location = A; o.rotation_mode = "QUATERNION"; o.rotation_quaternion = rot; o.scale = (w, w, 1); o.visible_shadow = False; show(o, on2(fire), stop); TICK.append(lambda q, o=o, fn=fn: fire <= q < stop and reshape(o, fn(q)))
    lamp("beamlight", "POINT", A.lerp(tip, .45) + Vector((0, -.6, .8)), "#4dffd0", .8, [(1, 0), (fire - 1, 0), (fire, 500 * k), (stop - 10, 420 * k), (stop, 0), (max(END, stop + 1), 0)]); lamp("muzzle", "POINT", A + Vector((0, -.5, .5)), "#aaffe8", .3, [(1, 0), (fire - 1, 0), (fire, 90 * k), (stop, 0), (max(END, stop + 1), 0)])
SUNAT = Vector((-10, 56, 13))
def sunrise(a, b):   # between frames a and b the storm opens into morning (a = b = 1: it already has)
    m = bpy.data.objects["sky"].data.materials[0]; t = m.node_tree; em = next(n for n in t.nodes if n.type == "EMISSION"); im = next(n for n in t.nodes if n.type == "TEX_IMAGE"); src = em.inputs[0].links[0].from_socket; N = lambda k, **w: t.nodes.new("ShaderNode" + k); L = t.links.new
    g = N("NewGeometry"); vd = N("VectorMath"); vd.operation = "NORMALIZE"; L(g.outputs["Position"], vd.inputs[0]); sx = N("SeparateXYZ"); L(vd.outputs[0], sx.inputs[0]); cr = N("ValToRGB"); e = cr.color_ramp.elements; [e.new(.5) for _ in range(3)]
    for k, p, h in zip(e, (0, .14, .3, .52, .9), ("#ffb469", "#ffcf8f", "#ffb7a0", "#a9b6e0", "#5b8fd0")): k.position = p; k.color = lin(h)
    L(sx.outputs[2], cr.inputs[0]); bw = N("RGBToBW"); L(im.outputs[0], bw.inputs[0]); mr = N("MapRange"); [mr.inputs[k].__setattr__("default_value", v) for k, v in ((1, .0), (2, .22), (3, .8), (4, 1.12))]; L(bw.outputs[0], mr.inputs[0]); mu = N("VectorMath"); mu.operation = "SCALE"; L(cr.outputs[0], mu.inputs[0]); L(mr.outputs[0], mu.inputs["Scale"]); mx = N("Mix"); mx.data_type = "RGBA"; L(src, mx.inputs[6]); L(mu.outputs[0], mx.inputs[7]); L(mx.outputs[2], em.inputs[0])
    ks = [(1, 1.), (max(2, END), 1.)] if a >= b else [(1, 0.), (a, 0.), (b, 1.), (max(END, b + 1), 1.)]
    for f, v in ks: mx.inputs[0].default_value = v; mx.inputs[0].keyframe_insert("default_value", frame=f)
    for i, (h, w) in enumerate((("#8a5f78", .5), ("#c98a90", .66), ("#f0b4a0", .8))):   # morning haze takes the towers, the far ones most
        T = bpy.data.materials[f"t{i}"].node_tree; e2 = next(n for n in T.nodes if n.type == "EMISSION"); m2 = T.nodes.new("ShaderNodeMix"); m2.data_type = "RGBA"; T.links.new(e2.inputs[0].links[0].from_socket, m2.inputs[6]); m2.inputs[7].default_value = lin(h); T.links.new(m2.outputs[2], e2.inputs[0])
        for f, v in ks: m2.inputs[0].default_value = v * w; m2.inputs[0].keyframe_insert("default_value", frame=f)
    wd.node_tree.nodes["Background"].inputs[0].default_value = lin("#5a4a58" if a >= b else "#33343f"); s = lamp("sun", "SUN", (0, 0, 20), "#ffc07a", (-1.25, 0, .2), [(1, 0)]); s.data.animation_data_clear()
    for f, v in ks: s.data.energy = 4.2 * v; s.data.keyframe_insert("energy", frame=f)
    disc = egg("sundisc", tuple(SUNAT), (4.6, .4, 4.6), shine("sunm", "#ffe08a", 1.7), line=0); disc.visible_shadow = False; hm, HN, HL, HS = mat("sunhalo"); tc = HN("TexCoord"); ln = HN("VectorMath", operation="LENGTH"); HL(tc.outputs["Object"], ln.inputs[0]); fr = HN("MapRange"); [fr.inputs[k].__setattr__("default_value", v) for k, v in ((1, .26), (2, 1), (3, .75), (4, 0))]; HL(ln.outputs["Value"], fr.inputs[0]); hx = HN("MixShader"); HL(fr.outputs[0], hx.inputs[0]); HL(HN("BsdfTransparent").outputs[0], hx.inputs[1]); HL(HN("Emission", Color=lin("#ffb060"), Strength=1.1).outputs[0], hx.inputs[2]); HL(hx.outputs[0], HS); halo_ = obj("sunhalo", [(0, 0, 0)] + [(math.cos(a), 0, math.sin(a)) for a in (2 * math.pi * i / 48 for i in range(48))], [(0, i + 1, (i + 1) % 48 + 1) for i in range(48)], hm); halo_.location = SUNAT - Vector((0, 1, 0)); halo_.scale = (17,) * 3; halo_.visible_shadow = False
    [o.animation_data_clear() or setattr(o, "hide_render", True) for o in bpy.data.objects if o.name.startswith("bill") and a >= b]; wet = [rain, rings0]
    if a >= b: hide(wet, True); [o.animation_data_clear() for o in wet]; hide(wet, True)
    else:
        for f, v in ks: key(disc, "location", f, (0, 0, -16 * (1 - v))); key(halo_, "location", f, SUNAT + Vector((0, -1, -16 * (1 - v))))
        [show(o, 1, (a + b) // 2 | 1) for o in wet]
def person(x, y, h, m, kind="man", z=0., arm=0.):   # a member of the family, only ever an outline against the light
    tube = lambda rows: smooth(obj("pb", [(X + a * math.cos(t), Y + b * math.sin(t), Z) for X, Y, Z, a, b in rows for t in (math.pi * i / 8 for i in range(16))], [(j * 16 + i, j * 16 + (i + 1) % 16, (j + 1) * 16 + (i + 1) % 16, (j + 1) * 16 + i) for j in range(len(rows) - 1) for i in range(16)], m))
    P = lambda *r: [(x + dx * h, y, z + hz * h, w * h, w * h * .6) for hz, w, dx in r]; out = [egg("ph", (x, y, z + .915 * h), (.062 * h, .062 * h, .08 * h), m, line=0)]
    if kind == "man": out.append(tube(P((.45, .085, 0), (.6, .09, 0), (.78, .125, 0), (.82, .09, 0), (.86, .035, 0)))); out += [pipe_((( x + s * .05 * h, y, z + .5 * h), (x + s * .055 * h, y, z + .25 * h), (x + s * .06 * h, y, z)), .048 * h, m) for s in (-1, 1)]
    else: out.append(tube(P((.02, .15, 0), (.3, .13, 0), (.58, .075, 0), (.78, .1, 0), (.83, .05, 0), (.86, .03, 0)))); out.append(egg("hair", (x, y + .01, z + (.9 if kind == "woman" else .92) * h), (.085 * h, .07 * h, .12 * h if kind == "woman" else .09 * h), m, line=0))
    if kind == "girl": out += [egg("tail", (x + s * .13 * h, y, z + .87 * h), (.04 * h, .04 * h, .1 * h), m, (0, s * -.5, 0), line=0) for s in (-1, 1)]
    out += [pipe_(((x + s * .11 * h, y, z + .78 * h), (x + s * (.17 + .03 * arm) * h, y, z + (.64 + .1 * arm) * h), (x + s * (.14 + .1 * arm) * h, y - .05 * h, z + (.48 + .32 * arm) * h)), .03 * h, m) for s in (-1, 1)]; return out
def pipe_(p, r, m): v, f = sweep(p, (r, r), 10, 8); return smooth(obj("gp", v, f, m))
def night(bolts=(), door=170, moon=160, mint=20, neon=120, rimk=420):   # the storm's own light, and lightning at given frames
    lamp("door", "POINT", (4.2, 7.9, 1.7), "#ffa64d", .4, [(1, door), (END, door)]); lamp("neon", "POINT", (-5.5, 5.0, 2.6), "#ff4f8b", .6, [(1, neon), (END, neon)]); lamp("moon", "POINT", (2.5, 1.0, 6), "#7fb0ff", 1.0, [(1, moon), (END, moon)]); lamp("backc", "POINT", (-4.5, 12.0, 4.6), "#46d9ff", .5, [(1, rimk), (END, rimk)]); lamp("backw", "POINT", (5.5, 11.5, 4.2), "#ff8a4d", .5, [(1, rimk * .8), (END, rimk * .8)]); lamp("front", "AREA", (-3.4, .6, 4.6), "#bfe0ff", 2.5, [(1, 16), (END, 16)]).rotation_euler = (.75, 0, -.55)   # two coloured lights from behind cut everybody out of the night, a soft one keeps the faces readable
    ks = {1: .25, END: .25}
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

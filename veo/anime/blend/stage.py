# The arena: a home's rooftop at night in a storm, real geometry on every side so the camera may go anywhere. Runs inside world.py (exec), after its helpers and drawn-light materials.
TICK = []   # functions of the drawing number q, called before every render
def block(name, lo, hi, m, line=.018, chip=.02):
    x, y, z = zip(lo, hi); o = fixn(obj(name, [(a, b, c) for a in x for b in y for c in z], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], m))
    if chip: q = o.modifiers.new("chip", "BEVEL"); q.width = chip; q.segments = 1
    return inked(o, line) if line else o
def pipe(name, pts, r, m, line=.012):
    out = []
    for i, (a, b) in enumerate(zip(pts, pts[1:])): a, b = Vector(a), Vector(b); v, f = sweep((a, (a + b) / 2, b), (r, r), 12, 8); out.append(inked(smooth(obj(f"{name}{i}", v, f, m)), line))
    return out
def drum(name, c, r, h, m, line=.018, n=28):
    v = [(c[0] + r * k * math.cos(a), c[1] + r * k * math.sin(a), c[2] + z) for k, z in ((.02, 0), (1, 0), (1, h), (.96, h + .05), (.3, h + .2 * r + .05), (.02, h + .22 * r + .05)) for a in (2 * math.pi * i / n for i in range(n))]; return inked(fixn(obj(name, v, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(5) for i in range(n)], m)), line)
def shine(name, h, e): m, N, L, S = mat(name); L(N("Emission", Color=lin(h), Strength=e).outputs[0], S); return m
wallm = cel("wallm", "#1a2740", "#2c4260", "#456487", "#86b4dc", vary=.22, lit=.55); capm = cel("capm", "#25364f", "#3f5a7a", "#6488ab", "#a9d2f0", lit=.5); metal = cel("metal", "#22303f", "#4a6072", "#86a0b0", "#d6ecf5", hi=.45, lit=.5); rust = cel("rust", "#5a2618", "#b4532c", "#e58a4a", "#ffc58a", vary=.2, lit=.4); tankm = cel("tankm", "#254a5c", "#3f7f8f", "#79b9bd", "#c6f0ea", lit=.45); hutm = cel("hutm", "#3a2f45", "#6b5262", "#a07a76", "#e8b796", vary=.2, lit=.7)
warm, bulbm, pink, cyan = shine("warm", "#ffc566", 1.35), shine("bulb", "#ffe2a0", 3.2), shine("pink", "#ff4f8b", 1.7), shine("cyan", "#4fe6ff", 1.5)

# floor: square slabs in three flat tones, dark where things touch it, mirror puddles between
m, N, L, S = mat("roof"); tc = N("TexCoord"); br = N("TexBrick", Scale=1.0); br.offset = 0; br.inputs["Color1"].default_value = lin("#33485f"); br.inputs["Color2"].default_value = lin("#40586f"); br.inputs["Mortar"].default_value = lin("#131d2b"); br.inputs["Mortar Size"].default_value = .022; br.inputs["Brick Width"].default_value = 1.5; br.inputs["Row Height"].default_value = 1.5; L(tc.outputs["Object"], br.inputs["Vector"])
def cut3(src, stops):
    r = N("ValToRGB"); r.color_ramp.interpolation = "CONSTANT"; e = r.color_ramp.elements
    while len(e) < len(stops): e.new(.5)
    for k, (p, v) in zip(e, stops): k.position = p; k.color = (v, v, v, 1)
    L(src, r.inputs[0]); return r.outputs[0]
def times(a, b): x = N("Mix", data_type="RGBA", blend_type="MULTIPLY"); x.inputs[0].default_value = 1; L(a, x.inputs[6]); L(b, x.inputs[7]); return x.outputs[2]
nz = N("TexNoise", Scale=1.1, Detail=5.0, Distortion=.6); L(tc.outputs["Object"], nz.inputs["Vector"]); c = times(br.outputs["Color"], cut3(nz.outputs[0], ((0, .68), (.46, .9), (.57, 1.15)))); ao = N("AmbientOcclusion", Distance=.55); ao.samples = 6; c = times(c, cut3(ao.outputs["AO"], ((0, .28), (.5, .62), (.78, 1))))
em = N("Emission", Strength=.62); L(c, em.inputs[0]); d = N("BsdfDiffuse"); L(c, d.inputs[0]); a = N("AddShader"); L(em.outputs[0], a.inputs[0]); L(d.outputs[0], a.inputs[1])
pn = N("TexNoise", Scale=.42, Detail=2.5, Distortion=.4); L(tc.outputs["Object"], pn.inputs["Vector"]); pool = cut3(pn.outputs[0], ((0, .22), (.47, .8))); wv = N("TexNoise", Scale=9.0, Detail=2.0); L(tc.outputs["Object"], wv.inputs["Vector"]); bp = N("Bump", Strength=.05, Distance=.04); L(wv.outputs[0], bp.inputs["Height"])
g = N("BsdfAnisotropic", Color=(.8, .9, 1, 1)) if hasattr(bpy.types, "ShaderNodeBsdfAnisotropic") else N("BsdfGlossy", Color=(.8, .9, 1, 1)); rr = N("MapRange"); [rr.inputs[k].__setattr__("default_value", v) for k, v in ((1, .22), (2, .8), (3, .3), (4, .035))]; L(pool, rr.inputs[0]); L(rr.outputs[0], g.inputs["Roughness"]); L(bp.outputs[0], g.inputs["Normal"])
fz = N("LayerWeight", Blend=.42); k = N("Math", operation="MULTIPLY"); L(fz.outputs["Fresnel"], k.inputs[0]); L(pool, k.inputs[1]); k2 = N("Math", operation="ADD"); L(k.outputs[0], k2.inputs[0]); k2.inputs[1].default_value = .1; x = N("MixShader"); L(k2.outputs[0], x.inputs[0]); L(a.outputs[0], x.inputs[1]); L(g.outputs[0], x.inputs[2]); L(x.outputs[0], S)
X0, X1, Y0, Y1 = -7.5, 7.5, -4.5, 13; obj("roof", [(X0, Y0, 0), (X1, Y0, 0), (X1, Y1, 0), (X0, Y1, 0)], [(0, 1, 2, 3)], m)
for i, (lo, hi) in enumerate((((X0, Y1, 0), (X1, Y1 + .3, .85)), ((X0 - .3, Y0, 0), (X0, Y1 + .3, .85)), ((X1, Y0, 0), (X1 + .3, Y1 + .3, .85)), ((X0, Y0 - .3, 0), (X1, Y0, .85)))): block(f"parapet{i}", lo, hi, wallm); block(f"cap{i}", (lo[0] - .07, lo[1] - .07, .85), (hi[0] + .07, hi[1] + .07, .98), capm)
# the stair house: the one warm place up here
block("hut", (3.3, 8.8, 0), (7.2, 12.6, 3.0), hutm); block("hutcap", (3.1, 8.6, 3.0), (7.4, 12.8, 3.2), capm); block("door", (3.9, 8.74, 0), (4.95, 8.82, 2.15), warm, .02, 0); block("lintel", (3.75, 8.5, 2.2), (5.1, 8.9, 2.32), rust); block("jamb", (4.4, 8.7, 0), (4.45, 8.76, 2.15), rust, .008, 0)
block("win", (5.65, 8.74, 1.1), (6.75, 8.82, 2.2), warm, .025, 0); [block(f"bar{i}", (5.65 + .36 * i, 8.7, 1.1), (5.69 + .36 * i, 8.76, 2.2), rust, .006, 0) for i in range(1, 3)]; block("sill", (5.55, 8.6, 1.0), (6.85, 8.85, 1.1), capm)
drum("tank0", (5.9, 10.9, 3.75), .95, 1.35, tankm); [pipe(f"tl{i}", ((5.9 + dx, 10.9 + dy, 3.15), (5.9 + dx, 10.9 + dy, 3.8)), .05, metal) for i, (dx, dy) in enumerate(((-.6, -.6), (.6, -.6), (-.6, .6), (.6, .6)))]
drum("tank1", (-5.6, 10.9, .75), .85, 1.5, tankm); [pipe(f"tk{i}", ((-5.6 + dx, 10.9 + dy, 0), (-5.6 + dx, 10.9 + dy, .8)), .05, metal) for i, (dx, dy) in enumerate(((-.55, -.55), (.55, -.55), (-.55, .55), (.55, .55)))]
def unit(i, x, y, turn=0):   # air conditioner with its fan
    block(f"ac{i}", (x - .6, y - .38, .14), (x + .6, y + .38, 1.05), metal); o = torus(f"fan{i}", .3, .035, capm); o.location = (x - .18, y - .4, .6); o.rotation_quaternion = Vector((0, 1, 0)).to_track_quat("Z", "Y"); b = obj(f"fanb{i}", [(0, 0, 0)] + [(math.cos(t) * .27, 0, math.sin(t) * .27) for t in (j * math.pi / 6 for j in range(12))], [(0, 2 * j + 1, 2 * j + 2) for j in range(6)], capm); b.location = (x - .18, y - .41, .6); b.rotation_mode = "XYZ"; TICK.append(lambda q: setattr(b, "rotation_euler", (0, q * .6 + i, 0)))
unit(0, -3.4, 12.2); unit(1, -1.7, 12.3); unit(2, 6.6, 5.6); unit(3, 1.6, 12.3)
pipe("run", ((-7.2, 12.75, .45), (3.2, 12.75, .45)), .07, rust); pipe("riser", ((-.4, 12.7, .45), (-.4, 12.7, 1.9), (.4, 12.7, 1.9)), .09, metal); pipe("run2", ((7.3, -4, .4), (7.3, 8.5, .4)), .07, rust)
for i, (x, y, r, a) in enumerate(((-6.6, 7.6, .62, -.7), (2.5, 12.7, .5, .3), (6.7, 2.4, .55, 2.2))):   # dishes on short masts
    pipe(f"mast{i}", ((x, y, 0), (x, y, 1.25)), .035, metal); n = 24; R3 = Matrix.Translation((x, y, 1.4)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(-.5, 4, "X"); v = [R3 @ Vector((r * k * math.cos(t), .28 * r * k * k - .16, r * k * math.sin(t))) for k in (.02, .4, .75, 1) for t in (2 * math.pi * j / n for j in range(n))]; o = smooth(obj(f"dish{i}", v, [(j * n + u, j * n + (u + 1) % n, (j + 1) * n + (u + 1) % n, (j + 1) * n + u) for j in range(3) for u in range(n)], capm)); q = o.modifiers.new("thick", "SOLIDIFY"); q.thickness = .02; inked(o, .014)
# washing left out in the storm, and a string of bulbs: somebody lives here
line0, line1 = Vector((-7.2, 6.4, 2.5)), Vector((-3.2, 12.6, 2.6)); pipe("post0", ((-7.2, 6.4, 0), (-7.2, 6.4, 2.6)), .045, metal); pipe("post1", ((-3.2, 12.6, 0), (-3.2, 12.6, 2.7)), .045, metal); pipe("rope", (line0, line1), .009, metal, 0)
ld = (line1 - line0).normalized(); cloths = []
for i, (t, w, h, cc) in enumerate(((.12, .8, 1.0, ("#8a3b4c", "#d9647a", "#ff9aa6")), (.32, .55, .8, ("#8a93a8", "#d5dcea", "#ffffff")), (.5, .9, 1.15, ("#8c6a2a", "#e0ab45", "#ffdc82")), (.74, .6, .75, ("#2a6a78", "#4fb3bd", "#9ceae4")))):
    p = line0.lerp(line1, t); mt = cel(f"wash{i}", cc[0], cc[1], cc[2], None, lit=.35)
    def cv(q, p=p, w=w, h=h, i=i): return [p + ld * (u / 6 - .5) * w + Vector((0, 0, -h * v / 7)) + Vector((ld.y, -ld.x, 0)) * (v / 7) * (.42 + .24 * math.sin(q * .5 - v * .8 + u * .5 + i * 2)) + Vector((0, 0, .22 * h * (v / 7) ** 2)) for v in range(8) for u in range(7)]
    o = smooth(obj(f"cloth{i}", cv(1), [(v * 7 + u, v * 7 + u + 1, v * 7 + u + 8, v * 7 + u + 7) for v in range(7) for u in range(6)], mt)); k = o.modifiers.new("thick", "SOLIDIFY"); k.thickness = .012; inked(o, .012); TICK.append(lambda q, o=o, cv=cv: reshape(o, cv(q)))
def bulbs(name, a, b, n, sag):
    a, b = Vector(a), Vector(b); pt = lambda t: a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t))); [pipe(f"{name}w{i}", (pt(i / 10), pt((i + 1) / 10)), .008, metal, 0) for i in range(10)]
    for i in range(n): bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=.055, location=pt((i + .5) / n) - Vector((0, 0, .07))); bpy.context.object.data.materials.append(bulbm)
bulbs("s0", (3.3, 8.7, 3.1), (-7.2, 6.4, 2.75), 15, .5); bulbs("s1", (3.3, 8.7, 3.1), (-3.2, 12.6, 2.75), 9, .35); bulbs("s2", (7.3, 8.6, 3.1), (7.4, -4, 2.9), 12, .4)

# the city: three rings of towers, lit windows, paler with distance
def towers(name, base, side, glow, share):
    m, N, L, S = mat(name); tc = N("TexCoord"); ge = N("NewGeometry"); p = N("SeparateXYZ"); L(tc.outputs["Object"], p.inputs[0]); n = N("SeparateXYZ"); L(ge.outputs["Normal"], n.inputs[0]); M = lambda op, a, b=None: (lambda x: ([L(v, x.inputs[i]) if hasattr(v, "links") else x.inputs[i].__setattr__("default_value", v) for i, v in enumerate((a, b)) if v is not None], x.outputs[0])[1])(N("Math", operation=op))
    fx = M("GREATER_THAN", M("ABSOLUTE", n.outputs[0]), .5); u = M("ADD", M("MULTIPLY", p.outputs[1], fx), M("MULTIPLY", p.outputs[0], M("SUBTRACT", 1.0, fx))); cu, cz = M("DIVIDE", u, 1.15), M("DIVIDE", p.outputs[2], 1.5); fu, fz = M("FRACT", cu), M("FRACT", cz)
    def inside(v, a, b): return M("MULTIPLY", M("GREATER_THAN", v, a), M("LESS_THAN", v, b))
    co = N("CombineXYZ"); L(M("FLOOR", cu), co.inputs[0]); L(M("FLOOR", cz), co.inputs[1]); L(fx, co.inputs[2]); wn = N("TexWhiteNoise"); L(co.outputs[0], wn.inputs["Vector"]); top = M("LESS_THAN", M("ABSOLUTE", n.outputs[2]), .5); lit = M("MULTIPLY", M("MULTIPLY", M("MULTIPLY", inside(fu, .22, .78), inside(fz, .25, .8)), M("GREATER_THAN", wn.outputs["Value"], 1 - share)), top)
    a = N("Mix", data_type="RGBA"); L(fx, a.inputs[0]); a.inputs[6].default_value = lin(base); a.inputs[7].default_value = lin(side); w = N("ValToRGB"); w.color_ramp.interpolation = "CONSTANT"; e = w.color_ramp.elements; e.new(.5)
    for k, q, h in zip(e, (0, .55, .86), ("#ffbe5c", "#ffe3a8", "#69dcff")): k.position = q; k.color = lin(h)
    sc3 = N("SeparateColor"); L(wn.outputs["Color"], sc3.inputs[0]); L(sc3.outputs[0], w.inputs[0]); c = N("Mix", data_type="RGBA"); L(lit, c.inputs[0]); L(a.outputs[2], c.inputs[6]); L(w.outputs[0], c.inputs[7]); st = N("MapRange"); st.inputs[3].default_value = 1; st.inputs[4].default_value = glow; L(lit, st.inputs[0]); em = N("Emission"); L(c.outputs[2], em.inputs[0]); L(st.outputs[0], em.inputs[1]); L(em.outputs[0], S); return m
RC = random.Random(21)
for ring, (r0, r1, n, hs, mt) in enumerate(((19, 27, 22, (-3, 8), towers("t0", "#13233a", "#0d1829", 1.5, .34)), (34, 46, 34, (3, 18), towers("t1", "#20395a", "#182c49", 1.15, .3)), (58, 74, 44, (8, 30), towers("t2", "#31557c", "#28476b", .95, .22)))):
    for i in range(n):
        a = 2 * math.pi * (i + RC.uniform(-.25, .25)) / n; r = RC.uniform(r0, r1); x, y = r * math.cos(a), 4 + r * math.sin(a); w, d = RC.uniform(3, 6) * (1 + ring * .35), RC.uniform(3, 6) * (1 + ring * .35); h = RC.uniform(*hs); block(f"b{ring}_{i}", (x - w / 2, y - d / 2, -40), (x + w / 2, y + d / 2, h), mt, .05 if ring == 0 else 0, 0)
        if ring < 2 and i % 3 == 0: block(f"bt{ring}_{i}", (x - w / 5, y - d / 5, h), (x + w / 6, y + d / 6, h + RC.uniform(.8, 2.4)), mt, .05 if ring == 0 else 0, 0)
        if ring < 2 and i % 4 == 1: s = 1 if y > 4 else -1; block(f"neon{ring}_{i}", (x - w * .36, y - s * (d / 2 + .25), h - 5.5), (x - w * .36 + .55 + ring * .5, y - s * (d / 2 + .1), h - .8), (pink, cyan, warm)[(i // 4) % 3], 0, 0)
# storm: his painted sky wrapped all the way round
m, N, L, S = mat("sky"); t = N("TexImage", image=img("city")[0], extension="MIRROR"); hs = N("HueSaturation"); hs.inputs["Saturation"].default_value = 1.35; hs.inputs["Value"].default_value = 1.0; L(t.outputs[0], hs.inputs["Color"]); em = N("Emission", Strength=1.0); L(hs.outputs[0], em.inputs[0]); L(em.outputs[0], S); na, nz_, R9 = 64, 14, 100
rows = 44; el = lambda j: math.radians(-6 + 95.5 * j / rows); up_ = lambda e: math.tan(e) if e < .7 else math.tan(.7) + (e - .7) * 1.4   # past the painting's top edge the clouds fold back on themselves, never as far as the painted city
def fold(v): return v if v < 1 else 1 - (lambda k: k if k < .42 else .84 - k)((v - 1) % .84)
v = [(R9 * 1.3 * math.cos(el(j)) * math.sin(2 * math.pi * i / na), 4 + R9 * 1.3 * math.cos(el(j)) * math.cos(2 * math.pi * i / na), R9 * 1.3 * math.sin(el(j))) for j in range(rows + 1) for i in range(na + 1)]; uv = [(.5 + 2 * math.pi * i / na / (2 * math.pi / 3), fold(1 - (420 - up_(el(j)) * 700) / 660)) for j in range(rows + 1) for i in range(na + 1)]
o = obj("sky", v, [(j * (na + 1) + i, j * (na + 1) + i + 1, (j + 1) * (na + 1) + i + 1, (j + 1) * (na + 1) + i) for j in range(rows) for i in range(na)], m, uv); o.visible_shadow = False
# rain rings on the floor
rg = shine("rings", "#a8d4ea", .75); RP = random.Random(4); drops = [(RP.uniform(-5, 5), RP.uniform(1, 11), RP.randrange(9)) for _ in range(260)]
def ringverts(q):
    v = []
    for i, (x, y, p) in enumerate(drops):
        k = (q // 2 + p) % 9; R = random.Random(i * 97 + (q // 2 + p) // 9); x, y = x + R.uniform(-.6, .6), y + R.uniform(-.6, .6); r = (.03 + .045 * k) if k < 4 else 0; w = .012 * (1 - k / 5) if k < 4 else 0
        for b in range(12): c, s = math.cos(b * math.pi / 6), math.sin(b * math.pi / 6); v += [(x + c * r, y + s * r, .006), (x + c * (r + w), y + s * (r + w), .006)]
    return v
rings0 = obj("rainrings", ringverts(1), [(24 * i + 2 * b, 24 * i + 2 * b + 1, 24 * i + (2 * b + 3) % 24, 24 * i + (2 * b + 2) % 24) for i in range(len(drops)) for b in range(12)], rg); rings0.visible_shadow = False; TICK.append(lambda q: reshape(rings0, ringverts(q)))

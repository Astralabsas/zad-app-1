"""The hit, in one camera move: blender -b -P scene.py -- OUT_DIR SCALE% SAMPLES FRAMES(1,20,60 or 1-120/STEP+OFFSET)
The owner's roof painting is projected on real geometry; his characters stand in it as cards on twos; beam, rocks, paper, rain and light are 3D."""
import bpy, os, sys, math, random
from mathutils import Vector, noise
out, pct, spp, fr = sys.argv[sys.argv.index("--") + 1:]; pct, spp = int(pct), int(spp)
if "-" in fr: rng, st = fr.split("/"); a, b = map(int, rng.split("-")); st, off = map(int, st.split("+")); FR = list(range(a + off, b + 1, st))
else: FR = [int(x) for x in fr.split(",")]
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art"); random.seed(7)
END, FIRE, HIT = 120, 62, 72
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.frame_start, sc.frame_end = 1, END; sc.render.fps = 24
col = sc.collection
lin = lambda h: tuple((c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))) + (1,)

# ---------- helpers
def img(n, ext="EXTEND"):
    i = bpy.data.images.load(f"{ART}/{n}.png", check_existing=True); return i, ext
def mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; m.node_tree.nodes.clear(); t = m.node_tree
    def N(kind, **kw):
        n = t.nodes.new("ShaderNode" + kind)
        for k, v in kw.items():
            if k in n.inputs: n.inputs[k].default_value = v
            else: setattr(n, k, v)
        return n
    def L(a, b): t.links.new(a, b)
    o = N("OutputMaterial"); return m, N, L, o.inputs["Surface"]
def obj(name, verts, faces, m, uv=None):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.materials.append(m)
    if uv:
        l = me.uv_layers.new()
        for p in me.polygons:
            for li in p.loop_indices: l.data[li].uv = uv[me.loops[li].vertex_index]
    o = bpy.data.objects.new(name, me); col.objects.link(o); return o
def key(o, path, f, v, i=-1):
    if i >= 0: getattr(o, path)[i] = v
    else: setattr(o, path, v)
    o.keyframe_insert(path, index=i, frame=f)
def step(o):
    d = o.animation_data
    if d and d.action:
        for c in d.action.fcurves:
            for k in c.keyframe_points: k.interpolation = "CONSTANT"
def show(o, a, b=END + 1):
    for f, h in ((0, True), (a, False), (b, True)): o.hide_render = h; o.keyframe_insert("hide_render", frame=f)
    if a <= 1: o.hide_render = False; o.keyframe_insert("hide_render", frame=0)

# ---------- the painter's camera: horizon at 480 px, eye 1.7 m over the roof, looking along +Y
W, H, YH, F, EYE = 1885, 1002, 480, 1346, 1.7
ray = lambda px, py: Vector(((px - W / 2) / F, 1, (YH - py) / F))
floor = lambda px, py: Vector((0, 0, EYE)) + ray(px, py) * (EYE * F / (py - YH))
def uvp(p): return (.5 + p.x / p.y * F / W, 1 - (YH - (p.z - EYE) / p.y * F) / H)
def grid(name, m, P, nu, nv, uv):
    v = [P(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]; f = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
    return obj(name, v, f, m, [uv(q) for q in v])
def painted(n, glow, lit, alpha=True, ext="EXTEND", blur=False):
    """paint keeps its own light (glow) and also answers the light in the scene (lit)"""
    m, N, L, S = mat(n); i, e = img(n, ext); t = N("TexImage", image=i, extension=e); em = N("Emission", Strength=glow); L(t.outputs[0], em.inputs[0])
    d = N("BsdfDiffuse"); mul = N("Mix", data_type="RGBA", blend_type="MULTIPLY"); mul.inputs[0].default_value = 1; L(t.outputs[0], mul.inputs[6]); mul.inputs[7].default_value = (lit, lit, lit, 1); L(mul.outputs[2], d.inputs[0])
    a = N("AddShader"); L(em.outputs[0], a.inputs[0]); L(d.outputs[0], a.inputs[1]); last = a
    if alpha:
        x = N("MixShader"); L(t.outputs[1], x.inputs[0]); L(N("BsdfTransparent").outputs[0], x.inputs[1]); L(a.outputs[0], x.inputs[2]); last = x
    L(last.outputs[0], S); return m, N, L, S, t, last, em

# floor: paint, plus a wet layer whose shine follows the painted puddles
m, N, L, S, t, last, _ = painted("floor", .8, .9, alpha=False, ext="MIRROR")
bw = N("RGBToBW"); L(t.outputs[0], bw.inputs[0]); r = N("MapRange"); [r.inputs[k].__setattr__("default_value", v) for k, v in ((1, .02), (2, .22), (3, .32), (4, .1))]; L(bw.outputs[0], r.inputs[0])
g = N("BsdfAnisotropic") if hasattr(bpy.types, "ShaderNodeBsdfAnisotropic") else N("BsdfGlossy"); L(r.outputs[0], g.inputs["Roughness"])
nz = N("TexNoise", Scale=5.0, Detail=3.0); tc = N("TexCoord"); L(tc.outputs["Object"], nz.inputs["Vector"]); bp = N("Bump", Strength=.12, Distance=.05); L(nz.outputs[0], bp.inputs["Height"]); L(bp.outputs[0], g.inputs["Normal"])
fz = N("LayerWeight", Blend=.32); mx = N("MixShader"); L(fz.outputs["Fresnel"], mx.inputs[0]); L(last.outputs[0], mx.inputs[1]); L(g.outputs[0], mx.inputs[2]); L(mx.outputs[0], S)
FY = EYE * F / (655 - YH)
ground = grid("floor", m, lambda u, v: Vector((-9 + 20 * u, 1.2 + (FY - 1.2) * v, 0)), 100, 120, uvp)
# walls of the set, each on the line where the painting puts its foot
def wall(n, a, b, glow=.95, h=9):
    A, B = floor(*a), floor(*b); m = painted(n, glow, .5)[0]; A.z = B.z = 0
    return grid(n, m, lambda u, v: A.lerp(B, u) + Vector((0, 0, -.02 + h * v)), 60, 30, uvp)
wall("rail", (380, 655), (1010, 655)); wall("hut", (900, 692), (1760, 692)); wall("fence", (-60, 885), (436, 668)); wall("front", (1484, 792), (1930, 940))
# city and storm far behind, painted larger so the sky fills a tall frame; mirrored above its edge
m = painted("city", 1.0, 0, alpha=False, ext="MIRROR")[0]; Fc, D = 860, 60
grid("city", m, lambda u, v: Vector((-90 + 180 * u, D, -16 + 90 * v)), 2, 2, lambda p: (.5 + p.x / D * Fc / W, 1 - (YH - (p.z - EYE) / D * Fc) / 660))

# ---------- camera
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); aim = bpy.data.objects.new("aim", None); col.objects.link(cam); col.objects.link(aim); sc.camera = cam
c = cam.constraints.new("TRACK_TO"); c.target = aim; c.track_axis, c.up_axis = "TRACK_NEGATIVE_Z", "UP_Y"; cam.data.sensor_fit = "VERTICAL"; cam.data.sensor_height = 24
for f, p, q, fov in ((1, (-1.95, 3.35, .42), (-.95, 6.2, 1.0), 46), (50, (-1.3, 3.6, .5), (-.88, 6.2, 1.05), 43), (58, (-1.25, 3.7, .5), (-.86, 6.2, 1.0), 42), (65, (-2.3, 1.5, .7), (.4, 8, 1.85), 58), (72, (-2.25, 1.55, .7), (.42, 8, 1.95), 57), (END, (-1.55, 1.35, .95), (.42, 8, 2.05), 55)):
    key(cam, "location", f, p); key(aim, "location", f, q); cam.data.lens = 12 / math.tan(math.radians(fov / 2)); cam.data.keyframe_insert("lens", frame=f)
for o in (cam, aim, cam.data):
    for fc in o.animation_data.action.fcurves:
        for k in fc.keyframe_points: k.interpolation = "BEZIER"; k.handle_left_type = k.handle_right_type = "AUTO_CLAMPED"
for f in range(HIT, HIT + 18):   # shake dies out
    k = .1 * (1 - (f - HIT) / 18) ** 2; cam.delta_location = (0, 0, 0) if f == HIT + 17 else (random.uniform(-k, k), random.uniform(-k, k) * .5, random.uniform(-k, k)); cam.keyframe_insert("delta_location", frame=f)

# ---------- characters: cards that face the lens, posed on twos
def card(n, x, y, h, foot, glow=.86, lit=.4):
    m, N, L, S, t, last, em = painted(n, glow, lit); i = bpy.data.images[n + ".png"]; w = h * i.size[0] / i.size[1]
    o = obj(n, [(-w / 2, 0, -foot * h), (w / 2, 0, -foot * h), (w / 2, 0, (1 - foot) * h), (-w / 2, 0, (1 - foot) * h)], [(0, 1, 2, 3)], m, [(0, 0), (1, 0), (1, 1), (0, 1)])
    o.location = (x, y, 0); c = o.constraints.new("LOCKED_TRACK"); c.target = cam; c.track_axis, c.lock_axis = "TRACK_NEGATIVE_Y", "LOCK_Z"; return o
Z = (-.9, 6.2); C = (2.05, 9.6)
z1, z2, c1, c2 = card("zado", *Z, 2.15, .08, .97, .05), card("zado_blast", *Z, 2.25, .15, .97, .05), card("col", *C, 4.9, .035, .85, .16), card("col_hit", *C, 5.3, .095, .85, .16)
show(z1, 1, FIRE); show(z2, FIRE); show(c1, 1, HIT); show(c2, HIT)
for f in range(1, FIRE, 2):   # charging: breath gets faster, then a held squash before the shot
    p = f / FIRE; s = .025 * math.sin(f * (.35 + p)) * (1 + p); sq = .13 if f >= 54 else 0
    key(z1, "scale", f, (1 - s + sq, 1, 1 + s - sq)); key(z1, "location", f, (Z[0] + random.uniform(-.018, .018) * p * 2, Z[1], 0))
for f in range(FIRE, END + 1, 2):
    k = math.exp(-(f - FIRE) / 7); j = .012 * math.sin(f * 2.1)
    key(z2, "scale", f, (1 + .22 * k + j, 1, 1 - .16 * k - j)); key(z2, "location", f, (Z[0] - .28 * (1 - k), Z[1] - .1 * (1 - k), 0))
for f in range(1, HIT, 2): key(c1, "scale", f, (1, 1, 1 + .012 * math.sin(f * .22))); key(c1, "location", f, (*C, 0))
for f in range(HIT, END + 1, 2):
    q = 1 - math.exp(-(f - HIT) / 14); key(c2, "location", f, (C[0] + .7 * q + random.uniform(-.05, .05) * (1 - q), C[1] + 1.0 * q, 0)); c2.rotation_mode = "XYZ"; key(c2, "scale", f, (1 + .1 * math.exp(-(f - HIT) / 4), 1, 1 - .05 * q))
for o in (z1, z2, c1, c2): step(o)

# ---------- energy
A, B = Vector((-.42, 5.85, .93)), Vector((2.0, 9.3, 2.35)); AX = (B - A).normalized(); LEN = (B - A).length; ROT = AX.to_track_quat("Z", "Y")
def energy(name, stops, strength, scale, cut=None, flow=.5):
    m, N, L, S = mat(name); tc = N("TexCoord"); mp = N("Mapping"); mp.inputs["Scale"].default_value = scale; L(tc.outputs["Object"], mp.inputs["Vector"]); nz = N("TexNoise", Detail=2.0, Scale=1.0); L(mp.outputs[0], nz.inputs["Vector"])
    cr = N("ValToRGB"); cr.color_ramp.interpolation = "CONSTANT"; e = cr.color_ramp.elements
    while len(e) < len(stops): e.new(.5)
    for k, (p, h) in zip(e, stops): k.position = p; k.color = lin(h)
    L(nz.outputs[0], cr.inputs[0]); em = N("Emission", Strength=strength); L(cr.outputs[0], em.inputs[0]); last = em
    if cut:
        g = N("Math", operation="GREATER_THAN"); g.inputs[1].default_value = cut; L(nz.outputs[0], g.inputs[0]); x = N("MixShader"); L(g.outputs[0], x.inputs[0]); L(N("BsdfTransparent").outputs[0], x.inputs[1]); L(em.outputs[0], x.inputs[2]); last = x
    L(last.outputs[0], S)
    for f in range(1, END + 1, 2): mp.inputs["Location"].default_value = (random.random() * .4, 0, -f * flow); mp.inputs["Location"].keyframe_insert("default_value", frame=f)
    step(m.node_tree); return m
def tube(name, r0, r1, m, wob=0):
    n, k = 28, 40; v = [(math.cos(a) * r, math.sin(a) * r, LEN * j / k) for j in range(k + 1) for r in [r0 + (r1 - r0) * (j / k) ** .7 + wob * math.sin(j * 1.3)] for a in [2 * math.pi * i / n for i in range(n)]]
    f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k) for i in range(n)]
    o = obj(name, v, f, m); o.location = A; o.rotation_mode = "QUATERNION"; o.rotation_quaternion = ROT; show(o, FIRE + 1)
    for f, s in ((FIRE + 1, .3), (FIRE + 3, .62), (HIT - 2, 1)): key(o, "scale", f, s, 2)
    for f in range(FIRE + 1, END + 1, 2):
        w = random.uniform(.88, 1.14) * (1.35 if HIT <= f < HIT + 6 else 1) * (1 if f < 108 else max(.05, (END - f) / 12)); key(o, "scale", f, w, 0); key(o, "scale", f, w, 1)
    step(o); return o
tube("core", .17, .3, energy("core", ((0, "#d9fff4"), (.5, "#ffffff")), 1.0, (5, 5, .18)))
tube("mid", .27, .46, energy("mid", ((0, "#35d9b8"), (.47, "#86f5da"), (.6, "#dcfff5")), .95, (6, 6, .16), .4, .25))
tube("skin", .36, .66, energy("skin", ((0, "#17a893"), (.6, "#48e0c2"), (.68, "#a8ffe9")), .9, (6.5, 6.5, .2), .53, .3), .02)
ringm = energy("ringm", ((0, "#4fe3c6"), (.55, "#c8fff0")), .95, (1.5, 1.5, 1.5), .36)
def torus(name, r, t, m):
    n, k = 64, 6; v = [((r + t * math.cos(b)) * math.cos(a), (r + t * math.cos(b)) * math.sin(a), t * .5 * math.sin(b)) for a in [2 * math.pi * i / n for i in range(n)] for b in [2 * math.pi * j / k for j in range(k)]]
    f = [(i * k + j, ((i + 1) % n) * k + j, ((i + 1) % n) * k + (j + 1) % k, i * k + (j + 1) % k) for i in range(n) for j in range(k)]; o = obj(name, v, f, m); o.rotation_mode = "QUATERNION"; return o
for i in range(3):   # rings run down the beam
    o = torus(f"ring{i}", 1, .045, ringm); o.rotation_quaternion = ROT; show(o, FIRE + 2)
    for f in range(FIRE + 1, END + 1, 2):
        p = ((f - FIRE) * .035 + i / 3) % 1; s = (.35 + .75 * p) * (1 if f < 106 else max(.01, (END - f) / 14)); key(o, "location", f, A + AX * LEN * p); key(o, "scale", f, (s, s, s))
    step(o)
for i in range(3):   # charge: rings close in on Zado along the floor
    o = torus(f"charge{i}", 1, .012, ringm); show(o, 1, FIRE)
    for f in range(1, FIRE, 2): p = (f / 22 + i / 3) % 1; s = 2.3 - 1.35 * p; key(o, "location", f, (Z[0], Z[1], .04 + .12 * p * p)); key(o, "scale", f, (s, s, s * .8))
    step(o)
fire = energy("fire", ((0, "#ff7a1c"), (.5, "#ffc65a"), (.58, "#fff3c4")), 1.5, (2, 2, 2), .36)
o = torus("wave", 1, .035, fire); o.rotation_quaternion = ROT; show(o, HIT, HIT + 14)
for f in range(HIT, HIT + 15, 2): s = .4 + 4.2 * (1 - math.exp(-(f - HIT) / 5)); key(o, "location", f, B - AX * .2); key(o, "scale", f, (s, s, s * .4))
step(o)

# ---------- toon solids with an ink line
def ink():
    m, N, L, S = mat("ink"); ge = N("NewGeometry"); lp = N("LightPath"); a = N("Math", operation="SUBTRACT"); a.use_clamp = True; L(lp.outputs["Is Camera Ray"], a.inputs[0]); L(ge.outputs["Backfacing"], a.inputs[1])
    x = N("MixShader"); L(a.outputs[0], x.inputs[0]); L(N("BsdfTransparent").outputs[0], x.inputs[1]); L(N("Emission", Color=lin("#1a0f12")).outputs[0], x.inputs[2]); L(x.outputs[0], S); return m
INK = ink()
def toon(name, base, glow, crack=None):
    m, N, L, S = mat(name); em = N("Emission", Color=lin(base), Strength=glow); d = N("BsdfToon", Color=lin(base)); d.inputs["Size"].default_value = .55; d.inputs["Smooth"].default_value = .04; a = N("AddShader"); L(em.outputs[0], a.inputs[0]); L(d.outputs[0], a.inputs[1]); last = a
    if crack:
        tc = N("TexCoord"); v = N("TexVoronoi", feature="DISTANCE_TO_EDGE", Scale=2.6); L(tc.outputs["Object"], v.inputs["Vector"]); lt = N("Math", operation="LESS_THAN"); lt.inputs[1].default_value = .045; L(v.outputs[0], lt.inputs[0]); x = N("MixShader"); L(lt.outputs[0], x.inputs[0]); L(a.outputs[0], x.inputs[1]); L(N("Emission", Color=lin(crack), Strength=1.7).outputs[0], x.inputs[2]); last = x
    L(last.outputs[0], S); return m
def solid(name, r, m, rough, sub=1, line=.05):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1); o = bpy.context.object; o.name = name; s = Vector((random.random() * 50,) * 3)
    for v in o.data.vertices: v.co *= r * (1 + rough * noise.noise(v.co * 1.3 + s) * 2)
    o.data.materials.append(m); o.data.materials.append(INK); q = o.modifiers.new("ink", "SOLIDIFY"); q.thickness = r * line; q.offset = 1; q.use_flip_normals = True; q.material_offset = 1; return o
bpy.ops.rigidbody.world_add(); rw = sc.rigidbody_world; rw.point_cache.frame_end = END; rw.substeps_per_frame = 12
bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, 0)); pl = bpy.context.object; pl.hide_render = True; bpy.ops.rigidbody.object_add(type="PASSIVE"); pl.rigid_body.friction = .8; pl.rigid_body.restitution = .35
lava, grey = toon("lava", "#8f3a26", .55, "#ff9a2e"), toon("grey", "#4a5a66", .5)
for i in range(64):   # Bullet flies them: carried for three frames, then let go
    big = i < 42; r = random.choice((.07, .1, .14, .2, .28)) if big else random.uniform(.04, .1); o = solid(f"rock{i}", r, lava if big else grey, .35); p = (B + Vector((random.uniform(-.7, .7), .1, random.uniform(-.7, .7)))) if big else Vector((Z[0] + random.uniform(-1, 1), Z[1] + random.uniform(.2, 1.3), .1))
    t0 = HIT if big else FIRE; v = Vector((random.uniform(-3.6, 3.2), random.uniform(-6, -1.2), random.uniform(1, 7.5))) if big else Vector((random.uniform(-2, 1.2), random.uniform(-.4, 1.4), random.uniform(1.6, 4.4)))
    bpy.ops.rigidbody.object_add(type="ACTIVE"); b = o.rigid_body; b.mass = r * 20; b.restitution = .35; b.friction = .7; b.collision_shape = "CONVEX_HULL"; show(o, t0)
    for f, k in ((1, True), (t0 + 2, True), (t0 + 3, False)): b.kinematic = k; b.keyframe_insert("kinematic", frame=f)
    for f, d in ((1, 0), (t0 - 1, 0), (t0 + 3, 4)): key(o, "location", f, p + v * d / 24); key(o, "rotation_euler", f, tuple(random.uniform(0, 1) + d * w for w in (.2, .3, .15)))
    for fc in o.animation_data.action.fcurves:
        for kp in fc.keyframe_points: kp.interpolation = "LINEAR" if fc.data_path in ("location", "rotation_euler") else "CONSTANT"
puff = [toon("puffh", "#ffb347", .9), toon("puffs", "#6a4a48", .6)]
for i in range(20):   # smoke balls burst, slow down, shrink
    d = Vector((random.uniform(-1, 1), random.uniform(-.9, .1), random.uniform(-.5, 1))).normalized(); t0 = HIT + (i % 5) * 2; o = solid(f"puff{i}", 1, puff[i % 3 != 0], .3, 3, .035); show(o, t0, t0 + 34); R = random.uniform(.3, .7) * (.7 if i % 3 == 0 else 1); bpy.ops.object.shade_smooth()
    for f in range(t0, t0 + 35, 2): u = (f - t0) / 34; q = 1 - math.exp(-u * 5); s = max(.01, R * (q * 1.2 - u ** 3 * 1.2)); key(o, "location", f, B + d * 2.0 * q + Vector((.4 * q, .5 * q, .7 * u))); key(o, "scale", f, (s, s, s)); key(o, "rotation_euler", f, (u, u * 1.5, i))
    step(o)

# ---------- bills in the wind
pm, N, L, S = mat("paper"); tc = N("TexCoord"); w = N("TexWave", Scale=3.2, bands_direction="Y"); L(tc.outputs["UV"], w.inputs["Vector"]); cr = N("ValToRGB"); cr.color_ramp.interpolation = "CONSTANT"; e = cr.color_ramp.elements; e[0].color = lin("#8d97a3"); e[1].position = .2; e[1].color = lin("#eef0ea"); L(w.outputs[0], cr.inputs[0]); em = N("Emission", Strength=.55); d = N("BsdfDiffuse"); L(cr.outputs[0], em.inputs[0]); L(cr.outputs[0], d.inputs[0]); a = N("AddShader"); L(em.outputs[0], a.inputs[0]); L(d.outputs[0], a.inputs[1]); L(a.outputs[0], S)
for i in range(34):
    v = [(-.09 + .06 * a, -.13 + .13 * b, .035 * math.sin(a * 1.4 + b)) for b in range(3) for a in range(4)]; o = obj(f"bill{i}", v, [(b * 4 + a, b * 4 + a + 1, b * 4 + a + 5, b * 4 + a + 4) for b in range(2) for a in range(3)], pm, [(a / 3, b / 2) for b in range(3) for a in range(4)])
    p = Vector((random.uniform(-4, 3.5), random.uniform(3.6, 11), random.uniform(.3, 4.2))); sp = [random.uniform(-.25, .25) for _ in range(3)]
    for f in range(1, END + 1, 2):
        g = 0 if f < HIT else 2.4 * (1 - math.exp(-(f - HIT) / 9)); away = (p - B); away.z *= .4; away = away.normalized(); key(o, "location", f, p + Vector((-.012 * f, 0, .22 * math.sin(f * .07 + i))) + away * g); key(o, "rotation_euler", f, tuple(i + s * f * (1.6 if f > HIT else 1) for s in sp))
    step(o)

# ---------- sparks lifting off the floor while he charges, and mist with light in it
sm = energy("spark", ((0, "#7dffe0"), (.5, "#e4fff8")), 1.0, (1, 1, 1))
for i in range(46):
    a, q, s = random.uniform(0, 6.28), random.uniform(.5, 1.9), random.uniform(.008, .02); o = obj(f"spark{i}", [(0, 0, -s * 5), (s, 0, 0), (0, 0, s * 5), (-s, 0, 0)], [(0, 1, 2, 3)], sm); c = o.constraints.new("LOCKED_TRACK"); c.target = cam; c.track_axis, c.lock_axis = "TRACK_NEGATIVE_Y", "LOCK_Z"; show(o, 1, FIRE + 6)
    for f in range(1, FIRE + 7, 2): u = (f * random.uniform(.028, .03) + i / 46) % 1; key(o, "location", f, (Z[0] + math.cos(a) * q * (1 - .4 * u), Z[1] + math.sin(a) * q * .7, 2.6 * u)); key(o, "scale", f, (1 - u * .7,) * 3)
    step(o)
def mist(i, y, h, colour, k):
    m, N, L, S = mat(f"mist{i}"); tc = N("TexCoord"); mp = N("Mapping"); L(tc.outputs["Object"], mp.inputs[0]); mp.inputs["Scale"].default_value = (.35, 1, .8); nz = N("TexNoise", Detail=4.0, Scale=1.0); L(mp.outputs[0], nz.inputs["Vector"]); sx = N("SeparateXYZ"); L(tc.outputs["UV"], sx.inputs[0])
    r = N("MapRange"); [r.inputs[q].__setattr__("default_value", v) for q, v in ((1, .38), (2, .72), (3, 0), (4, k))]; L(nz.outputs[0], r.inputs[0]); inv = N("Math", operation="SUBTRACT"); inv.inputs[0].default_value = 1; L(sx.outputs[1], inv.inputs[1]); mu = N("Math", operation="MULTIPLY"); L(r.outputs[0], mu.inputs[0]); L(inv.outputs[0], mu.inputs[1])
    d = N("BsdfTranslucent", Color=lin(colour)); e = N("Emission", Color=lin(colour), Strength=.45); a = N("AddShader"); L(d.outputs[0], a.inputs[0]); L(e.outputs[0], a.inputs[1]); x = N("MixShader"); L(mu.outputs[0], x.inputs[0]); L(N("BsdfTransparent").outputs[0], x.inputs[1]); L(a.outputs[0], x.inputs[2]); L(x.outputs[0], S)
    o = obj(f"mist{i}", [(-9, y, 0), (9, y, 0), (9, y, h), (-9, y, h)], [(0, 1, 2, 3)], m, [(0, 0), (1, 0), (1, 1), (0, 1)]); o.visible_shadow = False
    for f, v in ((1, 0), (END, .9 + .5 * i)): mp.inputs["Location"].default_value = (v, i * 7, 0); mp.inputs["Location"].keyframe_insert("default_value", frame=f)
mist(0, 7.4, 1.5, "#8fb4c8", .55); mist(1, 8.8, 2.4, "#86a9c0", .6); mist(2, 11.5, 4.5, "#7f9fb8", .7)

# ---------- rain
rm, N, L, S = mat("rain"); x = N("MixShader"); x.inputs[0].default_value = .3; L(N("BsdfTransparent").outputs[0], x.inputs[1]); L(N("Emission", Color=lin("#b9d6ea"), Strength=.9).outputs[0], x.inputs[2]); L(x.outputs[0], S); v, f = [], []
for i in range(9000):
    X, Y, Q, l = random.uniform(-6, 6), random.uniform(3.8, 12), random.uniform(0, 100), random.uniform(.25, .6); n = len(v); v += [(X, Y, Q), (X + .005, Y, Q), (X + .005 + l * .12, Y, Q + l), (X + l * .12, Y, Q + l)]; f.append((n, n + 1, n + 2, n + 3))
rain = obj("rain", v, f, rm); key(rain, "location", 1, (0, 0, -.5)); key(rain, "location", END, (-10, 0, -86)); rain.visible_shadow = False
for fc in rain.animation_data.action.fcurves:
    for k in fc.keyframe_points: k.interpolation = "LINEAR"

# ---------- light
def lamp(name, kind, loc, colour, size, keys):
    d = bpy.data.lights.new(name, kind); d.color = lin(colour)[:3]; o = bpy.data.objects.new(name, d); o.location = loc; col.objects.link(o)
    if kind == "SUN": d.angle = .05; o.rotation_euler = size
    else: d.shadow_soft_size = size
    for f, e in keys: d.energy = e; d.keyframe_insert("energy", frame=f)
    if kind == "SUN": step(d)
    return o
flick = lambda a, b, e: [(f, e * random.uniform(.75, 1.2)) for f in range(a, b, 2)]
lamp("aura", "POINT", (Z[0], Z[1] - .7, .9), "#4dffd0", .3, [(1, 20), (30, 60), (50, 110), (61, 190), (64, 120), (END, 90)])
lamp("beam", "POINT", A.lerp(B, .45) + Vector((0, -.5, .3)), "#5dffd8", .4, [(1, 0), (FIRE, 0)] + flick(FIRE + 1, 106, 230) + [(END, 20)])
lamp("burst", "POINT", B - AX * .7, "#ff9440", .4, [(1, 0), (HIT - 1, 0), (HIT, 2200), (HIT + 6, 900), (HIT + 30, 300), (END, 120)])
lamp("bolt", "SUN", (0, 0, 9), "#cfe4ff", (.9, .35, .2), [(1, .25), (17, 5), (19, .6), (21, 3.4), (23, .25), (FIRE - 6, 4.5), (FIRE - 4, .25), (98, 4), (100, .4), (102, 2.4), (104, .25)])
wd = bpy.data.worlds.new("w"); sc.world = wd; wd.use_nodes = True; wd.node_tree.nodes["Background"].inputs[0].default_value = lin("#1b2735"); wd.node_tree.nodes["Background"].inputs[1].default_value = .5

# ---------- render
r = sc.render; r.engine = "CYCLES"; cy = sc.cycles; cy.device = "CPU"; cy.samples = spp; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .04; cy.use_denoising = True; cy.denoiser = "OPENIMAGEDENOISE"; cy.max_bounces = 4; cy.diffuse_bounces = 1; cy.glossy_bounces = 2; cy.transparent_max_bounces = 24; cy.caustics_reflective = cy.caustics_refractive = False
r.resolution_x, r.resolution_y, r.resolution_percentage = 1080, 1920, pct; r.use_persistent_data = True; sc.view_settings.view_transform = "Standard"; r.image_settings.file_format = "JPEG"; r.image_settings.quality = 96
sc.use_nodes = True; t = sc.node_tree; rl = next(n for n in t.nodes if n.type == "R_LAYERS"); co = next(n for n in t.nodes if n.type == "COMPOSITE"); gl = t.nodes.new("CompositorNodeGlare"); gl.glare_type = "FOG_GLOW"; gl.threshold = .95; gl.size = 7; gl.mix = -.55; gl.quality = "MEDIUM"; t.links.new(rl.outputs[0], gl.inputs[0]); cb = t.nodes.new("CompositorNodeColorBalance"); cb.correction_method = "LIFT_GAMMA_GAIN"; cb.lift = (.965, .985, 1.01); cb.gamma = (.98, .985, 1.0); cb.gain = (1.05, 1.03, 1.0); t.links.new(gl.outputs[0], cb.inputs["Image"]); t.links.new(cb.outputs[0], co.inputs[0])
os.makedirs(out, exist_ok=True); last = 0
for f in FR:
    for k in range(last + 1, f + 1): sc.frame_set(k)   # Bullet needs every frame in order
    last = f; r.filepath = f"{out}/{f:04d}.jpg"; bpy.ops.render.render(write_still=True); print("FRAME_DONE", f, flush=True)
print("rocks moved", sum((bpy.data.objects[f"rock{i}"].matrix_world.translation - B).length > 1 for i in range(42)), "of 42")

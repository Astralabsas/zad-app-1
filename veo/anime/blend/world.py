"""The shared 3D world of the fight: roof set, Zado, energy, paper, rain, light, render. A shot file sets END and HIT and B (where the blow lands) in the environment, then `from world import *`.
scene.py (the finished hit) keeps its own copy, so it still renders exactly as approved."""
import bpy, os, sys, math, random
from mathutils import Matrix, Vector, noise
out, pct, spp, fr = sys.argv[sys.argv.index("--") + 1:]; pct, spp = int(pct), int(spp)
if "-" in fr: rng, st = fr.split("/"); a, b = map(int, rng.split("-")); st, off = map(int, st.split("+")); FR = list(range(a + off, b + 1, st))
else: FR = [int(x) for x in fr.split(",")]
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art"); random.seed(7)
END, HIT = int(os.environ["END"]), int(os.environ["HIT"]); B = Vector(map(float, os.environ["B"].split(",")))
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

# ---------- camera: a list of cuts; each cut is a list of keys (frame, position, looks at, vertical field of view, focus distance, roll in degrees)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); aim = bpy.data.objects.new("aim", None); col.objects.link(cam); col.objects.link(aim); sc.camera = cam
c = cam.constraints.new("TRACK_TO"); c.target = aim; c.track_axis, c.up_axis = "TRACK_NEGATIVE_Z", "UP_Y"; c.use_target_z = True; cam.data.sensor_fit = "VERTICAL"; cam.data.sensor_height = 24; cam.data.dof.use_dof = True; cam.data.dof.aperture_fstop = .8; cam.data.clip_end = 400; cam.data.clip_start = .05
def shoot(cuts, shake=.1, hand=.012):
    ends = {c[-1][0] for c in cuts}
    for f, p, q, fov, d, roll in (k for c in cuts for k in c):
        key(cam, "location", f, p); key(aim, "location", f, q); key(aim, "rotation_euler", f, (0, math.radians(roll), 0)); cam.data.lens = 12 / math.tan(math.radians(fov / 2)); cam.data.keyframe_insert("lens", frame=f); cam.data.dof.focus_distance = d; cam.data.dof.keyframe_insert("focus_distance", frame=f)
    for o in (cam, aim, cam.data):
        for fc in o.animation_data.action.fcurves:
            for k in fc.keyframe_points: k.interpolation = "CONSTANT" if round(k.co.x) in ends else "BEZIER"; k.handle_left_type = k.handle_right_type = "AUTO_CLAMPED"
    for f in range(1, END + 1): k = max([w * (1 - (f - t) / 18) ** 2 for t, w in (shake if isinstance(shake, list) else [(HIT, shake)]) if t <= f < t + 18] + [0]); cam.delta_location = [hand * math.sin(f * a + b) + random.uniform(-k, k) for a, b in ((.21, 0), (.17, 2), (.26, 4))]; cam.keyframe_insert("delta_location", frame=f)

# ---------- energy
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

# ---------- characters: real models with drawn light (a fixed key direction cut into flat tones), posed on twos by pose(f)
KEYDOT = []   # every drawn material's light direction, see keylight()
def cel(name, dark, base, light, rim, hi=.62, lo=.02, face=None, lit=.22, vary=0, soft=0, gloss=0, rough=.25, wear=0, grain=0, streak=(1, 1, 7)):
    m, N, L, S = mat(name); ge = N("NewGeometry"); dt = N("VectorMath", operation="DOT_PRODUCT"); dt.inputs[1].default_value = Vector((-.5, -.62, .6)).normalized(); KEYDOT.append(dt); L(ge.outputs["Normal"], dt.inputs[0]); last = dt.outputs["Value"]
    if vary:   # painter's uneven stone
        nz = N("TexNoise", Scale=2.6, Detail=7.0, Distortion=.8); tc = N("TexCoord"); mp = N("Mapping"); mp.inputs["Scale"].default_value = (1, 1, .38); mp.inputs["Rotation"].default_value = (.3, .5, 0); L(tc.outputs["Object"], mp.inputs["Vector"]); L(mp.outputs[0], nz.inputs["Vector"]); a = N("Math", operation="MULTIPLY_ADD"); L(nz.outputs[0], a.inputs[0]); a.inputs[1].default_value = vary; a.inputs[2].default_value = -vary / 2; b = N("Math", operation="ADD"); L(a.outputs[0], b.inputs[0]); L(last, b.inputs[1]); last = b.outputs[0]
    r = N("MapRange"); r.inputs[1].default_value = -1; L(last, r.inputs[0]); cr = N("ValToRGB"); cr.color_ramp.interpolation = "CONSTANT"; e = cr.color_ramp.elements; e.new(.5); T = [(0, lin(dark)), ((lo + 1) / 2, lin(base)), ((hi + 1) / 2, lin(light))]
    if vary: mid = lambda a, b: tuple((x + y) / 2 for x, y in zip(a, b)); T = [T[0], ((lo + .82) / 2, mid(T[0][1], T[1][1])), T[1], ((hi + .74) / 2, mid(T[1][1], T[2][1])), T[2]]; e.new(.5); e.new(.5)
    for k, (p, h) in zip(e, T): k.position = p; k.color = h
    L(r.outputs[0], cr.inputs[0]); c = cr.outputs[0]
    def over(c, fac, h, blend="MIX"): mx = N("Mix", data_type="RGBA", blend_type=blend); L(fac, mx.inputs[0]); L(c, mx.inputs[6]); mx.inputs[7].default_value = h if isinstance(h, tuple) else lin(h); return mx.outputs[2]
    if vary > .4:
        vo = N("TexVoronoi", feature="DISTANCE_TO_EDGE", Scale=1.5); L(tc.outputs["Object"], vo.inputs["Vector"]); g = N("Math", operation="LESS_THAN"); g.inputs[1].default_value = .012; L(vo.outputs[0], g.inputs[0]); c = over(c, g.outputs[0], dark)
    if soft:   # airbrush: cooler towards the ground, one glossy spot high on the brow
        tc = N("TexCoord"); sx = N("SeparateXYZ"); L(tc.outputs["Object"], sx.inputs[0]); g = N("MapRange"); [g.inputs[k].__setattr__("default_value", v) for k, v in ((1, 1.15), (2, .1), (3, 0), (4, .75))]; L(sx.outputs[2], g.inputs[0]); c = over(c, g.outputs[0], "#7fc7cf", "MULTIPLY")
        vd = N("VectorMath", operation="DISTANCE"); vd.inputs[1].default_value = (-.34, -.42, 1.56); L(tc.outputs["Object"], vd.inputs[0]); g = N("Math", operation="LESS_THAN"); g.inputs[1].default_value = .085; L(vd.outputs["Value"], g.inputs[0]); c = over(c, g.outputs[0], "#f4fffb")
    if grain:   # fine drawn texture: brushed metal, pores, weave
        gc = N("TexCoord"); gm = N("Mapping"); gm.inputs["Scale"].default_value = streak; L(gc.outputs["Object"], gm.inputs["Vector"]); gn = N("TexNoise", Scale=9.0, Detail=5.0, Roughness=.65); L(gm.outputs[0], gn.inputs["Vector"]); up, dn = N("Math", operation="GREATER_THAN"), N("Math", operation="LESS_THAN"); up.inputs[1].default_value = .6; dn.inputs[1].default_value = .4
        for k, h in ((up, light), (dn, dark)): L(gn.outputs[0], k.inputs[0]); sc_ = N("Math", operation="MULTIPLY"); L(k.outputs[0], sc_.inputs[0]); sc_.inputs[1].default_value = grain; c = over(c, sc_.outputs[0], h)
    if wear:   # scratches of bare metal
        wc = N("TexCoord"); wm = N("Mapping"); wm.inputs["Scale"].default_value = (1, 1, .16); wm.inputs["Rotation"].default_value = (.5, .7, .2); L(wc.outputs["Object"], wm.inputs["Vector"]); wv = N("TexVoronoi", feature="DISTANCE_TO_EDGE", Scale=11.0); L(wm.outputs[0], wv.inputs["Vector"]); wl = N("Math", operation="LESS_THAN"); wl.inputs[1].default_value = .012; L(wv.outputs[0], wl.inputs[0]); wn = N("TexNoise", Scale=3.0); L(wc.outputs["Object"], wn.inputs["Vector"]); wg = N("Math", operation="GREATER_THAN"); wg.inputs[1].default_value = .57; L(wn.outputs[0], wg.inputs[0]); wa = N("Math", operation="MULTIPLY"); L(wl.outputs[0], wa.inputs[0]); L(wg.outputs[0], wa.inputs[1]); wb = N("Math", operation="MULTIPLY"); L(wa.outputs[0], wb.inputs[0]); wb.inputs[1].default_value = wear; c = over(c, wb.outputs[0], rim or light)
    if face:
        t = N("TexImage", image=face, extension="CLIP"); mx = N("Mix", data_type="RGBA"); L(t.outputs[1], mx.inputs[0]); L(c, mx.inputs[6]); L(t.outputs[0], mx.inputs[7]); c = mx.outputs[2]; m["face"] = t.name
    fz = N("LayerWeight", Blend=.5); g = N("Math", operation="GREATER_THAN"); g.inputs[1].default_value = .8; L(fz.outputs["Facing"], g.inputs[0]); mx = N("Mix", data_type="RGBA"); L(g.outputs[0], mx.inputs[0]); L(c, mx.inputs[6]); mx.inputs[7].default_value = lin(rim or "#ffffff")
    if rim: c = mx.outputs[2]
    em = N("Emission"); L(c, em.inputs[0]); d = N("BsdfToon"); d.inputs["Size"].default_value = .7; d.inputs["Smooth"].default_value = .05; dk = N("Mix", data_type="RGBA", blend_type="MULTIPLY"); dk.inputs[0].default_value = 1; L(c, dk.inputs[6]); dk.inputs[7].default_value = (lit,) * 3 + (1,); L(dk.outputs[2], d.inputs[0]); a = N("AddShader"); L(em.outputs[0], a.inputs[0]); L(d.outputs[0], a.inputs[1]); last = a
    if gloss:   # wet with rain: the lamps, the lit windows and the blasts slide over it
        gl_ = N("BsdfGlossy", Color=(1, 1, 1, 1)) if hasattr(bpy.types, "ShaderNodeBsdfGlossy") else N("BsdfAnisotropic", Color=(1, 1, 1, 1)); gl_.inputs["Roughness"].default_value = rough; fr_ = N("LayerWeight", Blend=.35); mr = N("MapRange"); [mr.inputs[k].__setattr__("default_value", v) for k, v in ((1, 0), (2, .8), (3, gloss * .35), (4, gloss))]; L(fr_.outputs["Fresnel"], mr.inputs[0]); x = N("MixShader"); L(mr.outputs[0], x.inputs[0]); L(a.outputs[0], x.inputs[1]); L(gl_.outputs[0], x.inputs[2]); last = x
    L(last.outputs[0], S); return m
def inked(o, t):
    o.data.materials.append(INK); q = o.modifiers.new("ink", "SOLIDIFY"); q.thickness = t; q.offset = 1; q.use_flip_normals = True; q.material_offset = 9; q.use_rim = False; return o
smooth = lambda o: (o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)), o)[1]
ARM = ((0, .95), (.3, 1.06), (.5, .9), (.72, 1.08), (1, .8)); LEG = ((0, 1.08), (.4, 1.0), (1, .8))   # shoulder to wrist, hip to ankle
def along_limb(sh, t): a, b = next(((a, b) for a, b in zip(sh, sh[1:]) if t <= b[0]), sh[-2:]); u = (t - a[0]) / (b[0] - a[0]); return a[1] + (b[1] - a[1]) * u * u * (3 - 2 * u)
def sweep(pts, rad, n=18, k=16, shape=None):   # round-ended tube along a curve through three points
    a, b, c = map(Vector, pts); b = 2 * b - (a + c) / 2; v, x0 = [], None
    for j in range(k + 1):
        t = j / k; p = a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t * t; d = ((b - a) * (1 - t) + (c - b) * t).normalized(); x = d.cross(Vector((.13, .2, 1))) if x0 is None else x0 - d * x0.dot(d); x0 = x.normalized(); y = d.cross(x0)
        r = (rad[0] + (rad[1] - rad[0]) * t) * (along_limb(shape, t) if shape else 1); cap = min(t, 1 - t) * k; r *= (.05, .62, .9)[int(cap)] if cap < 3 else 1; v += [p + x0 * math.cos(q) * r + y * math.sin(q) * r for q in (2 * math.pi * i / n for i in range(n))]
    return v, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k) for i in range(n)]
def reshape(o, v): o.data.vertices.foreach_set("co", [q for p in v for q in p]); o.data.update()
import bmesh
def fixn(o): b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(o.data); b.free(); return o

# Zado: front is -Y, feet on the ground
FACE = {n: bpy.data.images.load(f"{ART}/face_{n}.png") for n in ("grit", "set", "shout", "blink", "smile")}
SK = ("#35a08f", "#74ddba", "#aaf5d8", "#e2fff6"); skin = cel("skinz", *SK, lit=.14, gloss=.16, rough=.3); skinb = cel("skinback", *SK, lit=.14, soft=1, gloss=.16, rough=.3); skinf = cel("skinface", *SK, lit=.14, soft=1, gloss=.16, rough=.3, face=FACE["grit"]); leaf = cel("leaf", "#2f8a45", "#58b85c", "#8fdc78", "#d5ffc0", hi=.5, grain=.35, streak=(6, 1, 1), gloss=.15); vein = cel("vein", "#6fca70", "#a9ec90", "#c4f7ac", "#e0ffd0")
root = bpy.data.objects.new("zado", None); col.objects.link(root); root.rotation_mode = "XYZ"
def part(name, v, f, *ms, ink=.013): o = fixn(smooth(obj(name, v, f, ms[0]))); [o.data.materials.append(x) for x in ms[1:]]; o.parent = root; return inked(o, ink) if ink else o
nu, nv = 72, 48; v = []
for j in range(nv + 1):
    a = math.pi * max(.004, min(.996, j / nv)); q = math.sin(a) ** .8 * .7 * (1 + .17 * math.cos(a)) * (1 - .035 * math.exp(-((math.cos(a) + .3) / .16) ** 2)); v += [(q * math.sin(2 * math.pi * i / nu), -q * .93 * math.cos(2 * math.pi * i / nu), 1.02 - .78 * math.cos(a)) for i in range(nu)]
f = [(j * nu + i, j * nu + (i + 1) % nu, (j + 1) * nu + (i + 1) % nu, (j + 1) * nu + i) for j in range(nv) for i in range(nu)]
body = part("body", v, f, skinb, skinf, ink=.017); uvl = body.data.uv_layers.new()
for p in body.data.polygons:
    p.material_index = 1 if p.center.y < -.06 else 0
    for li in p.loop_indices: q = body.data.vertices[body.data.loops[li].vertex_index].co; uvl.data[li].uv = (q.x / 1.5 + .5, (q.z - .24) / 1.56)
arm = [part(f"arm{i}", *sweep(((0, 0, 0), (.1, 0, 0), (.3, 0, 0)), (.15, .12)), skin) for i in (0, 1)]
leg = [part(f"leg{i}", *sweep(((s * .3, 0, .5), (s * .36, 0, .3), (s * .42, -.05, .08)), (.24, .2)), skin) for i, s in enumerate((-1, 1))]
foot = []
for i, s in enumerate((-1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=16, radius=1); o = bpy.context.object
    for q in o.data.vertices: q.co = Vector((q.co.x * (.21 + .05 * max(0, -q.co.y)), q.co.y * .29 - .05 * max(0, -q.co.y), max(-.12, q.co.z * (.17 - .05 * max(0, -q.co.y)))))
    o.data.materials.append(skin); o.parent = root; foot.append(inked(smooth(o), .013))
def hand(name, fist):   # fingers point to -Y, back of the hand up; the pieces are fused like clay
    bits = []
    def ball(p, r): bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1, location=p); o = bpy.context.object; o.scale = r; bits.append(o)
    def rod(a, b, c, r): v, f = sweep((a, b, c), (r, r * .85), 12, 10); bits.append(obj("rod", v, f, skin))
    if fist:
        ball((0, 0, 0), (.18, .16, .155))
        for i in range(4): x = -.108 + i * .072; rod((x * 1.05, -.05, .09), (x * 1.05, -.205, .035), (x * .95, -.1, -.07), .06)
        rod((-.16, -.02, -.03), (-.14, -.18, -.06), (.02, -.205, -.05), .052)
    else:
        ball((0, 0, 0), (.16, .15, .085))
        for i in range(4): x = -.125 + i * .083; rod((x * .8, -.08, 0), (x * 1.2, -.19, .012), (x * 1.55, -.3 + abs(i - 1.6) * .025, -.015), .044)
        rod((-.1, .02, 0), (-.2, -.03, 0), (-.25, -.12, -.01), .046)
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in bits]; bpy.context.view_layer.objects.active = bits[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = name; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.data.materials.clear(); o.data.materials.append(skin); q = o.modifiers.new("fuse", "REMESH"); q.mode = "VOXEL"; q.voxel_size = .011; q.use_smooth_shade = True; q = o.modifiers.new("soft", "SMOOTH"); q.iterations = 3; bpy.ops.object.convert(target="MESH"); smooth(o); o.parent = root; o.rotation_mode = "QUATERNION"; return inked(o, .011)
def fist(name):   # one clenched block, the fingers are drawn on it as ink grooves
    pw = lambda c, e: math.copysign(abs(c) ** e, c); n, k = 40, 26; A = (.185, .165, .16)
    def at(a, b, g=0): x, y, z = A[0] * pw(math.cos(b), .62) * pw(math.sin(a), .62), -A[1] * pw(math.cos(b), .62) * pw(math.cos(a), .62), A[2] * pw(math.sin(b), .62); w = 1 + g; return Vector((x * w * (1 + .3 * y), y * w, z * w * (1 - .12 * (y > 0))))
    v = []
    for j in range(k + 1):
        for i in range(n):
            p = at(2 * math.pi * i / n, math.pi * (max(.01, min(.99, j / k)) - .5)); front = max(0, min(1, (-p.y - .02) / .08)); p *= 1 + front * .07 * (abs(math.cos(math.pi * p.x / .0925)) ** .5 - .6); v.append(p)
    f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k) for i in range(n)] + [tuple(range(n - 1, -1, -1)), tuple(range(k * n, k * n + n))]; mi = [0] * len(f)
    def add_(vv, ff, m): o = len(v); v.extend(vv); f.extend(tuple(x + o for x in q) for q in ff); mi.extend([m] * len(ff))
    for gx in (-.088, 0, .088):   # between the fingers, from the knuckles round to the palm
        t = [math.radians(62 - 100 * q / 10) for q in range(11)]; c = [Vector((gx * (1 - .05), -A[1] * pw(math.cos(a), .62) * 1.0, A[2] * pw(math.sin(a), .62) * 1.0)) for a in t]; r = [.0025 + .0065 * math.sin(math.pi * q / 10) for q in range(11)]; add_([p + Vector((math.cos(h) * w, -abs(math.sin(h)) * w * math.cos(a), math.sin(h) * w * .6)) for p, w, a in zip(c, r, t) for h in (0, 1.26, 2.51, 3.77, 5.03)], [(q * 5 + e, q * 5 + (e + 1) % 5, (q + 1) * 5 + (e + 1) % 5, (q + 1) * 5 + e) for q in range(10) for e in range(5)], 1)
    add_(*sweep(((-.185, .02, -.02), (-.15, -.17, -.05), (.03, -.185, -.075)), (.06, .05), 14, 12), 0)   # thumb across the front
    o = smooth(obj(name, v, f, skin)); o.data.polygons.foreach_set("material_index", mi); o.data.materials.append(INK); fixn(o); o.parent = root; o.rotation_mode = "QUATERNION"; return inked(o, .011)
hands = {(k, i): fist(f"handfist{i}") if k == "fist" else hand(f"handopen{i}", False) for k in ("fist", "open") for i in (0, 1)}
for k in ("fist", "open"): hands[k, 1].data.transform(__import__("mathutils").Matrix.Scale(-1, 4, (1, 0, 0))); hands[k, 1].data.flip_normals()
stem = part("stem", *sweep(((0, 0, 1.76), (.01, 0, 1.9), (0, 0, 2.02)), (.036, .03), 10), leaf, ink=.01)
def leafverts(s, lift, sway, push=0):
    v = []
    for j in range(13):
        t = j / 12; w = .15 * math.sin(math.pi * t ** .8) ** .8; bx, bz = s * .4 * t, lift * .5 * t - .3 * t * t + .1 * t
        for i in range(7): u = i / 3 - 1; v.append((bx + sway * t, u * w * .55 - .03 + push * t * t, 2.0 + bz + abs(u) * w * .5 + u * w * .72))
    return v
lf = [(j * 7 + i, j * 7 + i + 1, j * 7 + i + 8, j * 7 + i + 7) for j in range(12) for i in range(6)]
leaves = []
for i, s in enumerate((-1, 1)):
    o = smooth(obj(f"leaf{i}", leafverts(s, .9, 0), lf, leaf)); o.data.materials.append(vein); o.parent = root; q = o.modifiers.new("thick", "SOLIDIFY"); q.thickness = .022; inked(o, .012); leaves.append(o)
    for p in o.data.polygons: p.material_index = 0
def star(q, r, seed):   # flat burst that faces the lens
    R = random.Random(seed + q); v = [(0, 0, 0)]
    for i in range(36): x = 2 * math.pi * i / 36; d = r * (R.uniform(.75, 1.5) if i % 2 else R.uniform(.28, .42)); v.append((math.cos(x) * d, 0, math.sin(x) * d))
    return v
starm = mat("starm"); starm[3]; starm[2](starm[1]("Emission", Color=lin("#fffbe6"), Strength=1.6).outputs[0], starm[3]); starm = starm[0]
ringm = energy("ringm", ((0, "#4fe3c6"), (.55, "#c8fff0")), .95, (1.5, 1.5, 1.5), .36)
def torus(name, r, t, m):
    n, k = 64, 6; v = [((r + t * math.cos(b)) * math.cos(a), (r + t * math.cos(b)) * math.sin(a), t * .5 * math.sin(b)) for a in [2 * math.pi * i / n for i in range(n)] for b in [2 * math.pi * j / k for j in range(k)]]
    f = [(i * k + j, ((i + 1) % n) * k + j, ((i + 1) % n) * k + (j + 1) % k, i * k + (j + 1) % k) for i in range(n) for j in range(k)]; o = obj(name, v, f, m); o.rotation_mode = "QUATERNION"; return o
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "stage.py")).read())
fire = energy("fire", ((0, "#ff7a1c"), (.5, "#ffc65a"), (.58, "#fff3c4")), 1.5, (2, 2, 2), .36)
bpy.ops.rigidbody.world_add(); rw = sc.rigidbody_world; rw.point_cache.frame_end = END; rw.substeps_per_frame = 12
bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, 0)); pl = bpy.context.object; pl.hide_render = True; bpy.ops.rigidbody.object_add(type="PASSIVE"); pl.rigid_body.friction = .8; pl.rigid_body.restitution = .35
grey = toon("grey", "#4a5a66", .5)
def loose(o, t0, p, v, spin):   # carried for three frames, then Bullet takes over
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.rigidbody.object_add(type="ACTIVE"); b = o.rigid_body; b.restitution = .3; b.friction = .7; b.collision_shape = "CONVEX_HULL"; b.collision_margin = .002; b.mass = 2; o.select_set(False)
    for f, k in ((1, True), (t0 + 2, True), (t0 + 3, False)): b.kinematic = k; b.keyframe_insert("kinematic", frame=f)
    q0 = o.rotation_quaternion.copy() if o.rotation_mode == "QUATERNION" else None
    for f in range(t0, t0 + 4):
        d = f - t0; key(o, "location", f, p + v * d / 24)
        if q0: key(o, "rotation_quaternion", f, __import__("mathutils").Quaternion(spin.normalized(), spin.length * d / 24) @ q0)
    for fc in o.animation_data.action.fcurves:
        for kp in fc.keyframe_points:
            if t0 <= kp.co.x and fc.data_path in ("location", "rotation_quaternion"): kp.interpolation = "LINEAR"
# ---------- bills in the wind
pm, N, L, S = mat("paper"); cr = N("TexImage", image=img("bill")[0]); em = N("Emission", Strength=.55); d = N("BsdfDiffuse"); L(cr.outputs[0], em.inputs[0]); L(cr.outputs[0], d.inputs[0]); a = N("AddShader"); L(em.outputs[0], a.inputs[0]); L(d.outputs[0], a.inputs[1]); L(a.outputs[0], S)
for i in range(34):
    v = [(-.09 + .06 * a, -.13 + .13 * b, .035 * math.sin(a * 1.4 + b)) for b in range(3) for a in range(4)]; o = obj(f"bill{i}", v, [(b * 4 + a, b * 4 + a + 1, b * 4 + a + 5, b * 4 + a + 4) for b in range(2) for a in range(3)], pm, [(a / 3, b / 2) for b in range(3) for a in range(4)])
    p = Vector((random.uniform(-4, 3.5), random.uniform(4.6, 11), random.uniform(.3, 4.2))); p.y += 3.5 if p.y < 6.2 and p.x > -1.8 else 0; sp = [random.uniform(-.25, .25) for _ in range(3)]
    for f in range(1, END + 1, 2):
        g = 0 if f < HIT else 2.4 * (1 - math.exp(-(f - HIT) / 9)); away = (p - B); away.z *= .4; away = away.normalized(); key(o, "location", f, p + Vector((-.012 * f, 0, .22 * math.sin(f * .07 + i))) + away * g); key(o, "rotation_euler", f, tuple(i + s * f * (1.6 if f > HIT else 1) for s in sp))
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
for i in range(12000):
    X, Y, Q, l = random.uniform(-6, 6), random.uniform(2.6, 13), random.uniform(0, 100), random.uniform(.25, .6); n = len(v); v += [(X, Y, Q), (X + .005, Y, Q), (X + .005 + l * .12, Y, Q + l), (X + l * .12, Y, Q + l)]; f.append((n, n + 1, n + 2, n + 3))
rain = obj("rain", v, f, rm); key(rain, "location", 1, (0, 0, -.5)); key(rain, "location", END, (-10, 0, -86)); rain.visible_shadow = False
for fc in rain.animation_data.action.fcurves:
    for k in fc.keyframe_points: k.interpolation = "LINEAR"

# ---------- light
def lamp(name, kind, loc, colour, size, keys):
    d = bpy.data.lights.new(name, kind); d.color = lin(colour)[:3]; o = bpy.data.objects.new(name, d); o.location = loc; o.visible_glossy = False; col.objects.link(o)   # or its bulb shows as a ball in the puddles
    if kind == "SUN": d.angle = .05; o.rotation_euler = size
    else: setattr(d, "size" if kind == "AREA" else "shadow_soft_size", size)
    for f, e in keys: d.energy = e; d.keyframe_insert("energy", frame=f)
    if kind == "SUN": step(d)
    return o
flick = lambda a, b, e: [(f, e * random.uniform(.75, 1.2)) for f in range(a, b, 2)]
wd = bpy.data.worlds.new("w"); sc.world = wd; wd.use_nodes = True; wd.node_tree.nodes["Background"].inputs[0].default_value = lin("#1b2735"); wd.node_tree.nodes["Background"].inputs[1].default_value = .5

# ---------- render
r = sc.render; r.engine = "CYCLES"; cy = sc.cycles; cy.device = "CPU"; cy.samples = spp; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .04; cy.use_denoising = True; cy.denoiser = "OPENIMAGEDENOISE"; cy.max_bounces = 4; cy.diffuse_bounces = 1; cy.glossy_bounces = 2; cy.transparent_max_bounces = 24; cy.caustics_reflective = cy.caustics_refractive = False
r.resolution_x, r.resolution_y, r.resolution_percentage = 1080, 1920, pct; r.use_persistent_data = True; sc.view_settings.view_transform = "Standard"; r.image_settings.file_format = "JPEG"; r.image_settings.quality = 96
sc.use_nodes = True; t = sc.node_tree; rl = next(n for n in t.nodes if n.type == "R_LAYERS"); co = next(n for n in t.nodes if n.type == "COMPOSITE"); gl = t.nodes.new("CompositorNodeGlare"); gl.glare_type = "FOG_GLOW"; gl.threshold = .95; gl.size = 7; gl.mix = -.55; gl.quality = "MEDIUM"; t.links.new(rl.outputs[0], gl.inputs[0]); cb = t.nodes.new("CompositorNodeColorBalance"); cb.correction_method = "LIFT_GAMMA_GAIN"; cb.lift = (.965, .985, 1.01); cb.gamma = (.98, .985, 1.0); cb.gain = (1.05, 1.03, 1.0); t.links.new(gl.outputs[0], cb.inputs["Image"]); hs = t.nodes.new("CompositorNodeHueSat"); hs.inputs["Saturation"].default_value = 1.12; t.links.new(cb.outputs[0], hs.inputs["Image"]); t.links.new(hs.outputs[0], co.inputs[0])
def render(act):   # act(frame) poses everything that is not keyed
    os.makedirs(out, exist_ok=True); last = 0
    for f in FR:
        for k in range(last + 1, f + 1): sc.frame_set(k)   # Bullet needs every frame in order
        last = f; [t(f - (f - 1) % 2) for t in TICK]; act(f); r.filepath = f"{out}/{f:04d}.jpg"; bpy.ops.render.render(write_still=True); print("FRAME_DONE", f, flush=True)

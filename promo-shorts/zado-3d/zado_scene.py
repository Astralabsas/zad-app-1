"""Zado in 3D (suit + sunglasses), built from primitives, rendered headless in CI.

blender -b -P zado_scene.py -- <shot> <out_dir> [--frames a,b,c]
Shots: eyes (macro push-in on the shades, 1.875 s), hero (full-body orbit, 2.5 s).
"""
import bpy, math, sys, os
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SHOT = argv[0] if argv else "hero"
OUT = argv[1] if len(argv) > 1 else "/tmp/zado3d"
ONLY = [int(x) for x in argv[argv.index("--frames") + 1].split(",")] if "--frames" in argv else None

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
FPS = 30


def lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mat(name, color, rough=0.5, metal=0.0, sss=0.0, coat=0.0, emit=None, strength=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(color), 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if sss:
        b.inputs["Subsurface Weight"].default_value = sss
        b.inputs["Subsurface Radius"].default_value = (0.4, 0.8, 0.5)
        b.inputs["Subsurface Scale"].default_value = 0.08
    if coat:
        b.inputs["Coat Weight"].default_value = coat
    if emit:
        b.inputs["Emission Color"].default_value = (*lin(emit), 1)
        b.inputs["Emission Strength"].default_value = strength
    return m


def put(obj, m, smooth=True, sub=0):
    obj.data.materials.append(m)
    if smooth and hasattr(obj.data, "polygons"):
        for p in obj.data.polygons:
            p.use_smooth = True
    if sub:
        obj.modifiers.new("sub", "SUBSURF").levels = sub
        obj.modifiers["sub"].render_levels = sub
    return obj


def sphere(loc, scale, seg=64):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, radius=1, location=loc)
    o = bpy.context.object
    o.scale = scale
    return o


def cube(loc, scale, bevel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=2, location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = scale
    if bevel:
        bm = o.modifiers.new("bev", "BEVEL")
        bm.width, bm.segments, bm.affect = bevel, 5, "EDGES"
        bm.use_clamp_overlap = True
    return o


def look(obj, target):
    c = obj.constraints.new("TRACK_TO")
    c.target = target
    c.track_axis, c.up_axis = "TRACK_NEGATIVE_Z", "UP_Y"


# ---------------------------------------------------------------- Zado
Z0, SX, SY, SZ = 1.55, 1.0, 0.92, 1.1   # egg centre and radii; the front faces -Y


def taper(z):            # egg: narrower toward the top (z in -1..1, local)
    return 1 - 0.16 * max(z, 0)


def surf_y(x, z):        # world-space front surface y at world (x, z)
    zl = (z - Z0) / SZ
    t = taper(zl)
    r = 1 - zl * zl - (x / (SX * t)) ** 2
    return -SY * t * math.sqrt(max(r, 0.0))


def egg(name, grow, keep=None):
    o = sphere((0, 0, Z0), (1, 1, 1), seg=96)
    o.name = name
    me = o.data
    for v in me.vertices:
        x, y, z = v.co
        t = taper(z)
        v.co = Vector((x * SX * t * grow, y * SY * t * grow, z * SZ * grow))
    if keep:
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co.x, v.co.y, v.co.z / SZ)], context="VERTS")
        bm.to_mesh(me)
        bm.free()
        o.modifiers.new("solid", "SOLIDIFY").thickness = 0.03
    return o


MINT = mat("mint", "#7AE3B6", rough=0.42, sss=0.25, coat=0.3)
SUIT = mat("suit", "#15171a", rough=0.62)
SHIRT = mat("shirt", "#F4F2EC", rough=0.55)
GLOSS = mat("gloss", "#050505", rough=0.12, coat=1.0)
LENS = mat("lens", "#0b0d0e", rough=0.03, metal=0.6, coat=1.0)
LEAF = mat("leaf", "#6CC04A", rough=0.45, sss=0.2)
BLUSH = mat("blush", "#F29A9A", rough=0.6)
INK = mat("ink", "#1d3b2f", rough=0.5)

def outfit():
    """One smooth body; suit, shirt and skin are painted by masks on object coords (no jagged cut edges)."""
    m = bpy.data.materials.new("outfit")
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    N.clear()
    out = N.new("ShaderNodeOutputMaterial")

    def bsdf(src):
        n = N.new("ShaderNodeBsdfPrincipled")
        sb = src.node_tree.nodes["Principled BSDF"]
        for k in ("Base Color", "Roughness", "Metallic", "Subsurface Weight", "Subsurface Radius", "Subsurface Scale", "Coat Weight"):
            n.inputs[k].default_value = sb.inputs[k].default_value
        return n

    def op(kind, a, b=None, clamp=False):
        n = N.new("ShaderNodeMath")
        n.operation, n.use_clamp = kind, clamp
        for i, v in enumerate((a, b)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                L.new(v, n.inputs[i])
        return n.outputs[0]

    tc = N.new("ShaderNodeTexCoord")
    xyz = N.new("ShaderNodeSeparateXYZ")
    L.new(tc.outputs["Object"], xyz.inputs[0])
    x, y, z = xyz.outputs
    zn = op("DIVIDE", z, SZ)
    # V opening: front (y<0) and |x| < 0.44*(zn+0.66)
    vee = op("MULTIPLY", op("LESS_THAN", op("ABSOLUTE", x), op("MULTIPLY", op("ADD", zn, 0.7), 0.5)), op("LESS_THAN", y, 0.0))
    jacket = op("MULTIPLY", op("LESS_THAN", zn, -0.16), op("SUBTRACT", 1.0, vee), clamp=True)
    shirt = op("LESS_THAN", zn, -0.09)
    mix1 = N.new("ShaderNodeMixShader")
    L.new(shirt, mix1.inputs[0])
    L.new(bsdf(MINT).outputs[0], mix1.inputs[1])
    L.new(bsdf(SHIRT).outputs[0], mix1.inputs[2])
    mix2 = N.new("ShaderNodeMixShader")
    L.new(jacket, mix2.inputs[0])
    L.new(mix1.outputs[0], mix2.inputs[1])
    L.new(bsdf(SUIT).outputs[0], mix2.inputs[2])
    L.new(mix2.outputs[0], out.inputs[0])
    return m


parts = []
body = put(egg("body", 1.0), outfit(), sub=1)
parts.append(body)

# tie: lies on the shirt inside the V
TZ = Z0 - 0.48
tie = cube((0, surf_y(0, TZ) - 0.04, TZ), (0.08, 0.025, 0.27), bevel=0.03, rot=(math.radians(18), 0, 0))
put(tie, GLOSS, smooth=False)
knot = sphere((0, surf_y(0, Z0 - 0.17) - 0.035, Z0 - 0.17), (0.075, 0.045, 0.06), seg=24)
parts += [tie, put(knot, GLOSS)]

# sunglasses, wrapped onto the face (outer edges swing back)
GZ = Z0 + 0.5
for sx in (-1, 1):
    x = sx * 0.36
    rot = (0, 0, sx * math.radians(18))
    parts.append(put(cube((x, surf_y(x, GZ) - 0.08, GZ), (0.3, 0.03, 0.18), bevel=0.1, rot=rot), LENS, smooth=False))
    parts.append(put(cube((x, surf_y(x, GZ) - 0.055, GZ), (0.335, 0.035, 0.215), bevel=0.11, rot=rot), GLOSS, smooth=False))
parts.append(put(cube((0, surf_y(0, GZ) - 0.07, GZ + 0.07), (0.07, 0.025, 0.02), bevel=0.01), GLOSS, smooth=False))

# blush + smile
for sx in (-1, 1):
    b = sphere((sx * 0.55, surf_y(sx * 0.55, Z0 + 0.12) + 0.03, Z0 + 0.12), (0.13, 0.05, 0.08), seg=24)
    b.rotation_euler.z = -sx * math.radians(30)
    parts.append(put(b, BLUSH))
cu = bpy.data.curves.new("smile", "CURVE")
cu.dimensions, cu.bevel_depth = "3D", 0.018
sp = cu.splines.new("BEZIER")
sp.bezier_points.add(2)
for p, (x, z) in zip(sp.bezier_points, [(-0.14, Z0 + 0.1), (0, Z0 + 0.04), (0.14, Z0 + 0.1)]):
    p.co = (x, surf_y(x, z) - 0.01, z)
    p.handle_left_type = p.handle_right_type = "AUTO"
smile = bpy.data.objects.new("smile", cu)
sc.collection.objects.link(smile)
parts.append(put(smile, INK, smooth=False))

# sprout
top = Z0 + SZ
bpy.ops.mesh.primitive_cylinder_add(radius=0.045, depth=0.36, location=(0, 0, top + 0.12))
parts.append(put(bpy.context.object, LEAF))
for sx in (-1, 1):
    leaf = sphere((sx * 0.27, 0, top + 0.33), (0.3, 0.06, 0.15), seg=32)
    leaf.rotation_euler = (0, sx * math.radians(-28), 0)
    parts.append(put(leaf, LEAF))

# arms (sleeves + hands) and legs (trousers + shoes)
for sx in (-1, 1):
    s = sphere((sx * 1.02, 0, Z0 - 0.45), (0.2, 0.2, 0.42), seg=32)
    s.rotation_euler.y = sx * math.radians(22)
    parts.append(put(s, SUIT))
    parts.append(put(sphere((sx * 1.17, -0.03, Z0 - 0.9), (0.16, 0.16, 0.16), seg=32), MINT))
    bpy.ops.mesh.primitive_cylinder_add(radius=0.2, depth=0.45, location=(sx * 0.38, 0, 0.42))
    parts.append(put(bpy.context.object, SUIT))
    parts.append(put(sphere((sx * 0.4, -0.12, 0.12), (0.24, 0.36, 0.13), seg=32), GLOSS))

root = bpy.data.objects.new("zado", None)
sc.collection.objects.link(root)
for p in parts:
    p.parent = root

GLB = os.environ.get("ZADO_GLB")   # image-to-3D model of Zado replaces the primitive build
if GLB:
    for p in parts:
        bpy.data.objects.remove(p, do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=GLB)
    objs = list(bpy.context.selected_objects)
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in objs if o.type == "MESH" for c in o.bound_box]
    lo = Vector((min(v.x for v in pts), min(v.y for v in pts), min(v.z for v in pts)))
    hi = Vector((max(v.x for v in pts), max(v.y for v in pts), max(v.z for v in pts)))
    k = 3.1 / (hi.z - lo.z)
    holder = bpy.data.objects.new("glb", None)
    sc.collection.objects.link(holder)
    for o in objs:
        if o.parent is None:
            o.parent = holder
    holder.scale = (k, k, k)
    holder.location = (-(lo.x + hi.x) / 2 * k, -(lo.y + hi.y) / 2 * k, -lo.z * k)
    holder.rotation_euler.z = math.radians(float(os.environ.get("GLB_ROT", "0")))
    holder.parent = root

# ---------------------------------------------------------------- stage: red noir
sc.world = bpy.data.worlds.new("w")
sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (*lin("#120202"), 1)
bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
put(bpy.context.object, mat("floor", "#1a0505", rough=0.22), smooth=False)
bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 6, 10), rotation=(math.radians(90), 0, 0))
put(bpy.context.object, mat("back", "#5a0a06", emit="#7a0d07", strength=0.8), smooth=False)
for x, yy in ((-2.2, 4), (1.3, 4), (2.6, 4), (-1.2, -7), (0.9, -7), (1.8, -7)):   # back strips + strips behind camera (streaks in the shades)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(x, yy, 3), rotation=(math.radians(90), 0, 0))
    o = bpy.context.object
    o.scale = (0.04, 8, 1)
    put(o, mat("strip", "#ffffff", emit="#ffffff", strength=25), smooth=False)

aim = bpy.data.objects.new("aim", None)
sc.collection.objects.link(aim)
aim.location = (0, 0, Z0)


def area(name, loc, energy, color, size):
    d = bpy.data.lights.new(name, "AREA")
    d.energy, d.color, d.size = energy, lin(color), size
    o = bpy.data.objects.new(name, d)
    sc.collection.objects.link(o)
    o.location = loc
    look(o, aim)


area("key", (-3, -3.5, 4), 900, "#FFE9D6", 2.5)
area("rim", (2.5, 3, 3.5), 2500, "#FF2A12", 1.5)
area("rim2", (-2.5, 3, 2.5), 1200, "#FF5A20", 1.5)
area("fill", (3, -4, 1.5), 120, "#FFFFFF", 3)

cam_d = bpy.data.cameras.new("cam")
cam = bpy.data.objects.new("cam", cam_d)
sc.collection.objects.link(cam)
sc.camera = cam
cam_d.sensor_fit, cam_d.sensor_width = "HORIZONTAL", 20.25   # 9:16
cam_d.dof.use_dof = True
look(cam, aim)


def key(obj, path, frame, value):
    setattr(obj, path, Vector(value) if isinstance(value, tuple) else value)
    obj.keyframe_insert(path, frame=frame)


if SHOT == "eyes":
    N = 56
    aim.location = (0, surf_y(0, GZ), GZ)
    cam_d.dof.focus_object, cam_d.dof.aperture_fstop = aim, 1.8
    key(cam, "location", 1, (0.5, -4.6, GZ + 0.1))
    key(cam, "location", N, (0.1, -3.4, GZ))
    key(cam_d, "lens", 1, 55)
    key(cam_d, "lens", N, 70)
    key(root, "rotation_euler", 1, (0, 0, math.radians(-6)))
    key(root, "rotation_euler", N, (0, 0, math.radians(2)))
else:  # hero
    N = 75
    aim.location = (0, 0, Z0 - 0.1)
    cam_d.dof.focus_object, cam_d.dof.aperture_fstop = aim, 2.8
    cam_d.lens = 40
    for f, a in ((1, -40), (N, 18)):
        rr = 7.2
        key(cam, "location", f, (rr * math.sin(math.radians(a)), -rr * math.cos(math.radians(a)), 1.2))
    key(root, "location", 1, (0, 0, 0))
    key(root, "location", 38, (0, 0, 0.08))
    key(root, "location", N, (0, 0, 0))

# ---------------------------------------------------------------- render
r = sc.render
r.engine = os.environ.get("ENGINE", "CYCLES")
sc.cycles.device = "CPU"
sc.cycles.samples = int(os.environ.get("SAMPLES", "32"))
sc.cycles.use_adaptive_sampling = True
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 6
r.resolution_x, r.resolution_y, r.resolution_percentage = 1080, 1920, int(os.environ.get("PCT", "100"))
r.fps = FPS
r.use_motion_blur = True
r.use_persistent_data = True
try:
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Punchy"
except TypeError:
    pass
r.image_settings.file_format = "PNG"
sc.frame_start, sc.frame_end = 1, N
os.makedirs(OUT, exist_ok=True)
frames = [min(max(f, 1), N) for f in (ONLY or range(1, N + 1))]
for f in frames:
    sc.frame_set(f)
    r.filepath = os.path.join(OUT, f"{SHOT}_{f:04d}.png")
    bpy.ops.render.render(write_still=True)
print("ZADO3D_DONE", SHOT, len(frames))

"""Zado in 3D (suit + sunglasses), built from primitives, rendered headless in CI.

blender -b -P zado_scene.py -- <shot> <out_dir> [--frames a,b,c]
Shots (30 fps): eyes 56f, shadow 60f, hero 75f, home 150f, family 150f, najd 132f.
"""
import bpy, math, sys, os
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SHOT = argv[0] if argv else "hero"
OUT = argv[1] if len(argv) > 1 else "/tmp/zado3d"
def _frames(spec):   # "5,9" or "1-25"
    if "-" in spec:
        a, b = map(int, spec.split("-"))
        return list(range(a, b + 1))
    return [int(x) for x in spec.split(",")]


ONLY = _frames(argv[argv.index("--frames") + 1]) if "--frames" in argv else None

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


# ---------------------------------------------------------------- Mini Zado (chibi vinyl toy)
Z0, SX, SY, SZ = 1.12, 1.12, 1.0, 1.0   # egg centre and radii; the head IS the body; front faces -Y


def taper(z):            # egg: a little narrower toward the top (z in -1..1, local)
    return 1 - 0.12 * max(z, 0)


def surf_y(x, z):        # world-space front surface y at world (x, z)
    zl = (z - Z0) / SZ
    t = taper(zl)
    r = 1 - zl * zl - (x / (SX * t)) ** 2
    return -SY * t * math.sqrt(max(r, 0.0))


def egg(name, grow=1.0):
    o = sphere((0, 0, Z0), (1, 1, 1), seg=128)
    o.name = name
    for v in o.data.vertices:
        x, y, z = v.co
        t = taper(z)
        v.co = Vector((x * SX * t * grow, y * SY * t * grow, z * SZ * grow))
    return o


def shape(o, fn):        # bake scale into the mesh, then reshape vertices
    for v in o.data.vertices:
        v.co = Vector(fn(Vector((v.co.x * o.scale.x, v.co.y * o.scale.y, v.co.z * o.scale.z))))
    o.scale = (1, 1, 1)
    return o


MINT = mat("mint", "#7AE3B6", rough=0.28, sss=0.15, coat=0.7)
SUIT = mat("suit", "#141518", rough=0.55)
SHIRT = mat("shirt", "#F6F4EE", rough=0.5)
GLOSS = mat("gloss", "#050505", rough=0.08, coat=1.0)
LENS = mat("lens", "#06080a", rough=0.02, metal=0.3, coat=1.0)
GOLD = mat("gold", "#E2B04A", rough=0.18, metal=1.0)
LEAF = mat("leaf", "#62C44A", rough=0.3, sss=0.25, coat=0.5)
BLUSH = mat("blush", "#F59CA0", rough=0.5)
INK = mat("ink", "#1d3b2f", rough=0.4)


def outfit():
    """One smooth egg; suit (pinstripes + lapels), shirt and skin painted by masks on object coords."""
    m = bpy.data.materials.new("outfit")
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    N.clear()
    out = N.new("ShaderNodeOutputMaterial")

    def bsdf(src, color=None):
        n = N.new("ShaderNodeBsdfPrincipled")
        sb = src.node_tree.nodes["Principled BSDF"]
        for k in ("Base Color", "Roughness", "Metallic", "Subsurface Weight", "Subsurface Radius", "Subsurface Scale", "Coat Weight"):
            n.inputs[k].default_value = sb.inputs[k].default_value
        if color is not None:
            L.new(color, n.inputs["Base Color"])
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
    ax = op("ABSOLUTE", x)
    edge = op("MULTIPLY", op("ADD", zn, 0.78), 0.55)           # V edge: |x| = edge
    front = op("LESS_THAN", y, 0.0)
    vee = op("MULTIPLY", op("LESS_THAN", ax, edge), front)
    jacket = op("MULTIPLY", op("LESS_THAN", zn, -0.1), op("SUBTRACT", 1.0, vee), clamp=True)
    shirt = op("MULTIPLY", op("MULTIPLY", op("LESS_THAN", zn, -0.02), op("LESS_THAN", ax, op("ADD", edge, 0.1))), front)   # collar only in the V
    lapel = op("MULTIPLY", op("MULTIPLY", op("LESS_THAN", ax, op("ADD", edge, 0.16)), front), op("GREATER_THAN", zn, -0.62))
    # pinstripes: thin light lines every ~0.09 along x
    stripe = op("GREATER_THAN", op("SINE", op("MULTIPLY", x, 70.0)), 0.93)
    rgb = N.new("ShaderNodeMix")
    rgb.data_type = "RGBA"
    L.new(stripe, rgb.inputs["Factor"])
    rgb.inputs["A"].default_value = (*lin("#141518"), 1)
    rgb.inputs["B"].default_value = (*lin("#3a3d44"), 1)
    lap = N.new("ShaderNodeMix")
    lap.data_type = "RGBA"
    L.new(lapel, lap.inputs["Factor"])
    L.new(rgb.outputs["Result"], lap.inputs["A"])
    lap.inputs["B"].default_value = (*lin("#0b0b0d"), 1)
    suit = bsdf(SUIT, lap.outputs["Result"])
    L.new(op("ADD", op("MULTIPLY", lapel, 0.6), 0.0), suit.inputs["Coat Weight"])   # satin lapels
    mix1 = N.new("ShaderNodeMixShader")
    L.new(shirt, mix1.inputs[0])
    L.new(bsdf(MINT).outputs[0], mix1.inputs[1])
    L.new(bsdf(SHIRT).outputs[0], mix1.inputs[2])
    mix2 = N.new("ShaderNodeMixShader")
    L.new(jacket, mix2.inputs[0])
    L.new(mix1.outputs[0], mix2.inputs[1])
    L.new(suit.outputs[0], mix2.inputs[2])
    L.new(mix2.outputs[0], out.inputs[0])
    return m


parts = []
body = put(egg("body"), outfit(), sub=1)
parts.append(body)


def on_front(x, z, lift):
    return (x, surf_y(x, z) - lift, z)


# tie (short) + knot, buttons, pocket square, gold chain
TZ = Z0 - 0.42
tie = cube(on_front(0, TZ, 0.03), (0.07, 0.025, 0.22), bevel=0.03, rot=(math.radians(30), 0, 0))
shape(tie, lambda v: (v.x * (1 + 0.6 * max(0, -v.z) / 0.2), v.y, v.z))   # widens toward the tip
parts += [put(tie, GLOSS, smooth=False), put(sphere(on_front(0, Z0 - 0.16, 0.03), (0.07, 0.04, 0.055), seg=24), GLOSS)]
for bz in (Z0 - 0.66, Z0 - 0.8):
    parts.append(put(sphere(on_front(0, bz, 0.005), (0.04, 0.02, 0.04), seg=24), GLOSS))
ps = cube(on_front(0.5, Z0 - 0.3, 0.02), (0.09, 0.02, 0.035), bevel=0.01, rot=(math.radians(20), 0, math.radians(-25)))
parts.append(put(ps, SHIRT, smooth=False))
cu = bpy.data.curves.new("chain", "CURVE")
cu.dimensions, cu.bevel_depth = "3D", 0.012
sp = cu.splines.new("BEZIER")
sp.bezier_points.add(2)
for p, (x, z) in zip(sp.bezier_points, [(0.12, Z0 - 0.6), (0.38, Z0 - 0.74), (0.62, Z0 - 0.58)]):
    p.co = on_front(x, z, 0.02)
    p.handle_left_type = p.handle_right_type = "AUTO"
chain = bpy.data.objects.new("chain", cu)
sc.collection.objects.link(chain)
parts.append(put(chain, GOLD, smooth=False))

# oversized wayfarer shades: wider at the top, wrapped on the face
GZ = Z0 + 0.3
for sx in (-1, 1):
    x = sx * 0.43
    rot = (math.radians(-6), 0, sx * math.radians(20))
    way = lambda v: (v.x * (1 - 0.12 * max(0, -v.z) / 0.25) - sx * 0.03 * max(0, -v.z) / 0.25, v.y, v.z)
    rim = cube(on_front(x, GZ, 0.06), (0.4, 0.04, 0.26), bevel=0.12, rot=rot)
    parts.append(put(shape(rim, way), GLOSS, smooth=False))
    lens = cube(on_front(x, GZ, 0.085), (0.35, 0.03, 0.21), bevel=0.1, rot=rot)
    parts.append(put(shape(lens, way), LENS, smooth=False))
    stud = sphere(on_front(sx * 0.74, GZ + 0.15, 0.05), (0.025, 0.02, 0.025), seg=16)
    parts.append(put(stud, GOLD))
parts.append(put(cube(on_front(0, GZ + 0.1, 0.09), (0.08, 0.03, 0.03), bevel=0.015), GLOSS, smooth=False))

# brows peeking over the shades, blush, smile
for sx in (-1, 1):
    cu = bpy.data.curves.new("brow", "CURVE")
    cu.dimensions, cu.bevel_depth = "3D", 0.03
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(1)
    for p, (x, z) in zip(sp.bezier_points, [(sx * 0.22, GZ + 0.45), (sx * 0.5, GZ + 0.5)]):
        p.co = on_front(x, z, 0.0)
        p.handle_left_type = p.handle_right_type = "AUTO"
    brow = bpy.data.objects.new("brow", cu)
    sc.collection.objects.link(brow)
    parts.append(put(brow, INK, smooth=False))
    b = sphere(on_front(sx * 0.66, Z0 + 0.02, -0.02), (0.15, 0.05, 0.09), seg=24)
    b.rotation_euler.z = -sx * math.radians(32)
    parts.append(put(b, BLUSH))
cu = bpy.data.curves.new("smile", "CURVE")
cu.dimensions, cu.bevel_depth = "3D", 0.02
sp = cu.splines.new("BEZIER")
sp.bezier_points.add(2)
for p, (x, z) in zip(sp.bezier_points, [(-0.13, Z0 - 0.0), (0, Z0 - 0.06), (0.13, Z0 - 0.0)]):
    p.co = on_front(x, z, 0.008)
    p.handle_left_type = p.handle_right_type = "AUTO"
smile = bpy.data.objects.new("smile", cu)
sc.collection.objects.link(smile)
parts.append(put(smile, INK, smooth=False))

# sprout, slightly oversized
top = Z0 + SZ * taper(1)
bpy.ops.mesh.primitive_cylinder_add(radius=0.05, depth=0.3, location=(0, 0, top + 0.1))
parts.append(put(bpy.context.object, LEAF))
for sx in (-1, 1):
    leaf = sphere((sx * 0.3, 0, top + 0.3), (0.34, 0.07, 0.17), seg=48)
    shape(leaf, lambda v: (v.x, v.y + 0.25 * (v.x / 0.34) ** 2 * 0.2, v.z + 0.1 * abs(v.x)))  # cupped, tips up
    leaf.rotation_euler = (0, sx * math.radians(-22), 0)
    parts.append(put(leaf, LEAF))

# stubby sleeves + round hands, tiny legs + shiny shoes
for sx in (-1, 1):
    s = sphere((sx * 1.08, -0.05, Z0 - 0.42), (0.17, 0.17, 0.24), seg=32)
    s.rotation_euler.y = sx * math.radians(28)
    parts.append(put(s, SUIT))
    parts.append(put(sphere((sx * 1.2, -0.1, Z0 - 0.64), (0.14, 0.14, 0.14), seg=32), MINT))
    bpy.ops.mesh.primitive_cylinder_add(radius=0.16, depth=0.16, location=(sx * 0.36, 0, 0.17))
    parts.append(put(bpy.context.object, SUIT))
    shoe = sphere((sx * 0.37, -0.1, 0.08), (0.21, 0.3, 0.1), seg=32)
    parts.append(put(shoe, GLOSS))

root = bpy.data.objects.new("zado", None)
sc.collection.objects.link(root)
for p in parts:
    p.parent = root

GLB = os.environ.get("ZADO_GLB")   # image-to-3D model of Zado replaces the primitive build


def import_zado(parent, height=3.1, rot=0.0):
    before = set(sc.objects)
    bpy.ops.import_scene.gltf(filepath=GLB)
    objs = [o for o in sc.objects if o not in before]
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in objs if o.type == "MESH" for c in o.bound_box]
    lo = Vector((min(v.x for v in pts), min(v.y for v in pts), min(v.z for v in pts)))
    hi = Vector((max(v.x for v in pts), max(v.y for v in pts), max(v.z for v in pts)))
    k = height / (hi.z - lo.z)
    holder = bpy.data.objects.new("glb", None)
    sc.collection.objects.link(holder)
    for o in objs:
        if o.parent is None:
            o.parent = holder
    holder.scale = (k, k, k)
    holder.location = (-(lo.x + hi.x) / 2 * k, -(lo.y + hi.y) / 2 * k, -lo.z * k)
    holder.rotation_euler.z = math.radians(float(os.environ.get("GLB_ROT", "0")) + rot)
    holder.parent = parent
    return holder


if GLB:
    for p in parts:
        bpy.data.objects.remove(p, do_unlink=True)
    import_zado(root)
    GZ = 2.05   # shades height on the 3.1-tall model

NOIR = SHOT in ("eyes", "hero", "shadow")
BRAND_G, BRAND_GOLD = "#1B4332", "#C68216"

# ---------------------------------------------------------------- stage: red noir
sc.world = bpy.data.worlds.new("w")
sc.world.use_nodes = True
if NOIR:
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (*lin("#120202"), 1)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    put(bpy.context.object, mat("floor", "#1a0505", rough=0.22), smooth=False)
    if SHOT == "shadow":   # reference opener: matte wall close behind him to catch a giant shadow
        bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 2.6, 10), rotation=(math.radians(90), 0, 0))
        put(bpy.context.object, mat("back", "#8a120a", rough=0.8), smooth=False)
    else:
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


if NOIR:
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


if SHOT == "shadow":
    N = 60
    for o in [o for o in sc.objects if o.type == "LIGHT"]:
        o.data.energy *= 0.15
    sp = bpy.data.lights.new("shadowspot", "SPOT")
    sp.energy, sp.color, sp.spot_size, sp.shadow_soft_size = 9000, lin("#FFD2A8"), math.radians(130), 0.03
    spo = bpy.data.objects.new("shadowspot", sp)
    sc.collection.objects.link(spo)
    spo.location = (-1.0, -2.2, 0.6)
    look(spo, aim)
    aim.location = (0.75, 0, Z0 + 0.35)   # frame him left, leave the wall + shadow on the right
    cam_d.dof.focus_object, cam_d.dof.aperture_fstop = aim, 2.2
    key(cam_d, "lens", 1, 30)
    key(cam_d, "lens", N, 34)
    key(cam, "location", 1, (-1.6, -6.4, 1.1))
    key(cam, "location", N, (-1.2, -5.6, 1.25))
    key(root, "rotation_euler", 1, (0, 0, math.radians(-14)))
    key(root, "rotation_euler", N, (0, 0, math.radians(-6)))
elif SHOT == "home":   # digital home: a giant glowing-gold house draws itself around tiny Zado
    N = 150
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (*lin("#04100b"), 1)
    bpy.ops.mesh.primitive_plane_add(size=80)
    put(bpy.context.object, mat("floor", "#0b2419", rough=0.15), smooth=False)
    house = bpy.data.objects.new("house", None)
    sc.collection.objects.link(house)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 3))
    walls = bpy.context.object
    walls.scale = (9, 7, 6)
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1, depth=1, location=(0, 0, 8.5), rotation=(0, 0, math.radians(45)))
    roof = bpy.context.object
    roof.scale = (7.2, 5.6, 5)
    gold = mat("neon", BRAND_GOLD, emit="#E8960F", strength=5)
    for o in (walls, roof):
        w = o.modifiers.new("w", "WIREFRAME")
        w.thickness, w.use_even_offset = 0.012, True
        put(o, gold, smooth=False)
        o.parent = house
    # floating app cards orbiting him (lists, budget, chores)
    cards = bpy.data.objects.new("cards", None)
    sc.collection.objects.link(cards)
    cards.location = (0, 0, 1.6)
    for i, c in enumerate(("#2D6A4F", "#C68216", "#D95726", "#2D6A4F", "#C68216", "#D95726")):
        a = i / 6 * math.tau
        cd = cube((2.6 * math.cos(a), 2.6 * math.sin(a), 0.25 * math.sin(3 * a)), (0.42, 0.03, 0.6), bevel=0.06, rot=(0, 0, a + math.pi / 2))
        put(cd, mat(f"card{i}", c, rough=0.3, emit=c, strength=1.5), smooth=False)
        cd.parent = cards
    key(cards, "rotation_euler", 1, (0, 0, 0))
    key(cards, "rotation_euler", N, (0, 0, math.radians(120)))
    key(house, "scale", 1, (1, 1, 0.001))
    key(house, "scale", 55, (1, 1, 1))
    area("key", (-3, -4, 5), 700, "#FFE9D6", 3)
    area("rim", (3, 3, 3), 1500, "#FFB43A", 2)
    aim.location = (0, 0, 1.6)
    cam_d.dof.focus_object, cam_d.dof.aperture_fstop = aim, 2.8
    key(cam, "location", 1, (1.2, -5.5, 1.2))
    key(cam, "location", N, (5, -17, 9))   # crane out: he gets tiny inside the house
    key(cam_d, "lens", 1, 35)
    key(cam_d, "lens", N, 28)
elif SHOT == "family":   # the household: four Zados, warm home light, slow dolly
    N = 150
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (*lin("#0d0a06"), 1)
    bpy.ops.mesh.primitive_plane_add(size=80)
    put(bpy.context.object, mat("floor", "#2a1a0c", rough=0.35), smooth=False)
    bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 5, 0), rotation=(math.radians(90), 0, 0))
    put(bpy.context.object, mat("wall", BRAND_G, rough=0.9), smooth=False)
    if GLB:
        for x, h, r in ((-2.3, 3.4, 20), (2.3, 3.0, -20), (-0.8, 1.9, 8), (0.8, 1.6, -8)):
            e = bpy.data.objects.new("member", None)
            sc.collection.objects.link(e)
            e.location = (x, 0.6 if abs(x) > 2 else -0.6, 0)
            import_zado(e, height=h, rot=r)
        root.location = (0, 50, 0)   # the hero Zado steps aside; the family takes the stage
    lamp = bpy.data.lights.new("lamp", "POINT")
    lamp.energy, lamp.color, lamp.shadow_soft_size = 1800, lin("#FFB45E"), 0.3
    lo = bpy.data.objects.new("lamp", lamp)
    sc.collection.objects.link(lo)
    lo.location = (0, -1.5, 4.5)
    area("rim", (0, 4, 4), 1200, "#FFC27A", 4)
    area("fill", (-4, -6, 2), 150, "#BFE6D3", 4)
    aim.location = (0, 0, 1.4)
    cam_d.dof.focus_object, cam_d.dof.aperture_fstop = aim, 2.0
    cam_d.lens = 26
    key(cam, "location", 1, (-3.0, -10.5, 1.6))
    key(cam, "location", N, (3.0, -9.5, 2.2))
elif SHOT == "najd":   # tiny Zado on a dune at golden hour, a mud-brick Najdi house far away
    N = 132
    bg = sc.world.node_tree.nodes["Background"]
    sky = sc.world.node_tree.nodes.new("ShaderNodeTexSky")
    sky.sky_type, sky.sun_elevation, sky.sun_rotation, sky.altitude = "NISHITA", math.radians(6), math.radians(200), 200
    sc.world.node_tree.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.35
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=300, y_subdivisions=300, size=160)
    dune = bpy.context.object
    tx = bpy.data.textures.new("dunes", "CLOUDS")
    tx.noise_scale, tx.noise_depth = 22, 0   # broad smooth swells, not bumpy noise
    d = dune.modifiers.new("d", "DISPLACE")
    d.texture, d.strength, d.mid_level = tx, 9, 0.6
    put(dune, mat("sand", "#D9A066", rough=0.9), smooth=True)
    bpy.context.view_layer.update()
    # stand him on the dune surface under the origin
    dg = bpy.context.evaluated_depsgraph_get()
    hit = dune.evaluated_get(dg).ray_cast(Vector((0, 0, 50)), Vector((0, 0, -1)))
    gz = hit[1].z if hit[0] else 0
    root.location = (0, 0, gz)
    sand = mat("mud", "#A9744A", rough=0.95)
    for i, (x, y, w, h) in enumerate(((-14, 40, 6, 5), (-9, 42, 4, 7), (-18, 44, 5, 4))):
        o = cube((x, y, gz + h / 2 - 1), (w / 2, 2, h / 2), bevel=0.05)
        put(o, sand, smooth=False)
        for k in range(int(w)):   # crenellations
            put(cube((x - w / 2 + 0.5 + k, y - 2, gz + h - 1 + 0.35), (0.25, 0.25, 0.35)), sand, smooth=False)
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy, sun.color, sun.angle = 4, lin("#FFB070"), math.radians(1.5)
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(84), 0, math.radians(200))
    aim.location = (0, 0, gz + 1.5)
    cam_d.dof.focus_object, cam_d.dof.aperture_fstop = aim, 4
    key(cam, "location", 1, (2.5, -6, gz + 1.6))
    key(cam, "location", N, (12, -40, gz + 18))   # drone pull-back: tiny in a huge desert
    key(cam_d, "lens", 1, 35)
    key(cam_d, "lens", N, 30)
elif SHOT == "eyes":
    N = 56
    fy = -0.6 if GLB else surf_y(0, GZ)
    aim.location = (0, fy, GZ)
    cam_d.dof.focus_object, cam_d.dof.aperture_fstop = aim, 1.8
    key(cam, "location", 1, (0.5, fy - 3.4, GZ + 0.1))
    key(cam, "location", N, (0.1, fy - 2.2, GZ))
    key(cam_d, "lens", 1, 55)
    key(cam_d, "lens", N, 70)
    key(root, "rotation_euler", 1, (0, 0, math.radians(-6)))
    key(root, "rotation_euler", N, (0, 0, math.radians(2)))
else:  # hero
    N = 75
    aim.location = (0, 0, Z0 - 0.1)
    cam_d.dof.focus_object, cam_d.dof.aperture_fstop = aim, 1.6
    cam_d.lens = 40
    for f, a in ((1, -40), (N, 18)):
        rr = 6.0
        key(cam, "location", f, (rr * math.sin(math.radians(a)), -rr * math.cos(math.radians(a)), 0.9))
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

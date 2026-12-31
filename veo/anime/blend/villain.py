"""The black armoured villain with the silver knot head, built from drawn-light solids. pose_villain() sets one drawing of him; front is -Y, 3.3 m tall."""
from world import *
suit = cel("suit", "#07080e", "#141722", "#2c3144", "#8ea6cf", hi=.58, lo=.12, lit=.3); plate = cel("plate", "#0d0f18", "#232838", "#4c5570", "#b4c8e8", hi=.5, lo=.05, lit=.4); silver = cel("silver", "#363d4e", "#7c879d", "#c3cddf", "#f4f8ff", hi=.45, lo=-.05, lit=.16); cloth = cel("cloth", "#08070e", "#171425", "#2a2440", "#6f7fb0", hi=.7, lo=.1, lit=.3)
core, N, L, S = mat("core"); L(N("Emission", Color=lin("#f6fbff"), Strength=2.2).outputs[0], S); dark, N, L, S = mat("darkball"); L(N("Emission", Color=lin("#05060a")).outputs[0], S)
V = []   # (object, bone): bone None = trunk
def loft(name, rows, m, n=22, line=.014):   # rows of centre x, y, height, half width, half depth
    v = [(x + rx * math.cos(a), y + ry * math.sin(a), z) for x, y, z, rx, ry in rows for a in (2 * math.pi * i / n for i in range(n))]; k = len(rows); f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k - 1) for i in range(n)] + [tuple(range(n - 1, -1, -1)), tuple(range((k - 1) * n, k * n))]
    o = fixn(smooth(obj(name, v, f, m))); o.rotation_mode = "QUATERNION"; return inked(o, line)
def egg(name, p, r, m, rot=(0, 0, 0), line=.011):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=22, ring_count=14, radius=1); o = bpy.context.object; o.name = name; o.data.transform(Matrix.LocRotScale(Vector(p), __import__("mathutils").Euler(rot), Vector(r))); o.data.materials.append(m); o.rotation_mode = "QUATERNION"; return inked(smooth(o), line) if line else smooth(o)
def add(o, bone=None): V.append((o, bone)); return o
def blade(name, r, a0, m, turn=2.9, wide=.23, back=0, k=20, n=8):   # one curved blade of the knot, sharp at both ends, domed towards -Y
    v = []
    for j in range(k + 1):
        t = j / k; a = a0 + turn * t; q = r * (.2 + .82 * math.sin(math.pi * min(1, t * .8 + .06)) ** .9); p = Vector((math.cos(a) * q, back + .22 * q * q / r - .2 * r * math.cos(math.pi * 1.5 * t), math.sin(a) * q)); w = wide * r * math.sin(math.pi * (.03 + .94 * t)) ** .6; side = Vector((math.cos(a), .35, math.sin(a))).normalized(); up = Vector((-.35 * math.cos(a), 1, -.35 * math.sin(a))).normalized()
        v += [p + side * math.cos(b) * w + up * math.sin(b) * w * .5 for b in (2 * math.pi * i / n for i in range(n))]
    f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k) for i in range(n)] + [tuple(range(n - 1, -1, -1)), tuple(range(k * n, k * n + n))]
    o = fixn(smooth(obj(name, v, f, m))); o.rotation_mode = "QUATERNION"; return inked(o, .009 if r > .25 else .007)
def knot(name, r, count, bone, spin=0): return [add(blade(f"{name}{i}", r, 2 * math.pi * i / count + spin, silver), bone) for i in range(count)]

def link(name, half=.075, r=.058, t=.021, m=silver, n=20, k=8):   # one stadium-shaped chain link standing along Z
    v = []
    for i in range(n):
        a = 2 * math.pi * i / n; c = Vector((math.cos(a) * r, 0, math.sin(a) * r + (half if math.sin(a) > 1e-6 else -half if math.sin(a) < -1e-6 else 0))); d = Vector((math.cos(a), 0, math.sin(a))); v += [c + d * math.cos(b) * t + Vector((0, 1, 0)) * math.sin(b) * t for b in (2 * math.pi * j / k for j in range(k))]
    o = fixn(smooth(obj(name, v, [(i * k + j, ((i + 1) % n) * k + j, ((i + 1) % n) * k + (j + 1) % k, i * k + (j + 1) % k) for i in range(n) for j in range(k)], m))); o.rotation_mode = "QUATERNION"; return inked(o, .009)

# trunk
add(loft("trunk", [(0, .01, 1.5, .1, .09), (0, .01, 1.56, .21, .15), (0, 0, 1.72, .205, .145), (0, 0, 1.9, .195, .135), (0, 0, 2.1, .25, .16), (0, .01, 2.32, .34, .195), (0, .02, 2.5, .375, .195), (0, .03, 2.62, .3, .16), (0, .03, 2.7, .14, .11), (0, .02, 2.86, .085, .085), (0, .01, 2.95, .07, .07)], suit))
for s in (-1, 1):
    add(egg(f"pec{s}", (s * .165, -.125, 2.4), (.175, .085, .13), plate, (.18, 0, s * -.28)))
    for i in range(4): add(egg(f"ab{s}{i}", (s * .068, -.128 + .012 * abs(i - 1), 1.76 + .115 * i), (.066, .04, .053), plate, (0, 0, s * -.2), .008))
    for i in range(3): add(egg(f"rib{s}{i}", (s * (.2 + .025 * i), -.075, 1.86 + .13 * i), (.05, .1, .05), plate, (0, s * .5, s * -.7), .008))
    add(egg(f"trap{s}", (s * .2, .05, 2.64), (.16, .1, .07), plate, (0, s * .45, 0)))
add(loft("belt", [(0, .0, 1.56, .225, .165), (0, 0, 1.6, .235, .175), (0, 0, 1.67, .222, .162)], silver, line=.01)); [add(x) for x in (egg("buckle", (0, -.185, 1.615), (.07, .03, .055), silver, line=.008),)]
# head: knot round a white light
knot("kn", .44, 5, "head"); add(egg("skull", (0, .16, 0), (.2, .14, .2), dark, line=0), "head"); add(egg("eye", (0, -.06, 0), (.085, .06, .085), core, line=0), "head")
# limbs: every piece runs along +Z from its joint
UA, FA, TH, SH = .62, .6, .8, .82
for i in (0, 1):
    add(loft(f"ua{i}", [(0, 0, -.06, .06, .06), (0, 0, 0, .115, .115), (0, 0, .18, .135, .13), (0, 0, .44, .1, .1), (0, 0, UA, .085, .085)], suit), f"ua{i}"); add(egg(f"bi{i}", (0, -.05, .24), (.105, .1, .17), plate, line=.008), f"ua{i}"); knot(f"sk{i}", .25, 5, f"sh{i}", .4)
    add(loft(f"fa{i}", [(0, 0, -.05, .06, .06), (0, 0, 0, .088, .088), (0, 0, .15, .112, .105), (0, 0, .42, .083, .08), (0, 0, FA, .06, .058)], suit), f"fa{i}"); add(loft(f"br{i}", [(0, 0, .1, .1, .1), (0, 0, .13, .13, .125), (0, 0, .3, .118, .112), (0, 0, .5, .09, .086), (0, 0, .53, .07, .07)], plate, line=.012), f"fa{i}"); add(egg(f"fin{i}", (0, .13, .14), (.03, .07, .2), silver, (.35, 0, 0), .008), f"fa{i}")
    o = hands["fist", i].copy(); o.data = o.data.copy(); o.data.materials.clear(); [o.data.materials.append(x) for x in (plate, INK)]; o.parent = None; o.name = f"vfist{i}"; o.scale = (.86,) * 3; col.objects.link(o); add(o, f"hand{i}")
    add(loft(f"th{i}", [(0, 0, -.08, .09, .09), (0, 0, 0, .155, .15), (0, 0, .22, .168, .165), (0, 0, .6, .12, .12), (0, 0, TH, .1, .1)], suit), f"th{i}"); add(egg(f"thp{i}", (0, -.07, .34), (.12, .11, .26), plate), f"th{i}"); add(egg(f"knee{i}", (0, -.075, .0), (.095, .07, .12), silver, line=.009), f"sn{i}")
    add(loft(f"sn{i}", [(0, 0, -.06, .07, .07), (0, 0, 0, .1, .1), (0, .02, .22, .125, .13), (0, 0, .6, .08, .08), (0, 0, SH, .07, .07)], suit), f"sn{i}"); add(loft(f"gr{i}", [(0, -.02, .1, .08, .08), (0, -.02, .15, .125, .125), (0, -.01, .4, .118, .118), (0, 0, .7, .092, .095), (0, 0, .76, .07, .07)], plate, line=.012), f"sn{i}")
    add(egg(f"boot{i}", (0, -.1, -.0), (.095, .2, .085), plate), f"ft{i}")
# coat tails: two long sheets from the belt, silver along the edge
CU, CV = 9, 12; cf = [(j * (CU + 1) + i, j * (CU + 1) + i + 1, (j + 1) * (CU + 1) + i + 1, (j + 1) * (CU + 1) + i) for j in range(CV) for i in range(CU)]
def coatverts(s, q, blow):
    v = []
    for j in range(CV + 1):
        d = j / CV
        for i in range(CU + 1):
            u = i / CU; a = math.radians(-22 + 118 * u); r = .23 + .36 * d + .05 * d * math.sin(u * 9 + q * .3); fl = d * d; w = math.sin(q * .42 - d * 4 + u * 3 + s) * .1 * fl; long = 1.42 - .35 * abs(u - .15)
            v.append((s * math.cos(a) * r + s * w * .6, math.sin(a) * r * .9 + w + .22 * fl - 1.25 * blow * fl, 1.64 - long * d * (1 - .3 * blow * d) + .5 * blow * fl))
    return v
coats = []
for s in (-1, 1):
    o = smooth(obj(f"coat{s}", coatverts(s, 1, 0), cf, cloth)); o.data.materials.append(silver); o.rotation_mode = "QUATERNION"; k = o.modifiers.new("thick", "SOLIDIFY"); k.thickness = .018; inked(o, .012)
    for n, p in enumerate(o.data.polygons): p.material_index = 1 if n % CU == 0 else 0
    coats.append((s, add(o)))
BONE = {}
def along(a, b, front):   # z runs from a to b, -y looks to the front
    z = (b - a).normalized(); y = -(front - z * front.dot(z)).normalized(); x = y.cross(z); return Matrix.Translation(a) @ Matrix((x, y, z)).transposed().to_4x4()
def bend(a, c, l1, l2, pole):
    d = c - a; n = max(.2, min(d.length, (l1 + l2) * .998)); d.normalize(); x = (l1 * l1 - l2 * l2 + n * n) / (2 * n); p = (pole - d * pole.dot(d)).normalized(); return a + d * x + p * math.sqrt(max(0, l1 * l1 - x * x)), a + d * n
def fist_at(i): return BONE[f"hand{i}"].translation.copy()
def pose_villain(q, at, turn, back, grip, free, feet, nod, blow):
    """grip is the left-hand target in the world, free the right-hand target in his own space, feet two spots on the floor around him"""
    Rz = Matrix.Rotation(math.radians(turn), 4, "Z"); T = Matrix.Translation(at) @ Rz; low = Matrix.Translation((0, 0, -.1)); hip = Matrix.Translation((0, 0, 1.6)); M = T @ low @ hip @ Matrix.Rotation(math.radians(-back), 4, "X") @ hip.inverted() @ Matrix.Translation((0, 0, .012 * math.sin(q * .3))); f3 = lambda v: (M.to_3x3() @ Vector(v)).normalized(); BONE[None] = M
    BONE["head"] = M @ Matrix.Translation((0, -.05, 3.2)) @ Matrix.Rotation(.35, 4, "Z") @ Matrix.Rotation(math.radians(-nod), 4, "X") @ Matrix.Rotation(q * .02, 4, "Y")
    for i, s in enumerate((-1, 1)):
        a = M @ Vector((s * .42, .02, 2.5)); tgt = Vector(grip) if i == 0 else M @ Vector(free); e, h = bend(a, tgt, UA, FA, f3((s * .8, .5, -.5))); fr = f3((s * .3, -1, 0)); BONE[f"ua{i}"] = along(a, e, fr); BONE[f"fa{i}"] = along(e, h, fr); BONE[f"hand{i}"] = Matrix.Translation(h + (h - e).normalized() * .1) @ (h - e).to_track_quat("-Y", "Z").to_matrix().to_4x4() @ Matrix.Scale(.86, 4)
        BONE[f"sh{i}"] = M @ Matrix.Translation((s * .47, -.03, 2.62)) @ Matrix.Rotation(s * .75, 4, "Z") @ Matrix.Rotation(-.35, 4, "X")
        a = M @ Vector((s * .15, 0, 1.52)); ft = T @ Vector((s * .02 + feet[i][0], feet[i][1], feet[i][2] if len(feet[i]) > 2 else .1)); k, h = bend(a, ft, TH, SH, (Rz.to_3x3() @ Vector((s * .35, -1, .1)))); fr = Rz.to_3x3() @ Vector((s * .3, -1, 0)); BONE[f"th{i}"] = along(a, k, fr); BONE[f"sn{i}"] = along(k, h, fr); BONE[f"ft{i}"] = Matrix.Translation(h) @ Rz @ Matrix.Rotation(s * .35, 4, "Z") @ Matrix.Rotation(-.5 * blow, 4, "X")
    for s, o in coats: reshape(o, coatverts(s, q, blow))
    for o, b in V: o.matrix_basis = BONE[b]

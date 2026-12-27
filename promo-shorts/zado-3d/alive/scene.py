"""«كلها مرتّبة»: one stage, three shots, Zado acts. blender -b -P scene.py -- OUT --frames 1-20|5,60 [--pct 50] [--samples 24]"""
import bpy, math, os, sys, json, random
bpy.ops.wm.read_factory_settings(use_empty=True)
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from mathutils import Vector, Matrix, Euler, noise
import rig
from rig import lin, mat, mesh, grid, solid, ell, tube, pivot, attach, smooth, P

A = sys.argv[sys.argv.index("--") + 1:]
opt = lambda k, d: A[A.index(k) + 1] if k in A else d
OUT, spec = A[0], opt("--frames", "1")
sc = bpy.context.scene
FPS = sc.render.fps = 30
V = json.load(open(os.path.join(HERE, "voice.json")))   # {"a1": [mouth opening per frame at 60 fps], "a2": [...]}
L1, L2 = len(V["a1"]) // 2, len(V["a2"]) // 2

# ---------------------------------------------------------------- timeline (frames)
LAND = 13
LIFT = 66                    # hand starts for the shades
TALK1 = 88
SNAP = TALK1 + L1 + 14       # arm throws up, every bill obeys
CUT_B, CUT_C = 44, SNAP + 3
STACK = SNAP + 26            # last bill lands on the palm
TALK2 = SNAP + 14
DROP = TALK2 + L2 + 3        # shades fall back on
END = DROP + 40
CUT_D = DROP + 3              # the shades land on the cut
if "--info" in A:
    print("TIMELINE", json.dumps(dict(LAND=LAND, LIFT=LIFT, TALK1=TALK1, SNAP=SNAP, CUT_B=CUT_B, CUT_C=CUT_C, CUT_D=CUT_D, STACK=STACK, TALK2=TALK2, DROP=DROP, END=END, L1=L1, L2=L2)))

# ---------------------------------------------------------------- stage: emerald hall, a glowing home doorway, black marble with gold veins
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
bg = sc.world.node_tree.nodes["Background"]; bg.inputs[0].default_value = (*lin("#06241A"), 1); bg.inputs[1].default_value = 0.22


def marble():
    m = mat("marble", "#050807", 0.09, coat=0.6)
    nt = m.node_tree; N, L = nt.nodes, nt.links; b = N["Principled BSDF"]
    co = N.new("ShaderNodeTexCoord"); ns = N.new("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = 0.55; ns.inputs["Detail"].default_value = 7; ns.inputs["Distortion"].default_value = 1.6
    L.new(co.outputs["Object"], ns.inputs["Vector"])
    d = N.new("ShaderNodeMath"); d.operation = "SUBTRACT"; d.inputs[1].default_value = 0.5; L.new(ns.outputs["Fac"], d.inputs[0])
    a = N.new("ShaderNodeMath"); a.operation = "ABSOLUTE"; L.new(d.outputs[0], a.inputs[0])
    r = N.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color = (*lin("#C98A24"), 1); r.color_ramp.elements[1].position = 0.007; r.color_ramp.elements[1].color = (*lin("#07100C"), 1)
    L.new(a.outputs[0], r.inputs[0]); L.new(r.outputs[0], b.inputs["Base Color"])
    rr = N.new("ShaderNodeTexNoise"); rr.inputs["Scale"].default_value = 2.2; mp = N.new("ShaderNodeMapRange"); mp.inputs[3].default_value, mp.inputs[4].default_value = 0.05, 0.2
    L.new(rr.outputs["Fac"], mp.inputs[0]); L.new(mp.outputs[0], b.inputs["Roughness"])
    return m


mesh("floor", [(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [(0, 1, 2, 3)], marble())
WALL = 5.2
wallm = mat("wall", "#0E5A40", 0.42, coat=0.25)
grid("wall", lambda u, v: Vector((-16 + 32 * u, WALL - 0.075 * abs(math.sin(math.pi * 64 * u)), 15 * v)), 1025, 2, wallm)
solid(mesh("skirt", [(-16, WALL - 0.2, 0), (16, WALL - 0.2, 0), (16, WALL - 0.2, 0.28), (-16, WALL - 0.2, 0.28)], [(0, 1, 2, 3)], mat("skirt", "#07140F", 0.2, coat=0.6)), 0.1)


def glow(name, c1, c2, k, z0, z1):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N, L = nt.nodes, nt.links; N.clear()
    o, e = N.new("ShaderNodeOutputMaterial"), N.new("ShaderNodeEmission"); e.inputs[1].default_value = k
    g = N.new("ShaderNodeNewGeometry"); x = N.new("ShaderNodeSeparateXYZ"); mr = N.new("ShaderNodeMapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = z0, z1
    r = N.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color, r.color_ramp.elements[1].color = (*lin(c1), 1), (*lin(c2), 1)
    for a, b in ((g.outputs["Position"], x.inputs[0]), (x.outputs[2], mr.inputs[0]), (mr.outputs[0], r.inputs[0]), (r.outputs[0], e.inputs[0]), (e.outputs[0], o.inputs[0])):
        L.new(a, b)
    return m


DX = 0.55   # doorway sits a little right of centre
def arch(w, h, y, m, name, x0=DX):
    pts = [(x0 - w, y, 0), (x0 + w, y, 0)] + [(x0 + w * math.cos(math.pi * i / 48), y, h - w + w * math.sin(math.pi * i / 48)) for i in range(49)]
    return mesh(name, pts, [tuple(range(len(pts)))], m, False)


for i, (w, h, k) in enumerate(((1.95, 5.5, 0.32), (1.55, 5.0, 0.62), (1.15, 4.5, 1.25))):   # stepped light, deeper and warmer outwards
    arch(w, h, WALL - 0.16 - 0.02 * i, glow(f"door{i}", ("#C9780F", "#E8960F", "#FFB52E")[i], ("#9C5408", "#D97F0A", "#FFA31E")[i], k, 0, h), "door")
tube("frame", [(DX - 2.05, WALL - 0.2, 0), (DX - 2.05, WALL - 0.2, 2.0)] + [(DX - 2.05 * math.cos(math.pi * i / 12), WALL - 0.2, 3.5 + 2.05 * math.sin(math.pi * i / 12)) for i in range(13)] + [(DX + 2.05, WALL - 0.2, 2.0), (DX + 2.05, WALL - 0.2, 0)], [1] * 17, mat("brass", "#B9802B", 0.25, metal=1), 0.085)
tri = glow("tri", "#FF9A2A", "#FF9A2A", 1.8, 0, 1)   # Najdi triangle openings
for row, (z, n, s) in enumerate(((6.7, 23, 0.21), (7.35, 24, 0.21), (8.0, 23, 0.21))):
    for i in range(n):
        x = (i - (n - 1) / 2) * 0.78 + DX
        mesh("tri", [(x - s, WALL - 0.12, z), (x + s, WALL - 0.12, z), (x, WALL - 0.12, z + s * 1.75)], [(0, 1, 2)], tri, False)
for r, k, w in ((2.35, 6, 0.022), (2.62, 2, 0.008)):   # light ring on the floor
    tube("ring", [(r * math.cos(math.tau * i / 24), r * math.sin(math.tau * i / 24), 0.02) for i in range(24)], [1] * 24, glow(f"ring{r}", "#7DFFD0", "#7DFFD0", k, 0, 1), w, True, 3)


def area(name, loc, aim, e, c, size, spread=180):
    d = bpy.data.lights.new(name, "AREA"); d.energy, d.color, d.size, d.spread = e, lin(c), size, math.radians(spread)
    o = bpy.data.objects.new(name, d); sc.collection.objects.link(o); o.location = loc
    o.rotation_euler = (Vector(aim) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


area("key", (-3.6, -4.6, 5.0), (0, 0, 1.7), 640, "#FFF0DE", 1.7)
area("fill", (4.5, -5.0, 2.2), (0, 0, 1.5), 90, "#8FE8D0", 3.5)
rims = [area("rimL", (-3.2, 2.8, 3.6), (0, 0, 1.9), 800, "#3BFFC0", 1.4), area("rimR", (3.0, 2.8, 3.8), (0, 0, 1.9), 1000, "#FF9A35", 1.4)]
area("wash", (-7, 1.5, 0.4), (-6, WALL, 6), 420, "#19C98C", 3)
area("wash2", (8, 1.5, 0.4), (7, WALL, 6), 420, "#0FA8A0", 3)
# hanging lamp with a visible cone
LX = Vector((-1.75, 2.2, 6.3))
ell("bulb", LX, (0.17, 0.17, 0.17), glow("bulb", "#FFC865", "#FFC865", 16, 0, 1))
ell("core", LX + Vector((0, -0.19, 0)), (0.03, 0.03, 0.03), glow("core", "#FFF1D0", "#FFF1D0", 900, 0, 1), seg=16)
tube("cord", [LX, LX + Vector((0, 0, 8))], (1, 1), mat("cord", "#050505"), 0.018)
grid("hood", lambda u, v: LX + Vector(((0.10 + 0.32 * v) * math.cos(math.tau * u), (0.10 + 0.32 * v) * math.sin(math.tau * u), 0.34 - 0.34 * v)), 48, 6, mat("hood", "#0B0B0B", 0.3, coat=0.7), True)
bm = bpy.data.materials.new("beam"); bm.use_nodes = True
nt = bm.node_tree; N, L = nt.nodes, nt.links; N.clear()
o_, tr, em, ad = N.new("ShaderNodeOutputMaterial"), N.new("ShaderNodeBsdfTransparent"), N.new("ShaderNodeEmission"), N.new("ShaderNodeAddShader")
em.inputs[0].default_value = (*lin("#FFC56B"), 1)
g, x = N.new("ShaderNodeNewGeometry"), N.new("ShaderNodeSeparateXYZ"); mr = N.new("ShaderNodeMapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = 2.0, 6.3
pw = N.new("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = 2.4
lw = N.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value = 0.35; inv = N.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1
m1, m2 = N.new("ShaderNodeMath"), N.new("ShaderNodeMath"); m1.operation = m2.operation = "MULTIPLY"; m2.inputs[1].default_value = 0.12
for a, b in ((g.outputs["Position"], x.inputs[0]), (x.outputs[2], mr.inputs[0]), (mr.outputs[0], pw.inputs[0]), (lw.outputs["Facing"], inv.inputs[1]), (pw.outputs[0], m1.inputs[0]), (inv.outputs[0], m1.inputs[1]),
             (m1.outputs[0], m2.inputs[0]), (m2.outputs[0], em.inputs[1]), (tr.outputs[0], ad.inputs[0]), (em.outputs[0], ad.inputs[1]), (ad.outputs[0], o_.inputs[0])):
    L.new(a, b)
beam = grid("beam", lambda u, v: LX + Vector(((0.3 + 2.0 * v) * math.cos(math.tau * u), (0.3 + 2.0 * v) * math.sin(math.tau * u), -4.4 * v)), 64, 24, bm, True)
beam.visible_shadow = beam.visible_diffuse = beam.visible_glossy = False
sp = bpy.data.lights.new("lamp", "SPOT"); sp.energy, sp.color, sp.spot_size, sp.shadow_soft_size = 700, lin("#FFC46A"), math.radians(56), 0.12
so = bpy.data.objects.new("lamp", sp); sc.collection.objects.link(so); so.location = LX - Vector((0, 0, 0.2))

# ---------------------------------------------------------------- easing and small tools
def tr_(f, a, b):   # 0..1 smooth ramp
    return smooth((f - a) / (b - a))


def back(f, a, b, o=1.7):   # ramp with overshoot
    t = min(max((f - a) / (b - a), 0), 1) - 1
    return 1 + (o + 1) * t ** 3 + o * t * t


def ring_(f, a, amp, freq, damp):   # damped spring after an impact at a
    t = (f - a) / FPS
    return amp * math.exp(-damp * t) * math.cos(freq * t) if t >= 0 else 0.0


mix = lambda a, b, t: a + (b - a) * t
bump = lambda f, c, w: math.exp(-((f - c) / w) ** 2)


def voice(f):
    for start, arr in ((TALK1, V["a1"]), (TALK2, V["a2"])):
        i = int((f - start) * 2)
        if 0 <= i < len(arr):
            return max(arr[i:i + 2]), i
    return 0.0, 0


def look_point(t):
    return math.sin(t)


def act(f):
    """The whole performance, as numbers for frame f."""
    p = {}
    # fall, impact, settle
    if f < LAND:
        t = (LAND - f) / FPS
        p["z"] = 16 * t * t + 1.2 * t
        p["squash"] = -0.16 * smooth(p["z"] / 1.2)
    else:
        p["squash"] = ring_(f, LAND, 0.30, 15, 6.5)
    p["squash"] = p.get("squash", 0) + 0.012 * math.sin(f / 30 * 2.6)       # breath
    air = 1 - tr_(f, LAND - 1, LAND + 7)
    # B: hears the bills, glances left then right
    gl = -tr_(f, 43, 48) + 2 * tr_(f, 55, 61) - tr_(f, LIFT + 3, LIFT + 11)
    look, tilt, nod = 0.36 * gl, 0.05 * gl, 0.04 * abs(gl)
    eye = -tr_(f, 41, 44) + 2 * tr_(f, 53, 56) - tr_(f, LIFT, LIFT + 5)
    # anticipation and shades up
    ant = bump(f, LIFT + 11, 4)
    up = back(f, LIFT + 13, LIFT + 21, 1.5) * (1 - tr_(f, DROP, DROP + 4)) if f > LIFT + 13 else 0
    if f <= LIFT + 21:
        up -= 0.44 * tr_(f, 37, 42) * (1 - tr_(f, LIFT + 13, LIFT + 17))   # they slip down the nose so he can peek over them
    if f > DROP + 4:
        up = 0.10 * max(0, math.sin((f - DROP - 4) / 5 * math.pi)) * (f < DROP + 9)   # one small bounce on the nose
    nod += 0.13 * ant - 0.10 * bump(f, LIFT + 19, 5) + 0.10 * bump(f, DROP + 5, 3)
    # line 1: a question, so he leans in and tips his head
    v, i = voice(f + 1)   # lips lead the sound by a frame
    t1 = tr_(f, TALK1 - 5, TALK1 + 4) * (1 - tr_(f, SNAP - 9, SNAP - 2))
    lean = 0.10 * t1; tilt += 0.10 * t1
    # snap: coil down, then throw the arm up
    coil = bump(f, SNAP - 4, 3.5)
    p["squash"] += 0.13 * coil - 0.10 * bump(f, SNAP + 3, 3) + ring_(f, SNAP + 6, 0.05, 17, 6)
    t2 = tr_(f, SNAP, SNAP + 8)
    lean -= 0.05 * t2; tilt -= 0.09 * t2
    look += 0.16 * t2 * (1 - tr_(f, TALK2 + 4, TALK2 + 11))
    # weight of the pile arriving
    heavy = ring_(f, STACK - 2, 0.09, 14, 5) if f >= STACK - 2 else 0
    final = tr_(f, DROP, DROP + 6)
    tilt -= 0.05 * final
    p.update(lean=lean + 0.05 * v * t1, sway=0.03 * math.sin(f / 22) * (f > 40) + 0.05 * t2 + 0.03 * gl, look=look, tilt=tilt, nod=nod - 0.05 * v, up=up)
    # eyes
    p["gx"] = 1.0 * eye + 0.9 * bump(f, SNAP + 8, 6)
    p["gz"] = 0.5 * bump(f, SNAP + 6, 8)
    p["lid"] = 0.10 + 0.22 * t1 * 0.6 + 0.30 * tr_(f, TALK2, TALK2 + 6)
    p["low"] = 0.16 * tr_(f, TALK2, TALK2 + 6)
    p["browL"] = 0.9 * bump(f, LIFT + 21, 7) + 0.2 * v + 0.5 * t2
    p["browR"] = 0.9 * bump(f, LIFT + 21, 7) + 1.0 * t1 + 0.2 * v + 0.6 * t2
    p["angry"] = 0.12 * t1 - 0.10 * t2
    for c in (31, 58, LIFT + 25, TALK1 + L1 + 5, SNAP + 1, TALK2 + L2 // 2 + 2):   # 2 to close, 1 shut, 3 to open
        p["blink"] = max(p.get("blink", 0), {-2: 0.35, -1: 0.8, 0: 1, 1: 0.5, 2: 0.3, 3: 0.12}.get(f - c, 0))
    # mouth: opening follows the voice, vowels alternate slowly so it reads as speech
    w = 0.5 + 0.5 * math.sin(i * 0.33)
    p["ah"], p["oh"], p["ee"] = v * (0.35 + 0.65 * w), v * (1 - w) * 0.55, v * w * 0.35
    p["oh"] = max(p["oh"], 0.75 * air, 0.5 * bump(f, SNAP + 3, 4))
    p["grin"] = 0.95 * tr_(f, TALK2 + L2 - 1, TALK2 + L2 + 6)
    # arms
    for s, n in ((-1, "L"), (1, "R")):
        rest = Vector((s * 1.22, -0.10 + 0.03 * math.sin(f / 15), 0.92 + 0.02 * math.sin(f / 11 + s)))
        w_, palm, point, bend = rest, Vector((-s, 0.3, 0)), Vector((s * 0.25, -0.1, -1)), 0.6
        a = air * (0.8 + 0.2 * math.sin(f * 1.4))
        w_ = w_.lerp(Vector((s * 1.55, -0.15, 2.05)), a); point = point.lerp(Vector((s * 0.6, 0, 1)), a); palm = palm.lerp(Vector((0, -1, 0.1)), a)
        sq = max(0, ring_(f, LAND + 1, 1, 11, 7)) * (f > LAND)
        w_ = w_ + Vector((s * 0.22, -0.1, 0.12)) * sq
        if s < 0 and LIFT <= f < SNAP + 20:   # his right hand lifts the shades, then drops to the hip
            grip = rig.shade_grip(up, s, (nod, tilt, look)) + Vector((s * 0.06, -0.05, -0.17))
            q = tr_(f, LIFT, LIFT + 11) * (1 - tr_(f, LIFT + 25, LIFT + 37))
            arc = math.sin(math.pi * q) * 0.22
            w_ = w_.lerp(grip, q) + Vector((s * arc, -arc * 0.8, 0)); point = point.lerp(Vector((-s * 0.12, -0.05, 1)), q); palm = palm.lerp(Vector((-s * 1, 0.25, 0)), q); bend = mix(bend, 1.5, q)
        if s > 0:                             # his left hand: small shrug on the question, then the waiter palm
            w_ = w_.lerp(Vector((1.38, -0.55, 1.28)), t1); palm = palm.lerp(Vector((-0.2, -0.3, 1)), t1); point = point.lerp(Vector((0.8, -0.7, 0.15)), t1)
            c = coil * 0.8
            w_ = w_ + Vector((-0.1, -0.1, -0.35)) * c
            hold = back(f, SNAP - 1, SNAP + 8, 1.4) if f > SNAP - 1 else 0
            w_ = w_ + (Vector((1.46, -0.52, 1.60)) - w_) * hold; k_ = min(max(hold, 0), 1)
            palm = palm.lerp(Vector((0, -0.05, 1)), k_); point = point.lerp(Vector((0.55, -0.85, 0.02)), k_); bend = mix(bend, 1.3, k_)
            w_.z -= heavy
        p["arm" + n], p["palm" + n], p["point" + n], p["bend" + n] = tuple(w_), tuple(palm), tuple(point), bend
    return p


# the sprout is a spring driven by the head: it lags, overshoots and settles
z = rig.Zado()
F0, F1 = -2, END + 3
perf = {f: act(f) for f in range(F0, F1 + 1)}
ang = [Vector((0, 0)), Vector((0, 0))]
flap, vf, prevz, prev = 0.0, 0.0, None, None
for f in range(F0, F1 + 1):
    p = perf[f]
    hx, hy, hz = p["lean"] + p["nod"], p["sway"] + p["tilt"] + 0.4 * p["look"], p.get("z", 0) + 2.4 * (1 - p["squash"])
    if prev is None:
        prev, prevv = (hx, hy, hz), (0, 0, 0)
    vel = tuple(a - b for a, b in zip((hx, hy, hz), prev)); acc = tuple(a - b for a, b in zip(vel, prevv)); prev, prevv = (hx, hy, hz), vel
    for _ in range(4):
        ang[1] += (-ang[0] * 0.055 - ang[1] * 0.10 - Vector((acc[0], acc[1])) * 0.32); ang[0] += ang[1] * 0.5
        vf += -flap * 0.06 - vf * 0.11 + max(-0.5, min(0.5, acc[2])) * 0.13; flap += vf * 0.5
    ang[0].x, ang[0].y = (max(-0.6, min(0.6, c)) for c in ang[0])
    p["sx"], p["sy"], p["flap"] = ang[0].x, ang[0].y, max(-0.45, min(0.55, flap))
    z.pose(f, p)


def palm_world(f):   # where the pile sits: above the left palm, in world space
    p = perf[f]
    q = p["squash"]
    T = Matrix.Translation((0, 0, 0.6 - 0.35 * q)) @ Euler((p["lean"], p["sway"], 0)).to_matrix().to_4x4() @ Matrix.Diagonal((*rig.squash(q), 1))
    w = Vector(p["armR"]) + Vector(p["pointR"]).normalized() * 0.16
    return T @ (w - Vector((0, 0, 0.6))) + Vector((0, 0, 0.115))


# ---------------------------------------------------------------- the bills
random.seed(7)
paper, inkm, goldm = mat("paper", "#FFF8EA", 0.7, sss=0.05), mat("print", "#3B4A44", 0.8), mat("total", "#D9772B", 0.6)
NB, bills = 34, []
for b in range(NB):
    W_, H_ = 0.36, random.uniform(0.52, 0.78)
    cu = random.uniform(-0.10, 0.10)
    nu, nv = 13, 41
    o = grid("bill", lambda u, v: Vector(((u - 0.5) * W_, (v - 0.5) * H_, cu * (4 * (v - 0.5) ** 2 - 0.33) + 0.012 * math.sin(9 * v + b))), nu, nv, [paper, inkm, goldm])
    rows = nv - 1
    for i, pl in enumerate(o.data.polygons):
        r, c = divmod(i, nu - 1)
        k = 0
        if r in (rows - 4, rows - 3) and 3 <= c <= 8: k = 1                        # heading
        elif 9 <= r <= rows - 8 and r % 3 == 0 and (1 <= c <= 4 + (r * 7 + b) % 3 or 9 <= c <= 10): k = 1   # item ... price
        elif r in (4, 5) and (1 <= c <= 3 or 7 <= c <= 10): k = 2                   # total
        pl.material_index = k
    so_ = o.modifiers.new("t", "SOLIDIFY"); so_.thickness = 0.004
    o.rotation_mode = "QUATERNION"
    a = random.uniform(0, math.tau)
    rad = random.uniform(1.5, 3.6)
    bills.append(dict(o=o, H=H_, a=a, rad=rad, h=random.uniform(0.7, 5.2), sp=random.uniform(0.35, 0.75) * random.choice((1, 1, 1, -1)), ph=random.uniform(0, 9), ax=Vector([random.uniform(-1, 1) for _ in range(3)]).normalized(), om=random.uniform(1.0, 2.4), k=b))


def bill_free(b, f):
    t = f / FPS
    hit = smooth((f - LAND) / 10) * math.exp(-max(0, f - LAND) / 45)     # the landing blows them outward and up
    a = b["a"] + b["sp"] * t + 0.5 * hit
    r = b["rad"] * (1 + 0.45 * hit)
    zz = b["h"] + 1.1 * hit - 0.32 * t + 0.22 * math.sin(1.9 * t + b["ph"])
    zz = 0.35 + (zz - 0.35) % 5.6
    pos = Vector((r * math.cos(a), r * math.sin(a) * 0.9 + 0.3, zz))
    # keep the space between the lens and his face clear
    if pos.y < -0.6 and abs(pos.x) < 1.25:
        pos.x = math.copysign(1.25 + 0.3 * abs(pos.x), pos.x or 1)
    q = Matrix.Rotation(b["om"] * t * (1 + 1.2 * hit) + b["ph"], 3, b["ax"]).to_quaternion() @ Euler((1.1, 0, b["ph"])).to_quaternion()
    return pos, q


rnd = random.Random(3)
for b in bills:
    b["go"], b["slot"], b["yaw"] = SNAP + 2 + 13 * b["k"] / NB, b["k"], rnd.uniform(-0.02, 0.02)
    last = None
    for f in range(F0, F1 + 1):
        pos, q = bill_free(b, min(f, b["go"]))
        s = 1.0
        t = (f - b["go"]) / (STACK - SNAP - 15)
        if t > 0:
            t = min(t, 1); e = t * t * (3 - 2 * t)
            tgt = palm_world(min(max(f, SNAP + 8), F1)) + Vector((0, 0, 0.0095 * b["slot"]))
            mid = Vector((2.0, -0.8, 3.7)) + (pos - Vector((0, 0, 2))) * 0.18
            pos = pos * (1 - e) ** 2 + mid * 2 * e * (1 - e) + tgt * e * e
            q = q.slerp(Euler((0, perf[f]["sway"], 0.55 + b["yaw"])).to_quaternion(), smooth(t * 1.15))
            s = 1 - 0.22 * e
        if last is not None and last.dot(q) < 0: q.negate()
        last = q.copy()
        o = b["o"]; o.location, o.rotation_quaternion, o.scale = pos, q, (s, s * mix(1, 0.66 / b["H"], smooth(max(0, t))), mix(1, 0.03, max(0, t)))
        for path in ("location", "rotation_quaternion", "scale"): o.keyframe_insert(path, frame=f)

# the paper inside the pile: it grows as sheets arrive, so the finished stack reads as one crisp block
core = mesh("ream", [(x, y, h) for h in (0, 1) for x, y in ((-0.136, -0.25), (0.136, -0.25), (0.136, 0.25), (-0.136, 0.25))], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat("ream", "#FFF3DC", 0.7), False)
for f in range(F0, F1 + 1):
    n_ = sum(f >= b["go"] + STACK - SNAP - 15 for b in bills)
    core.location, core.rotation_euler, core.scale = palm_world(min(max(f, SNAP + 8), F1)), (0, perf[f]["sway"], 0.55), (1, 1, max(0.0001, 0.0095 * (n_ - 1))) if n_ > 1 else (0, 0, 0)
    for path in ("location", "rotation_euler", "scale"): core.keyframe_insert(path, frame=f)

# gold flecks kicked up by the landing, plus slow motes for depth
gm = glow("fleck", "#FFC14D", "#FFC14D", 7, 0, 1)
for i in range(70):
    burst = i < 44
    o = ell("fleck", (0, 0, 0), (1, 1, 1), gm, seg=8)
    r0 = rnd.uniform(0.008, 0.02) if burst else rnd.uniform(0.004, 0.010)
    a, sp_, vz = rnd.uniform(0, math.tau), rnd.uniform(1.6, 4.4), rnd.uniform(1.5, 4.6)
    base = Vector((rnd.uniform(-3, 3), rnd.uniform(-4, 3), rnd.uniform(0.3, 5)))
    if not burst and base.y < 0.5: base.x = math.copysign(1.5 + abs(base.x), base.x)   # never between the lens and his face
    for f in range(F0, F1 + 1, 1 if burst else 6):
        t = (f - LAND) / FPS
        if burst:
            live = 0 <= t < 1.1
            o.location = (sp_ * max(t, 0) * math.cos(a) * 0.9, sp_ * max(t, 0) * math.sin(a), max(0.02, 0.05 + vz * max(t, 0) - 4.9 * max(t, 0) ** 2)); sz = r0 * (1 - t / 1.1) if live else 0.0
        else:
            o.location = base + Vector((0.2 * math.sin(f / 40 + a), 0.2 * math.cos(f / 50 + a), 0.12 * f / FPS)); sz = r0
        o.scale = (sz, sz, sz); o.keyframe_insert("location", frame=f); o.keyframe_insert("scale", frame=f)

# the payoff: a tick of light pops over the tidy pile
tick = tube("tick", [(-0.17, 0, 0.02), (-0.05, 0, -0.12), (0.21, 0, 0.19)], (1, 1, 1), glow("tick", "#2BFFA6", "#2BFFA6", 2.2, 0, 1), 0.04)
for bp_ in tick.data.splines[0].bezier_points: bp_.handle_left_type = bp_.handle_right_type = "VECTOR"
for f in range(F0, F1 + 1):
    s = max(0.0, back(f, STACK, STACK + 8, 2.4)) if f > STACK else 0.0
    tick.location = palm_world(f) + Vector((0, -0.05, 0.62 + 0.025 * math.sin(f / 9))); tick.scale = (s, s, s); tick.rotation_euler = (0, 0, 0.9 * (1 - min(s, 1)) - 0.12)
    for path in ("location", "scale", "rotation_euler"): tick.keyframe_insert(path, frame=f)

tl = bpy.data.lights.new("tickl", "POINT"); tl.color, tl.shadow_soft_size = lin("#FFE9C8"), 0.25
tlo = bpy.data.objects.new("tickl", tl); sc.collection.objects.link(tlo); tlo.location = (1.35, -1.7, 2.5)
for f, e in ((SNAP, 0), (STACK, 0), (STACK + 3, 60), (STACK + 12, 32)): tl.energy = e; tl.keyframe_insert("energy", frame=f)

# rims touch him only, so they can be strong without washing the set; tiny glowing bits are not sampled as lamps
only = bpy.data.collections.new("zado_only")
for o in z.root.children_recursive:
    if o.type != "EMPTY": only.objects.link(o)
for o in rims: o.light_linking.receiver_collection = only
for m in bpy.data.materials:
    if m.name.startswith(("fleck", "tri", "spark", "tick", "core")): m.cycles.emission_sampling = "NONE"

# ---------------------------------------------------------------- cameras
cd = bpy.data.cameras.new("cam"); cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
cd.sensor_fit, cd.sensor_width, cd.dof.use_dof = "HORIZONTAL", 20.25, True
cam.rotation_mode = "QUATERNION"


def shot(f):
    if f < CUT_B:
        t = (f - 1) / (CUT_B - 1)
        kick = ring_(f, LAND, 0.09, 38, 9)
        loc, aim, lens, stop = Vector((mix(-1.0, -0.55, t), mix(-7.4, -6.6, t), 0.62 + kick)), Vector((0.05, 0, mix(2.25, 1.95, smooth(t * 1.6)) + kick)), 34, 2.4
        foc = (Vector((0, -0.8, 1.9)) - loc).length
    elif f < CUT_C:
        t = (f - CUT_B) / (CUT_C - CUT_B)
        loc, aim, lens, stop = Vector((mix(0.75, 0.30, smooth(t)), mix(-6.0, -5.1, smooth(t)), 2.05)), Vector((0.04, 0, 1.92)), 42, 1.6
        foc = (Vector((0, -0.85, 2.2)) - loc).length
    elif f >= CUT_D:   # hero close-up from below, still drifting in
        t = (f - CUT_D) / (END - CUT_D)
        loc, aim, lens, stop = Vector((mix(1.05, 0.85, t), mix(-6.3, -5.8, t), 1.0 + ring_(f, CUT_D, 0.05, 30, 9))), Vector((0.66, 0, 1.95)), 38, 1.8
        foc = (Vector((0.2, -0.85, 2.0)) - loc).length
    else:
        t = (f - CUT_C) / (CUT_D - CUT_C)
        e = 1 - (1 - min(t * 1.5, 1)) ** 3
        loc, aim, lens, stop = Vector((mix(-1.5, -0.35, e), mix(-8.2, -6.7, e), mix(1.0, 1.35, e))), Vector((0.60, 0, 1.98)), 38, 2.0
        foc = (Vector((0.4, -0.85, 1.9)) - loc).length
    n = lambda k: noise.noise(Vector((f / 38, k * 9.1, 0))) * 0.022   # a hand is holding this camera
    return loc + Vector((n(1), 0, n(2))), aim + Vector((n(3), 0, n(4))), lens, stop, foc


frames = list(range(int(spec.split("-")[0]), int(spec.split("-")[1]) + 1)) if "-" in spec else [int(v) for v in spec.split(",")]
frames = [f for f in frames if f <= END]
r = sc.render
r.engine = "CYCLES"; cy = sc.cycles
cy.device, cy.samples, cy.use_adaptive_sampling, cy.use_animated_seed = "CPU", int(opt("--samples", "28")), False, False
cy.use_denoising, cy.denoiser, cy.max_bounces, cy.diffuse_bounces, cy.glossy_bounces, cy.transparent_max_bounces = True, "OPENIMAGEDENOISE", 6, 2, 3, 8
cy.sample_clamp_indirect, cy.caustics_reflective, cy.caustics_refractive, cy.seed = 4, False, False, 11
cy.blur_glossy, cy.denoising_input_passes, cy.denoising_prefilter = 1.0, "RGB_ALBEDO_NORMAL", "ACCURATE"
r.resolution_x, r.resolution_y, r.resolution_percentage = 1080, 1920, int(opt("--pct", "100"))
r.use_motion_blur, r.motion_blur_shutter, r.use_persistent_data = True, 0.36, True
sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"; sc.view_settings.exposure = 0.3
r.image_settings.file_format = "PNG"
# lens: bloom and an anamorphic streak on the lamp, a hair of dispersion
sc.use_nodes = True
ct = sc.node_tree; ct.nodes.clear()
rl, fog, st, ld, co = (ct.nodes.new(t) for t in ("CompositorNodeRLayers", "CompositorNodeGlare", "CompositorNodeGlare", "CompositorNodeLensdist", "CompositorNodeComposite"))
fog.glare_type, fog.quality, fog.threshold, fog.size, fog.mix = "FOG_GLOW", "HIGH", 1.1, 8 if r.resolution_percentage > 70 else 7, -0.78   # the kernel is in pixels
st.glare_type, st.quality, st.threshold, st.streaks, st.angle_offset, st.fade, st.mix, st.iterations = "STREAKS", "HIGH", 90.0, 2, 0, 0.96, 1.0, 5
st.color_modulation = 0.05
tint, add = ct.nodes.new("CompositorNodeMixRGB"), ct.nodes.new("CompositorNodeMixRGB")
tint.blend_type, add.blend_type = "MULTIPLY", "ADD"; tint.inputs[2].default_value = (0.012, 0.028, 0.055, 1)
hs = ct.nodes.new("CompositorNodeHueSat"); hs.inputs["Saturation"].default_value = 1.14
ld.inputs["Dispersion"].default_value = 0.008
for a, b in ((rl.outputs["Image"], fog.inputs[0]), (rl.outputs["Image"], st.inputs[0]), (st.outputs[0], tint.inputs[1]), (fog.outputs[0], add.inputs[1]), (tint.outputs[0], add.inputs[2]), (add.outputs[0], ld.inputs[0]), (ld.outputs[0], hs.inputs["Image"]), (hs.outputs[0], co.inputs[0])): ct.links.new(a, b)
# every keyed value is already sampled per frame: linear keeps motion blur honest
for ac in bpy.data.actions:
    for fc in ac.fcurves:
        for kp in fc.keyframe_points: kp.interpolation = "LINEAR"
os.makedirs(OUT, exist_ok=True)
sc.frame_start, sc.frame_end = 1, END
for f in frames:
    # one camera key per neighbour, taken from the same shot, so a cut never smears
    cam.animation_data_clear(); cd.animation_data_clear()
    a, b = (CUT_D, END) if f >= CUT_D else (CUT_C, CUT_D - 1) if f >= CUT_C else (CUT_B, CUT_C - 1) if f >= CUT_B else (1, CUT_B - 1)
    for g_ in (f - 1, f, f + 1):
        loc, aim, lens, stop, foc = shot(min(max(g_, a), b))
        cam.location, cam.rotation_quaternion = loc, (aim - loc).to_track_quat("-Z", "Y")
        cam.keyframe_insert("location", frame=g_); cam.keyframe_insert("rotation_quaternion", frame=g_)
    cd.lens, cd.dof.aperture_fstop, cd.dof.focus_distance = lens, stop, foc
    sc.frame_set(f)
    r.filepath = os.path.join(OUT, f"f_{f:04d}.png")
    bpy.ops.render.render(write_still=True)
print("ALIVE_DONE", len(frames))

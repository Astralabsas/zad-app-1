"""Staging per shot: camera(f) -> (loc, aim, lens, fstop, focus point, roll), pose(f, p), props, tick(f), mark(f) -> points for the edit. W is the worlds module.
The frame is 9:16: at distance d a lens of L mm sees 20.25/L*d wide and 36/L*d high."""
import json, math, random
from mathutils import Vector as V, Euler, Matrix
import bpy
import rig
FACE = (0, -.95, 2.15)


def build(shot, W):
    c = dict(pose=lambda f, p: None, tick=lambda f: None, led=lambda f: 1.0 if W.WORLD in ("ink", "cyber") else 0, cam=None)
    globals()["s_" + shot](W, c)
    return c


def drift(W, f, k=.02):
    n = lambda i: W.noise.noise(V((f / 38, i * 9.1, 0))) * k
    return V((n(1), 0, n(2)))


def move(W, a, b, l0, l1, a0, a1, lens=(38, 38), stop=2.4, foc=FACE, roll=(0, 0), ease=None):   # one camera move from frame a to b
    e = ease or (lambda t: 1 - (1 - t) ** 2)
    def cam(f):
        t = e(min(max((f - a) / (b - a), 0), 1)); return V(l0).lerp(V(l1), t) + drift(W, f), tuple(V(a0).lerp(V(a1), t)), W.mix(*lens, t), stop, foc, W.mix(*roll, t)
    return cam


def path(W, K, stop=3, foc=FACE, k=.02):   # smooth flight through keys (frame, loc, aim, lens, roll)
    P = [(q[0], [*q[1], *q[2], *q[3:5]]) for q in K]; n = len(P)
    slope = lambda i, j: 0 if i in (0, n - 1) else (P[i + 1][1][j] - P[i - 1][1][j]) / (P[i + 1][0] - P[i - 1][0])
    def cam(f):
        i = max(0, min(n - 2, sum(f >= q[0] for q in P) - 1)); (a, p), (b, q) = P[i], P[i + 1]; h = b - a; t = min(max((f - a) / h, 0), 1); t2, t3 = t * t, t ** 3
        v = [(2 * t3 - 3 * t2 + 1) * p[j] + (t3 - 2 * t2 + t) * h * slope(i, j) + (3 * t2 - 2 * t3) * q[j] + (t3 - t2) * h * slope(i + 1, j) for j in range(8)]
        return V(v[:3]) + drift(W, f, k), tuple(v[3:6]), v[6], stop, foc(f) if callable(foc) else foc, v[7]
    return cam


def only_shades(W, extra=()):
    keep = {o for o in W.z.shades.children_recursive} | set(extra)
    for o in W.z.root.children_recursive:
        if o.type != "EMPTY" and o not in keep: o.hide_render = True


def eyes_too(W):   # lone shades still have somebody behind them
    for x in W.z.eyes:
        for o in x.children_recursive: o.hide_render = o.type != "EMPTY" and o.name.split(".")[0] not in ("ball", "iris", "pupil", "spark", "spark2")


def shadow_eyes(W, light, wall, m, angry=None):   # where the lens light would fall inside his giant shadow
    lids = []
    for s in (-1, 1):
        q = []
        for a in range(24):
            t = math.tau * a / 24; cx, sx = math.cos(t), math.sin(t); p = V((s * .40 + .25 * math.copysign(abs(cx) ** .5, cx), -.75, 2.17 + .17 * math.copysign(abs(sx) ** .5, sx) - s * .02 * cx))
            k = (wall - light[1]) / (p.y - light[1]); q.append(V(light) + (p - V(light)) * k)
        o = W.mesh("eye", [(v.x, wall - .02, v.z) for v in q], [tuple(range(24))], m, False); o.visible_diffuse = False
        k = (wall - light[1]) / (-.75 - light[1]); e = V(light) + (V((s * .40 + .04, -.75, 2.16)) - V(light)) * k; bk = W.ink("pup", W.BLACK) if W.INK else W.mat("pup", "#150002", .8)
        W.box((e.x, wall - .05, e.z), (.10 * k, .01, .10 * k), bk)
        if angry: c = V(light) + (V((s * .40, -.75, 2.17)) - V(light)) * k; b = W.box((0, 0, 0), (.62 * k, .01, .26 * k), bk); b.rotation_euler = (0, -s * .33, 0); lids.append((b, V((c.x, wall - .06, c.z + .30 * k)), .12 * k))
    return lids


def lid(W, c, *at):
    on = W.WORLD in ("ink", "cyber"); c["led"] = lambda f: (.12 if any(abs(f - a) < 2 for a in at) else 1) if on else 0


def sheet(W, name, w, h, front, back, bend=.03, metal=0):   # one piece of paper, printed on both sides
    m = W.mat(name, "#FFFFFF", .5, coat=.15, metal=metal); n = W.N(m); uv = n.new("SeparateXYZ"); n.link(n.new("TexCoord").outputs["UV"], uv.inputs[0]); u, v = uv.outputs[0], uv.outputs[1]
    n.link(n.mixc(n.new("NewGeometry").outputs["Backfacing"], n.tex(front, n.vec(u, v)), n.tex(back, n.vec(n.math("SUBTRACT", 1, u), v))), n.b.inputs["Base Color"])
    nu, nv = 5, 9; o = W.grid(name, lambda a, b: V(((a - .5) * w, bend * math.cos((b - .5) * 3.1), (b - .5) * h)), nu, nv, m); L = o.data.uv_layers.new()
    for l, d in zip(o.data.loops, L.data): d.uv = (l.vertex_index % nu / (nu - 1), l.vertex_index // nu / (nv - 1))
    return o


# ------------------------------------------------------------------------------------------------ noir
def s_open(W, c):   # the shades first, then the man
    st = W.area((-3, -3.4, 2.9), (0, -.9, 2.15), 360, "#FFF6EE", .5)      # a strip that wipes across the lenses
    A, B = move(W, 1, 12, (0, -5.0, 2.12), (0, -4.75, 2.14), (0, 0, 2.18), (0, 0, 2.18), (36, 36), 2.0), move(W, 7, 27, (.62, -4.5, 1.45), (.38, -4.25, 1.58), (.06, 0, 2.12), (.02, 0, 2.14), (36, 36), 2.0, roll=(.07, .04))
    def cam(f): t = W.ramp(f, 6, 12); a, b = A(f), B(f); return a[0].lerp(b[0], t), tuple(V(a[1]).lerp(V(b[1]), t)), 36, 2.0, FACE, b[5] * t
    c["cam"] = cam; lights = [o for o in bpy.data.objects if o.type == "LIGHT" and o is not st]; e0 = {o: o.data.energy for o in lights}
    def tick(f):
        t = W.ramp(f, 4, 12); W.key(st, f, location=(W.mix(-2.6, 2.8, W.ramp(f, 1, 24)), -3.4, 2.9))
        for o in lights: o.data.energy = e0[o] * t ** 2; o.data.keyframe_insert("energy", frame=f)
    c["tick"] = tick
    c["pose"] = lambda f, p: p.update(look=W.mix(.20, -.10, W.ramp(f, 8, 24)), nod=.05 * W.bump(f, 14, 4), lid=.2, tilt=.05 * W.ramp(f, 8, 20), blink={16: .5, 17: 1, 18: .5}.get(f, 0))


def s_shadow(W, c):
    for o in bpy.data.objects:
        if o.type == "LIGHT": o.data.energy *= .20
    L = (-1.0, -2.9, .62); W.spot(L, (.9, 3.6, 4.4), 2500, "#FFD9C8", 104, .012, .3); shadow_eyes(W, L, 3.45, W.light("se", "#FF2A18", 4)); W.area((-3.1, -3.9, 5), (0, 0, 2), 150, "#FFF0E0", .9, only=W.only)
    c["cam"] = move(W, 28, 41, (1.05, -8.9, 1.5), (.8, -8.3, 1.6), (.95, 0, 3.15), (.85, 0, 3.1), (32, 32), 5.6)
    c["pose"] = lambda f, p: p.update(squash=p["squash"] + W.spring(f, 28, .10), look=-.12)


def s_split(W, c):
    a, b = W.words("بدلة وحدة", 1.12, (0, .55, 4.12), W.text_mat(), .15, 1.75), W.words("أربع عوالم", .66, (0, -1.75, .46), W.text_mat(), .10, 1.95)
    def cam(f):
        t = W.ramp(f, 78, 84) * (1 - W.ramp(f, 104, 111)); d = W.mix(W.mix(9.4, 8.8, W.ramp(f, 42, 78)), 6.5, t)
        return V((W.mix(-.25, .25, W.ramp(f, 42, 124)), -d, 1.8)) + drift(W, f), (0, 0, W.mix(2.72, 1.98, t)), 38, 2.8, FACE, 0
    c["cam"] = cam
    def tick(f):
        for o in a:   # Arabic is read from the right: the first letter lands first
            k = 7 - o["k"]; t = W.back(f, 45 + k * 1.9, 52 + k * 1.9, 1.6); g = W.ramp(f, 77, 82); W.key(o, f, location=V(o["home"]) + V((0, 0, -.9 * (1 - t) + 1.2 * g)), scale=(1.12, 1.12 * t * (1 - g), 1.12) if t * (1 - g) > .02 else (0, 0, 0))
        for o in b:
            k = 8 - o["k"]; t = W.back(f, 81 + k * 1.4, 88 + k * 1.4, 1.8); W.key(o, f, location=V(o["home"]) + V((0, 0, -.8 * (1 - t))), scale=(.66, .66 * t, .66) if t > .02 else (0, 0, 0))
    c["tick"] = tick; lid(W, c, 70)
    c["pose"] = lambda f, p: p.update(look=.10 * math.sin((f - 42) / 26), nod=.06 * W.bump(f, 82, 3), squash=p["squash"] + W.spring(f, 82, .06))


STILL = (V((0, -7.3, 1.95)), (0, 0, 1.95), 38, 2.8, FACE, 0)
def s_still(W, c): c["cam"] = lambda f: STILL


def s_shard(W, c):
    c["cam"] = move(W, 125, 139, (.25, -5.2, 1.6), (-.15, -4.1, 1.8), (0, 0, 2.05), (0, 0, 2.15), (36, 36), 2.0, roll=(-.02, .14))
    c["pose"] = lambda f, p: p.update(tilt=.10 * W.ramp(f, 126, 136), look=-.18, lid=.3)


# ------------------------------------------------------------------------------------------------ comic world
def s_iface(W, c):
    c["cam"] = move(W, 140, 156, (.12, -4.7, 2.1), (0, -4.3, 2.12), (0, 0, 2.18), (0, 0, 2.18), (34, 34)); c["pose"] = lambda f, p: p.update(look=.05); lid(W, c, 151)


def s_istep(W, c):   # shoes in a puddle
    tk = W.words("تِك", .84, (-.06, -1.15, .90), W.text_mat(), .10, 1.4)
    c["cam"] = move(W, 157, 179, (.34, -3.35, .42), (.22, -3.1, .46), (.02, 0, .84), (.02, 0, .84), (34, 34), roll=(.06, .03))
    c["pose"] = lambda f, p: p.update(z=.55 * (1 - W.ramp(f, 157, 161)) if f < 161 else 0, squash=W.spring(f, 161, .16), x=.05)
    c["tick"] = lambda f: [W.key(o, f, scale=(.84 * max(.001, W.back(f, 160, 165, 2.4)),) * 3) for o in tk]


def s_iwide(W, c):
    tk = W.words("تاك", 1.10, (.66, -1.6, .24), W.text_mat(), .12, 1.45)
    c["cam"] = move(W, 180, 199, (.5, -7.8, 1.0), (.3, -7.2, 1.1), (.18, 0, 2.2), (.15, 0, 2.18), (36, 36), roll=(-.06, -.03))
    c["pose"] = lambda f, p: p.update(squash=W.spring(f, 180, .16), x=-.35, look=.1)
    c["tick"] = lambda f: [W.key(o, f, scale=(1.10 * max(.001, W.back(f, 180, 185, 2.4)),) * 3) for o in tk]


def s_istrip(W, c):   # his pieces become a film reel, the shades hang in the middle, we land on one frame and dive into a lens
    C = bpy.data.collections; sh = C.new("sh"); [sh.objects.link(o) for o in W.z.shades.children_recursive if o.type != "EMPTY"]
    for q in (W.only, sh): q.instance_offset = (0, 0, -50)
    rr, k8 = 2.45, .42; ringp = W.pivot("reel", (0, 0, 0)); W.area((-5.2, -1.9, 4.4), (0, 0, 1), 900, "#FFFFFF", .35); W.mesh("floor", *W.FLOOR, W.ink("wet", W.BLACK))
    def inst(col, at, s, rz, par=None):
        e = bpy.data.objects.new("inst", None); e.instance_type, e.instance_collection = "COLLECTION", col; bpy.context.scene.collection.objects.link(e); e.location, e.scale, e.rotation_euler = at, (s,) * 3, (0, 0, rz); e.parent = par; return e
    film, hole = W.ink("film", W.BLACK), W.ink("hole", W.SHINE); card = W.drawn("cardp", lambda n, x, y, z: n.math("MULTIPLY", n.math("SUBTRACT", 1.12, n.math("POWER", n.math("ADD", n.math("POWER", n.math("DIVIDE", x, .66), 2), n.math("POWER", n.math("DIVIDE", z, .80), 2)), .5)), 2.4))
    for i in range(8):
        a = math.tau * i / 8; inst(W.only, (rr * .92 * math.sin(a), -rr * .92 * math.cos(a), .14), k8, a, ringp)
        p = W.grid("panel", lambda u, v: V(((u - .5) * 1.34, 0, (v - .5) * 1.62)), 2, 2, card); p.location, p.rotation_euler, p.parent = (rr * .66 * math.sin(a), -rr * .66 * math.cos(a), .96), (0, 0, a), ringp
    for z0, z1 in ((0, .15), (1.80, 1.95)):
        o = W.grid("band", lambda u, v: V((rr * math.sin(math.tau * u), -rr * math.cos(math.tau * u), z0 + (z1 - z0) * v)), 96, 2, film, True); o.parent = ringp
        for i in range(56): b = W.box((0, 0, 0), (.13, .03, .075), hole); a = math.tau * i / 56; b.location, b.rotation_euler, b.parent = ((rr + .01) * math.sin(a), -(rr + .01) * math.cos(a), (z0 + z1) / 2), (0, 0, a), ringp
    for i in range(8): b = W.box((0, 0, 0), (.035, .03, 1.95), hole); a = math.tau * (i + .5) / 8; b.location, b.rotation_euler, b.parent = (rr * math.sin(a), -rr * math.cos(a), .97), (0, 0, a), ringp
    big = inst(sh, (0, 0, 0), 1.0, 0); rip = [W.tube("rip", [(math.cos(math.tau * i / 24), math.sin(math.tau * i / 24), .02) for i in range(24)], [1] * 24, hole, .018, True, 2) for _ in range(3)]
    lens = (rr * .92 * 0 + .40 * k8, -rr * .92 - .90 * k8, .14 + 2.16 * k8)
    c["cam"] = path(W, [(200, (.3, -7.2, 1.1), (.15, 0, 2.18), 36, -.03), (207, (0, -9.0, 6.3), (0, 0, 1.2), 36, 0), (213, (0, -9.2, 4.4), (0, 0, 1.1), 36, 0), (220, (0, -7.6, 1.5), (0, -.5, 1.0), 36, 0), (226, (0, -5.4, 1.1), (0, -2, 1.05), 36, 0), (232, (lens[0] * .8, lens[1] - 1.1, lens[2]), (lens[0] * .8, 0, lens[2]), 36, 0), (237, (lens[0], lens[1] - .20, lens[2]), (lens[0], 0, lens[2]), 36, 0)], k=0)
    c["pose"] = lambda f, p: p.update(z=-50)
    def tick(f):
        g = W.back(f, 201, 208, 1.1); W.key(ringp, f, rotation_euler=(0, 0, math.pi / 2 * W.ramp(f, 200, 225) - math.pi / 4 * (1 - W.ramp(f, 200, 214))), scale=(g,) * 3 if g > .02 else (0, 0, 0))
        t = W.ramp(f, 200, 207); W.key(big, f, location=(-.35 * (1 - t), 0, -.75 * t + .05 * math.sin(f / 5) * t), scale=(max(.001, 1 - W.ramp(f, 216, 222)),) * 3)
        for i, o in enumerate(rip): s = max(.001, (f - 200 - i * 3) * .34); W.key(o, f, scale=(s, s, 1) if 0 < f - 200 - i * 3 < 16 else (0, 0, 0), location=(-.35, 0, 0))
    c["tick"] = tick


def s_ispot(W, c):
    for o in list(bpy.data.objects):
        if o.type == "LIGHT" or o.name.startswith("sky"): o.hide_render = True
        elif o.name.startswith("box") and o.parent is None: o.hide_render = True
    W.mesh("paperwall", [(-14, 4.4, 0), (14, 4.4, 0), (14, 4.4, 20), (-14, 4.4, 20)], [(0, 1, 2, 3)], W.ink("pw", W.PAPER), False); R = random.Random(4); ln = W.ink("bl", W.SHINE)
    for _ in range(46):   # loose bricks round the light
        a, r = R.uniform(0, math.tau), R.uniform(3.35, 5.2); x, zz = round((1.9 + r * math.cos(a)) / .62) * .62, round((4.5 + r * math.sin(a)) / .30) * .30
        if zz > .3: W.neonline("bl", [(x, 4.36, zz), (x + .56, 4.36, zz), (x + .56, 4.36, zz + .25), (x, 4.36, zz + .25)], .011, ln, True)
    L = (-1.15, -3.4, .55); W.spot(L, (1.9, 4.4, 4.5), 9000, "#FFFFFF", 37, .01, .16); W.area((-5.2, -1.9, 4.4), (0, 0, 1.9), 900, "#FFFFFF", .35, only=W.only); lids = shadow_eyes(W, L, 4.4, W.ink("se", W.SHINE), True)
    c["cam"] = move(W, 238, 254, (1.0, -12.0, 1.5), (.95, -11.2, 1.6), (1.0, 0, 3.05), (.95, 0, 3.0), (34, 34)); lid(W, c, 247)
    c["tick"] = lambda f: [W.key(b, f, location=h + V((0, 0, .9 * (1 - W.ramp(f, 240, 243)) * 0 - d * W.back(f, 249, 252, 1.4)))) for b, h, d in lids]


def s_izoom(W, c):
    c["cam"] = move(W, 255, 275, (0, -7.4, 2.0), (.42, -1.55, 2.17), (0, 0, 2.1), (.42, 0, 2.17), (36, 36), ease=lambda t: t ** 2.2)


# ------------------------------------------------------------------------------------------------ the safe
def turn_dial(W, f): W.key(W.dial, f, rotation_euler=(-.10, 1.9 * W.ramp(f, 276, 284) - 1.1 * W.ramp(f, 284, 291) + .5 * W.ramp(f, 305, 313), 0))
def s_dial(W, c):
    W.area((-1.8, -3.6, 2.6), (0, -1, 1.02), 46, "#FFF2DE", .5); W.area((1.6, -3.0, .4), (0, -1, 1.02), 30, "#7FA8FF", .6)
    c["cam"] = move(W, 276, 290, (.18, -2.30, 1.1), (-.62, -3.0, 1.0), (0, -1, 1.03), (.05, -1, 1.12), (40, 34), 3.2, (0, -1.1, 1.02), roll=(-.16, .07)); c["tick"] = lambda f: turn_dial(W, f)


def s_tunnel(W, c):
    st, dk = W.mat("tun", "#46597A", .28, metal=.9), W.mat("tun2", "#10151E", .35, metal=.8)
    for i, (y, r) in enumerate(((-7.2, 2.5), (-6.7, 2.35), (-6.2, 2.2))): W.disc(r + 1.4, .5, dk if i % 2 else st, (0, y, 2.2), r, bevel=.05)
    for i in range(24): a = math.tau * i / 24; W.ell("tb", (2.80 * math.cos(a), -7.5, 2.2 + 2.80 * math.sin(a)), (.12,) * 3, st, seg=20); q = W.box((0, 0, 0), (.16, .5, .5), st, .03); q.location, q.rotation_euler = (3.25 * math.cos(a), -7.5, 2.2 + 3.25 * math.sin(a)), (0, -a, 0)
    W.area((0, -9.5, 5), (0, -7, 2.2), 260, "#8FB4FF", 2); W.area((-2, -10, 1), (0, -7, 2.2), 120, "#FFB46A", 1)
    c["cam"] = move(W, 291, 304, (0, -15.0, 2.0), (0, -10.4, 2.05), (0, 0, 2.3), (0, 0, 2.15), (40, 38), 4, ease=lambda t: t); c["tick"] = lambda f: turn_dial(W, f)


def s_vhero(W, c):
    c["cam"] = move(W, 305, 314, (-1.25, -4.9, 1.05), (-.95, -4.55, 1.15), (0, 0, 2.0), (0, 0, 2.0), (34, 34), 2.2, roll=(.07, .05)); c["pose"] = lambda f, p: p.update(look=-.15); c["tick"] = lambda f: turn_dial(W, f)


def attach_t(W, o): W.attach(o, W.z.torso)


def exploded(W, c):   # he opens like a watch: suit front, gears, gold
    z = W.z; gd, st = W.mat("cog", "#F0BE5A", .22, metal=1), W.mat("cogs", "#C3CAD6", .25, metal=1); parts = []
    for o in list(z.torso.children_recursive):
        n = o.name.split(".")[0]
        if n == "jacket":
            me = o.data; back = o.copy(); back.data = me.copy(); W.sc.collection.objects.link(back)
            for m_, keep in ((me, -1), (back.data, 1)):
                import bmesh
                b = bmesh.new(); b.from_mesh(m_); bmesh.ops.delete(b, geom=[q for q in b.faces if (q.calc_center_median().y > .12) == (keep < 0)], context="FACES"); b.to_mesh(m_); b.free()
            parts.append((o, 1.0))
        elif n == "disc" and o.parent is z.torso: parts.append((o, 1.16))
        elif n in ("lapel", "notch", "flap", "pocket", "breast", "square", "button", "tie", "knot", "pin", "bolt", "pinleaf"): parts.append((o, {"lapel": 1.22, "notch": 1.22, "button": 1.35, "tie": 1.4, "knot": 1.45, "pin": 1.55, "bolt": 1.16}.get(n, 1.08)))
        elif n == "shirt": parts.append((o, .82))
    for o, k in zip(W.dparts, (1.75, 2.05, 2.4)): parts.append((o, k))
    for o in W.dial.children:
        if o not in W.dparts: parts.append((o, 1.75 if abs((o.location - V((0, -1.068, 1.02))).length - .378) < .02 else 2.4))
    for i, (r, k, m, t, x, zz) in enumerate(((.52, .60, gd, 18, 0, 1.12), (.42, .44, st, 14, .12, 1.05), (.46, .28, gd, 16, -.10, 1.16), (.30, .52, st, 12, -.38, .84), (.26, .36, gd, 10, .40, 1.40), (.22, .66, st, 10, .42, .80), (.18, .70, gd, 9, -.36, 1.44))):
        g = W.disc(r, .07, m, (x, -.62, zz), r * .3, teeth=t, bevel=.006); attach_t(W, g); parts.append((g, k)); g["cog"] = 1 if i % 2 else -1
        h = W.disc(r * .82, .075, W.M("cogd", "#1A1E27", .4, metal=.8), (x, -.62, zz), r * .55, bevel=0); attach_t(W, h); parts.append((h, k))
    br = W.mat("brick", "#F6CB70", .24, metal=1)
    for j in range(7):
        for i in range(16): a = math.tau * (i + .5 * (j % 2)) / 16; b = W.box((0, 0, 0), (.25, .16, .115), br, .014); b.location, b.rotation_euler = (.62 * math.sin(a), -.62 * math.cos(a), .70 + j * .13), (0, 0, a); attach_t(W, b)
    home = [(o, k, o.location.copy()) for o, k in parts]
    def tick(f):
        e = W.back(f, 316, 327, .9) + .10 * W.ramp(f, 327, 345); fly = W.ramp(f, 351, 355)
        for o, k, h in home:
            out = V((-2.2 * fly, 0, 1.2 * fly)) if k == 2.4 else V((0, 0, 0)); W.key(o, f, location=h + V((0, -1.75 * k * e, .05 * k * e)) + out)
            if o.get("cog"): W.key(o, f, rotation_euler=(0, o["cog"] * f * .10, 0))
    c["tick"] = tick


def s_explode(W, c):
    exploded(W, c); W.area((4.6, -7.4, 4.8), (0, -2.4, 1.2), 520, "#FFE7C4", 2); W.area((-3.6, -5.5, 3.0), (0, -2.6, 1.2), 260, "#6E9BFF", 1.4); W.area((2.0, -4.6, -.0), (0, -2.6, 1.2), 70, "#FFB057", 1)
    c["cam"] = move(W, 315, 350, (4.4, -8.0, 4.1), (5.1, -7.3, 4.4), (.05, -2.15, 1.45), (.0, -2.45, 1.38), (32, 33.5), 5.6, (0, -2.4, 1.3), roll=(-.20, -.32), ease=lambda t: t)


def s_dive(W, c):   # straight through the rings of the lock
    exploded(W, c); W.area((-2.4, -8.0, 3.4), (0, -4, 1.2), 420, "#FFF0D8", 1.6); W.area((2.4, -6.5, .6), (0, -4, 1.2), 200, "#6E9BFF", 1.4); W.area((0, -1.3, 1.2), (0, -4, 1.2), 90, "#FFC46A", .4)
    c["cam"] = path(W, [(351, (2.6, -9.6, 2.6), (0, -4, 1.25), 28, -.20), (354, (.05, -7.0, 1.26), (0, 0, 1.14), 26, .1), (357, (0, -5.1, 1.16), (0, 0, 1.13), 26, .5), (360, (0, -3.2, 1.15), (0, 0, 1.13), 26, 1.0)], stop=8, foc=(0, -3.6, 1.1), k=0)


def ingot(W, c_, s, m):   # a real bar has sloping sides
    a, b, h = s[0] / 2, s[1] / 2, s[2] / 2; k, q = .80, .70
    o = W.mesh("ingot", [(-a, -b, -h), (a, -b, -h), (a, b, -h), (-a, b, -h), (-a * k, -b * q, h), (a * k, -b * q, h), (a * k, b * q, h), (-a * k, b * q, h)], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], m, False)
    o.location = c_; b_ = o.modifiers.new("b", "BEVEL"); b_.width, b_.segments = .022, 2; return o


def s_bars(W, c):   # a room made of gold
    only_shades(W); gd = [W.mat("bar" + str(i), h, r, metal=1) for i, (h, r) in enumerate((("#F6CF7C", .26), ("#EEBE5E", .32), ("#FBDC98", .22)))]; R = random.Random(5)
    def put(p, s, rot=(0, 0, 0)): o = ingot(W, p, s, R.choice(gd)); o.rotation_euler = (rot[0] + R.uniform(-.03, .03), rot[1] + R.uniform(-.03, .03), rot[2] + R.uniform(-.05, .05))
    for k in range(11):
        y = 1.9 - k * .56; g = .055 * k
        for i in range(6):
            x = -1.62 + i * .66 + (k % 2) * .30; put((x, y, .98 - g), (.62, .50, .22)); put((x, y, 3.42 + g), (.62, .50, .22), (math.pi, 0, 0))
        for i in range(9):
            for sx in (-1, 1): put((sx * (1.70 + g), y + (i % 2) * .22, .98 + i * .30), (.50, .62, .22), (0, -sx * .0, math.pi / 2))
    for i in range(7):
        for j in range(9): put((-1.9 + i * .64 + (j % 2) * .3, 2.3, .92 + j * .31), (.60, .42, .24))
    W.area((0, 1.2, 2.3), (0, -3, 2.1), 34, "#FFD9A0", .7); W.area((0, 1.5, 2.6), (0, 2.3, 2.3), 26, "#FFE6C0", .5); W.area((-1.0, -4.6, 3.0), (0, 0, 2.1), 62, "#FFEFD8", .8); W.area((-1.2, -2.2, 2.9), (0, 0, 2), 16, "#FFFFFF", .25)
    c["cam"] = move(W, 360, 376, (0, -5.6, 2.2), (0, -4.3, 2.16), (0, 0, 2.15), (0, 0, 2.15), (30, 30), 2.8, ease=lambda t: t, roll=(.10, 0))


def s_glow(W, c):
    for o in bpy.data.objects:
        if o.type == "LIGHT": o.data.energy *= .10
    W.area((-2.0, -2.8, 4.2), (-.1, -.5, 2.7), 70, "#FFE0BC", .5, only=W.only)
    c["led"] = lambda f: W.ramp(f, 377, 380) * (.14 if 383 <= f <= 385 else 1) * (.42 if f > 387 else 1)
    c["cam"] = move(W, 377, 391, (-.62, -3.7, 2.0), (-.32, -3.4, 2.05), (0, 0, 2.2), (0, 0, 2.2), (32, 34), 2.0, roll=(.10, .06)); c["pose"] = lambda f, p: p.update(look=-.1)


def s_burst(W, c):   # something bright is trying to get out
    hot = W.emi("hotring", "#FFB04A", 26); h = W.disc(.475, .02, hot, (0, -1.0, 1.02), .425, bevel=0); W.attach(h, W.dial)
    for o in bpy.data.objects:
        if o.type == "LIGHT": o.data.energy *= .55
    c["led"] = lambda f: .42; W.area((0, -1.5, 1.1), (0, -4, .4), 800, "#FFB04A", 1.0)
    c["tick"] = lambda f: W.key(h, f, scale=(W.ramp(f, 392, 397) * (1 + .10 * W.ramp(f, 397, 402)) or .001,) * 3)
    c["cam"] = move(W, 392, 402, (.5, -7.2, 1.1), (.2, -5.4, 1.3), (0, 0, 2.0), (0, 0, 2.0), (34, 34), 3, ease=lambda t: t * t, roll=(.06, 0)); c["pose"] = lambda f, p: p.update(squash=.1 * W.ramp(f, 392, 400))


# ------------------------------------------------------------------------------------------------ the counting house
def s_ghero(W, c):
    c["cam"] = move(W, 403, 429, (0, -8.4, 1.6), (0, -7.4, 1.7), (0, 0, 2.35), (0, 0, 2.25), (36, 36), 2.2); c["pose"] = lambda f, p: p.update(squash=p["squash"] + W.spring(f, 403, .10), look=.05 * math.sin(f / 9))


BILL0 = ((.18, -4.6, 1.82), (.06, 0, 1.82), 34)
def s_bill(W, c):   # shows the bill, flips it: paid
    b = sheet(W, "bill", .84, 1.345, "art/bill_front.jpg", "art/bill_paid.jpg", .025); W.area((-1.4, -4.6, 2.2), (.3, -1.5, 1.0), 34, "#FFF3DC", .8)
    c["cam"] = move(W, 430, 468, (.42, -5.1, 1.7), BILL0[0], (.12, 0, 1.80), BILL0[1], (34, BILL0[2]), 2.2, (.3, -1.35, 1.8))
    at = lambda f: V((.36, -1.62, 1.02 + 1.5 * (W.back(f, 432, 440, 1.2) - 1)))
    def pose(f, p): w = at(f); p.update(look=.05 + .10 * W.ramp(f, 432, 440), nod=.05 * W.ramp(f, 446, 454), tilt=-.05, armR=(w.x + .50, w.y - .02, w.z - .42), palmR=(-.1, 1, 0), pointR=(-.8, 0, .6), bendR=1.0)
    c["pose"] = pose; c["tick"] = lambda f: W.key(b, f, location=at(f), rotation_euler=(.06, -.09 + .02 * math.sin(f / 7), .10 + math.pi * W.back(f, 446, 454, 1.1)))


def s_spin(W, c):   # his face bursts into bills, every bill of the month circles the shades
    only_shades(W); gd, dk = W.mat("sg", "#F0BE5A", .22, metal=1), W.mat("sd", "#0B2A1D", .45); y = .35; C = V((0, y, 2.17)); R = random.Random(6)
    W.disc(1.42, .08, W.mat("sun", "#6E4A1C", .4, metal=1), C); W.disc(1.60, .16, gd, (0, y - .04, 2.17), 1.42); W.disc(1.30, .02, dk, (0, y - .06, 2.17), 1.02); W.disc(1.02, .03, gd, (0, y - .06, 2.17), .99); W.plane("bk", 40, 40, W.mat("void", "#020806", .8), (0, 6, 2))
    for i in range(40): a = math.tau * i / 40; W.ell("bl", (1.51 * math.cos(a), y - .14, 2.17 + 1.51 * math.sin(a)), (.036,) * 3, W.light("bl", "#FFC76A", 9 if i % 2 else 4), seg=10)
    for i in range(36): a = math.tau * i / 36; b = W.box((0, 0, 0), (.012, .02, .5), gd); b.location, b.rotation_euler = (.62 * math.sin(a), y - .06, 2.17 + .62 * math.cos(a)), (0, a, 0)
    B = []
    for r, n, tone, sp in ((2.00, 44, "d", .030), (2.72, 56, "b", -.024), (3.50, 66, "c", .020), (4.35, 78, "a", -.016)):
        proto = sheet(W, "ring" + tone, .50, .80, f"art/ring_{tone}.jpg", f"art/ring_{tone}.jpg", .02)
        for i in range(n):
            o = proto if i == 0 else proto.copy()
            if i: W.sc.collection.objects.link(o)
            q = R.uniform(0, math.tau); B.append((o, r, math.tau * i / n, sp, i, V((R.uniform(.2, 1.3) * math.sin(q), R.uniform(-3.2, -1.2), R.uniform(.2, 1.3) * math.cos(q))), Euler([R.uniform(-3, 3) for _ in range(3)]).to_quaternion(), R.uniform(0, 4), R.uniform(.8, 1.7)))
    for o, *_ in B: o.rotation_mode = "QUATERNION"
    W.area((-3, -6, 6), (0, 0, 2), 420, "#FFE8C2", 1.4); W.area((4, -5, 0), (0, 0, 2), 170, "#3CFFA8", 1.6); W.area((0, -3.5, 3.6), (0, 0, 2.1), 46, "#FFFFFF", .5)
    def tick(f):
        for o, r, a, sp, i, p0, q0, d, v in B:
            a += (f - 469) * sp * 1.6 + 2.6 * sp / abs(sp) * W.ramp(f, 506, 521); t = 1 - (1 - min(1, max(0, (f - 469 - d) / 9))) ** 3; far = max(0, f - 516) ** 1.7 * .16 * v
            slot = C + V(((r + far) * math.sin(a), -.004 * i - r * .02 - far * .8, (r + far) * math.cos(a))); rot = (Matrix.Rotation(a, 3, "Y") @ Matrix.Rotation(.30, 3, "Z") @ Matrix.Rotation(far * .8 * v, 3, "X")).to_quaternion()
            W.key(o, f, location=(C + p0).lerp(slot, t), rotation_quaternion=q0.slerp(rot, t))
    c["tick"] = tick; c["cam"] = path(W, [(469, BILL0[0], (0, 0, 1.95), 34, 0), (478, (0, -8.8, 2.17), (0, 0, 2.17), 33, .02), (506, (0, -7.4, 2.17), (0, 0, 2.17), 33, .06), (520, (0, -5.8, 2.17), (0, 0, 2.17), 33, .16)], stop=4, foc=(0, -.6, 2.17))


def s_allin(W, c):
    pp, ed = W.mat("card", "#FFF4DC", .6), W.mat("cedge", "#F0BE5A", .25, metal=1); tx = W.mat("ct", "#070806", .75); cards = []
    for i, (t, w, h, s, at, r, f0) in enumerate((("كل", 1.62, 1.85, 1.12, (.98, .2, 4.92), .06, 523), ("شي", 1.72, 1.85, .90, (-.92, .1, 4.82), -.07, 528), ("محسوب", 3.3, 1.22, .88, (0, -1.75, .66), .03, 534))):
        e = W.pivot("cd" + str(i), (0, 0, 0)); a = W.box((0, 0, 0), (w, .07, h), pp, .05); b = W.box((0, .02, 0), (w + .09, .06, h + .09), ed, .06); a.parent = b.parent = e; y0 = -.03 if t == "محسوب" else -.02
        for q in ((w / 2 - .10, h / 2 - .10), (-w / 2 + .10, -h / 2 + .10)):   # tiny sprouts in the corners
            for sg in (-1, 1): l = W.ell("cs", (q[0] + sg * .028, -.045, q[1]), (.036, .008, .018), ed, (0, -sg * .6, 0), 12); l.parent = e
        for o in W.words(t, s, (0, -.045, (-.20 if t != "شي" else -.02) * s + y0), tx, .012, 1.12, bevel=0): o.parent = e
        cards.append((e, V(at), r, f0))
    gd, bk, R = W.mat("coin", "#F6CB70", .2, metal=1), W.mat("coin2", "#0A0E0B", .3, coat=.6), random.Random(9); rain = []
    for i in range(58): o = W.disc(.17, .045, gd if i % 4 else bk, (0, 0, 0), seg=32, bevel=.008); rain.append((o, V((R.uniform(-2.4, 2.4), R.uniform(-3.6, 1.0), 0)), R.uniform(521, 543), R.uniform(-9, 9), R.uniform(-9, 9), R.uniform(6.5, 8.5)))
    def tick(f):
        for e, at, r, f0 in cards: t = W.back(f, f0, f0 + 8, 1.5); W.key(e, f, location=at + V((0, 0, 4 * (1 - t) * (1 if at.z > 3 else -1))), rotation_euler=(.04, r + 1.2 * (1 - t), .03 * math.sin(f / 9 + r * 40)))
        for o, h, f0, wx, wz, top in rain:
            t = max(0, (f - f0) / 30); zz = top - 5.2 * t * t; hit = math.sqrt((top - .03) / 5.2); u = t - hit; zz = zz if u < 0 else max(.03, .03 + 1.5 * u - 5.2 * u * u) if u < .29 else .03; live = f > f0; still_ = u > .29
            W.key(o, f, location=h + V((0, 0, zz)), rotation_euler=(math.pi / 2, 0, wz) if still_ else (wx * t, 0, wz * t), scale=(1, 1, 1) if live else (0, 0, 0))
    c["tick"] = tick; c["cam"] = path(W, [(521, (-.3, -10.2, 1.8), (0, 0, 2.7), 36, 0), (545, (.05, -9.6, 1.85), (0, 0, 2.65), 36, 0), (555, (0, -8.6, 1.9), (0, 0, 2.15), 36, 0)], stop=3.5)
    c["pose"] = lambda f, p: p.update(squash=p["squash"] + W.spring(f, 534, .10), tilt=.04, look=-.05)


# ------------------------------------------------------------------------------------------------ the machine
def nohud(*names):
    for o in bpy.data.objects:
        if o.name.startswith(names): o.hide_render = True


def s_cfront(W, c):   # born on black
    nohud("hud", "ring"); [setattr(o, "hide_render", True) for o in bpy.data.objects if o.name.startswith("box") and o.parent is None and o.dimensions.y < .3 and o.dimensions.z < .01]
    c["cam"] = move(W, 556, 582, (0, -8.6, 1.9), (0, -7.5, 1.95), (0, 0, 2.15), (0, 0, 2.05), (36, 36)); c["led"] = lambda f: 0 if f < 576 else .12 if f in (580, 581) else 1


def s_cfly(W, c):   # the shades turn through walls of code
    only_shades(W); R = random.Random(3); ps = []; cols = [("#19D0FF", .55), ("#19E08F", .9), ("#FF9A3C", 1.0)]
    im = [W.emi(f"pn{i}", x, k, W.BLACK, base=.35) for i, (x, k) in enumerate(cols)]; hud = W.blank("hudp"); n = W.N(hud); o_, e = n.new("OutputMaterial"), n.new("Emission"); n.link(n.tex("art/hud.jpg", n.new("TexCoord").outputs["UV"]), e.inputs[0]); e.inputs[1].default_value = 1.1; n.link(e.outputs[0], o_.inputs[0]); n.paint(W.BLACK)
    cw = W.blank("codew"); n = W.N(cw); o_, e = n.new("OutputMaterial"), n.new("Emission"); q = n.new("SeparateXYZ"); n.link(n.new("TexCoord").outputs["UV"], q.inputs[0]); n.link(n.mixc(n.tex("code.png", n.vec(n.math("MULTIPLY", q.outputs[0], 3), n.math("MULTIPLY", q.outputs[1], 3))), W.lin("#010507"), W.lin("#1E9DBF")), e.inputs[0]); e.inputs[1].default_value = .55; n.link(e.outputs[0], o_.inputs[0]); n.paint(W.BLACK)
    for s in (-1, 1): W.plane("wall", 16, 10, cw, (s * 3.4, 3, 2.2), math.pi / 2)
    for i in range(16): p = W.plane("hp", 1.5, 1.5, hud, (0, 0, 0), R.choice((-1, 1)) * R.uniform(.9, 1.4)); u = p.data.uv_layers[0].data; a, b = R.randrange(3) / 3, R.randrange(3) / 3; [setattr(l, "uv", (a + l.uv[0] / 3, b + l.uv[1] / 3)) for l in u]; ps.append((p, V((R.choice((-1, 1)) * R.uniform(1.3, 2.6), R.uniform(-1, 7), R.uniform(.2, 4.4))), R.uniform(.05, .10)))
    for i in range(74): w = R.choice((.12, .25, .45)); o = W.box((0, 0, 0), (w, .02, R.choice((.10, .18, .30))), im[0 if i % 4 else R.choice((1, 2))]); ps.append((o, V((R.choice((-1, 1)) * R.uniform(.9, 2.8), R.uniform(-2.5, 6), R.uniform(-.6, 5))), R.uniform(.05, .16)))
    c["tick"] = lambda f: ([W.key(o, f, location=h + V((0, -(f - 583) * s, 0))) for o, h, s in ps], W.key(W.z.root, f, rotation_euler=(0, 0, W.mix(1.25, 0, W.ramp(f, 583, 599)))))
    c["cam"] = path(W, [(583, (.7, -4.6, 2.7), (0, 0, 2.17), 32, .12), (592, (.1, -5.0, 2.3), (0, 0, 2.15), 33, .03), (600, (0, -6.6, 2.0), (0, 0, 2.1), 34, 0)], k=0)


def s_cscreen(W, c):
    c["cam"] = move(W, 600, 622, (0, -6.6, 2.0), (-.42, -1.9, 2.17), (0, 0, 2.1), (-.42, 0, 2.17), (34, 34), ease=lambda t: 0.12 * t if t < .55 else .066 + .934 * ((t - .55) / .45) ** 2); lid(W, c, 608)


def s_who(W, c):
    pn, bd = W.emi("pn", "#03222B", 1.0, W.BLACK, base=.6), W.light("bd", "#63E6FF", 1.6); e = W.pivot("pnl", (0, 0, 0)); w, h = 2.95, 1.12
    for o in (W.box((0, 0, 0), (w, .06, h), pn), W.box((0, -.03, h / 2), (w, .06, .022), bd), W.box((0, -.03, -h / 2), (w, .06, .022), bd), W.box((-w / 2, -.03, 0), (.022, .06, h), bd), W.box((w / 2, -.03, 0), (.022, .06, h), bd), W.box((0, -.03, h / 2 - .17), (w, .06, .010), bd)): o.parent = e
    e.location = (0, -1.75, .98); e.rotation_euler = (-.05, 0, 0); tx = W.words("من أنا؟", .84, (0, -.07, -.30), W.light("wt", "#EFFFFF", 1.0), .02, 1.05, par=e, bevel=0); tx.sort(key=lambda o: o["cl"]); cur = W.box((0, 0, 0), (.16, .03, .50), W.light("cur", "#BFF6FF", 1.6)); cur.parent = e
    keys = []; km, kh = W.emi("km", "#0B4557", .8, W.BLACK, base=.35, fres=.6), W.light("kh", "#FF8A2A", 2.6)
    for j in range(4):
        for i in range(11): k = W.box((0, 0, 0), (.27, .27, .10), kh if (i, j) in ((3, 1), (6, 2), (8, 0), (5, 1), (2, 2), (9, 1), (10, 0)) else km, .02); k.location = (-1.6 + i * .31 + j * .05, -2.5 - j * .31, .10); keys.append((k, i, j))
    hit = {(3, 1): 684, (6, 2): 688, (8, 0): 692, (5, 1): 697, (2, 2): 701, (9, 1): 706, (10, 0): 717}; n = len(tx); tm = [684, 688, 692, 697, 701, 706, 709][:n]
    def tick(f):
        shown = [o for o, t in zip(tx, tm) if f >= t]; end = f >= 720   # after ENTER the letters scramble, drawn in the edit
        for o, t in zip(tx, tm): W.key(o, f, scale=(.84,) * 3 if f >= t and not end else (0, 0, 0))
        x = V(shown[-1]["home"]).x - .40 if shown else 1.20; W.key(cur, f, location=(max(-1.32, x), -.07, -.06), scale=(1, 1, 1) if ((f // 6) % 2 or 684 <= f < 712) and not end else (0, 0, 0))
        for k, i, j in keys: q = hit.get((i, j)); W.key(k, f, location=(k.location.x, k.location.y, .10 - (.07 * W.bump(f, q, 2) if q else 0)))
    c["tick"] = tick; lid(W, c, 712, 726); c["mark"] = lambda f: {k: e.matrix_world @ V((x * (w / 2 - .05), -.05, z)) for k, x, z in (("tl", -1, h / 2 - .20), ("tr", 1, h / 2 - .20), ("br", 1, -h / 2 + .05), ("bl", -1, -h / 2 + .05))}
    c["cam"] = move(W, 678, 737, (.7, -9.6, 2.3), (0, -6.4, 1.95), (0, -.5, 1.9), (0, 0, 1.95), (35, 35), roll=(-.05, 0), ease=lambda t: t * t * (3 - 2 * t))


def chrome(W, z0, z1):   # painted chrome: sky, horizon, ground, hot rim. Needs no lights
    m = W.blank("chrome"); n = W.N(m); o, e, r = n.new("OutputMaterial"), n.new("Emission"), n.new("ValToRGB"); x = n.new("SeparateXYZ"); n.link(n.new("NewGeometry").outputs["Position"], x.inputs[0]); mr = n.new("MapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = z0, z1
    g = n.new("NewGeometry"); s = n.new("SeparateXYZ"); n.link(g.outputs["Normal"], s.inputs[0]); n.link(n.math("ADD", x.outputs[2], n.math("MULTIPLY", s.outputs[0], .30)), mr.inputs[0]); n.link(mr.outputs[0], r.inputs[0]); cr = r.color_ramp
    for p, h in ((.0, "#FF7A1C"), (.18, "#E9C39A"), (.40, "#6E4229"), (.47, "#120A0C"), (.52, "#DDEAF0"), (.78, "#7FA3B6"), (1.0, "#F2FAFF")):
        q = cr.elements[0] if p == 0 else cr.elements[1] if p == 1 else cr.elements.new(p); q.color = (*W.lin(h), 1)
    n.link(r.outputs[0], e.inputs[0]); e.inputs[1].default_value = .62; n.link(e.outputs[0], o.inputs[0]); n.paint(W.BLACK); return m


def s_boss(W, c):
    S1, S2 = 1.62, 1.34; a = W.words("مدبّر", S1, (0, .9, 4.15), chrome(W, 3.8, 6.0), .24, 1.2); b = W.words("البيت", S2, (0, -1.7, .42), chrome(W, .25, 1.75), .20, 1.15); R = random.Random(2); sp = []
    hot = W.light("hot", "#FF7A1C", 4, W.BLACK); W.box((0, -1.2, .02), (12, .05, .03), hot); W.box((0, .95, 3.96), (3.4, .03, .02), hot)
    for i in range(150): o = W.box((0, 0, 0), (R.uniform(.02, .06), .01, R.uniform(.02, .06)), hot); sp.append((o, V((R.uniform(-2.8, 2.8), R.uniform(-2.5, 2), 0)), R.uniform(1.5, 8.5), R.uniform(-3, 3)))
    holo = W.light("holo", "#4FE6FF", 1.1, W.BLACK); hp = bpy.data.objects.new("hp", None); W.sc.collection.objects.link(hp); K = 1.85
    for o in list(W.z.shades.children_recursive):   # a sign made of light, over the name
        if o.type == "EMPTY" or o.name.startswith(("temple", "stud", "glass")): continue
        q = o.copy(); q.data = o.data.copy(); q.data.materials.clear(); q.data.materials.append(holo); W.sc.collection.objects.link(q); q.parent = hp; q.matrix_parent_inverse = Matrix(); q.matrix_basis = Matrix.Translation((0, .6, -2.18)); q.animation_data_clear(); q.hide_render = False
        if o.name.startswith("box"): q.matrix_basis = Matrix.Translation((0, .55, -2.18))
    def tick(f):
        for o in a + b: s = S1 if o in a else S2; t = W.back(f, 738 + o["k"], 743 + o["k"], 1.5); W.key(o, f, scale=(s, s * max(.001, t), s))
        t = (f - 737) / 30; on = f in (752, 755) or f >= 758; W.key(hp, f, location=(0, .5, 6.75), scale=(K,) * 3 if on else (0, 0, 0))
        for o, h, v, w in sp: W.key(o, f, location=h + V((w * t * .3, 0, max(.02, v * t * 1.5 - 1.2 * t * t))), rotation_euler=(w * t * 4, v * t * 3, 0))
    c["tick"] = tick; c["cam"] = move(W, 738, 766, (0, -8.8, 1.2), (0, -10.0, 1.5), (0, 0, 2.9), (0, 0, 3.05), (36, 36)); lid(W, c, 750); c["pose"] = lambda f, p: p.update(squash=p["squash"] + W.spring(f, 738, .12))


# ------------------------------------------------------------------------------------------------ projector and finale
SCREEN = ((-1.75, 4.6, 9.3), (3.75, 1.7, 9.3), (3.75, 1.7, 3.0), (-1.75, 4.6, 3.0))   # tl, tr, br, bl
def s_proj(W, c):   # his eyes are the lamp
    fl = W.mat("pfl", "#0B0A0C", .10, coat=.8, bump=(7, .05)); W.mesh("floor", *W.FLOOR, fl); W.plane("bk", 40, 40, W.mat("void", "#050405", .9), (0, 9, 5)); X, Y = -1.25, -1.4
    W.area((-4.2, 1.4, 4), (X, Y, 2), 420, "#FF3A2A", 1.0, only=W.only); W.area((-3.6, -5, 4.6), (X, Y, 2), 70, "#FFC9A8", 1.4, only=W.only); W.area((2.4, 1.6, 4.6), (X, Y, 2.1), 300, "#DDEBFF", 1.6, only=W.only)
    fm = W.mat("sframe", "#16171A", .3, metal=.6); q = [V(p) for p in SCREEN]
    for a, b in zip(q, q[1:] + q[:1]): W.neonline("sf", [a, b], .035, fm)
    lm = W.light("lampeye", "#FFF6E0", 26)
    for s in (-1, 1): y0 = -(math.sqrt(1.69 - .16) - .355) - .05; o = W.box((s * .40, y0, 2.17), (.38, .006, .25), lm); W.attach(o, W.z.shades)
    W.z.root.location.y = Y
    c["pose"] = lambda f, p: p.update(x=X, turn=.95, nod=-.20)
    c["tick"] = lambda f: W.key(W.z.root, f, location=(X, Y, 0))
    c["mark"] = lambda f: dict(zip(("tl", "tr", "br", "bl"), SCREEN))
    c["cam"] = move(W, 623, 677, (.2, -10.6, 2.5), (-.05, -10.0, 2.6), (.45, 0, 4.0), (.4, 0, 3.95), (30, 30), 5.6, (X, Y, 2.1), ease=lambda t: t)


def s_lift(W, c):   # everything drops, the shades do not
    only_shades(W); eyes_too(W); W.plane("bk", 40, 40, W.mat("red", "#7A050A", .8), (0, 5, 2)); W.spot((0, -4, -2.5), (0, 5, 1.6), 1100, "#FF3A2A", 70, .6, 1); W.area((-2.8, -4, 4.4), (0, 0, 2.1), 330, "#FFF4EA", 1.0); W.area((3, 1.6, 3), (0, 0, 2.1), 420, "#FF4A30", 1.0)
    c["cam"] = path(W, [(814, STILL[0], STILL[1], 38, 0), (817, STILL[0], STILL[1], 38, 0), (823, (3.2, -3.4, 2.6), (0, -.2, 2.25), 42, -.08)], k=0)
    c["pose"] = lambda f, p: p.update(z=.16 * W.ramp(f, 815, 820), sway=0, squash=0, look=0, lid=.15)


def s_temple(W, c):   # the arm of the shades carries the line
    W.plane("bk", 30, 30, W.mat("red", "#6E070C", .75), (-6, 0, 2), math.pi / 2); gl, gd, dm = W.mat("arm", "#050607", .16, coat=1), W.mat("eng", "#FFD98A", .24, metal=1, emit=.22), W.mat("engd", "#3A3020", .35, metal=1)
    for m in bpy.data.materials:   # skin like fine leather, close enough to touch
        if m.name.startswith(("skin", "mint")):
            n = W.N(m); v = n.new("TexVoronoi", feature="SMOOTH_F1"); v.inputs["Scale"].default_value = 46; q = n.new("TexCoord"); n.link(q.outputs["Object"], v.inputs["Vector"]); n.bump(v.outputs["Distance"], .55, .016)
    W.attach(W.box((.955, -.03, 2.30), (.05, 1.40, .25), gl, .022), W.z.shades)
    for y in (-.60, -.64): W.attach(W.box((.985, y, 2.30), (.02, .02, .17), gd, .004), W.z.shades)
    for o in W.z.shades.children:
        if o.name.startswith("temple") and o.data.splines[0].bezier_points[0].co.x > 0: o.hide_render = True
    for s in (-1, 1):
        for o in (W.z.arms[s], *W.z.hands[s].children_recursive): o.hide_render = True
    SZ = .200; put = lambda m, x: W.words("النظارة ما تنشال", SZ, (x, .02, 2.232), m, .006, 1.06, bevel=.0012, yrot=math.pi / 2); tx, dk = put(gd, .986), put(dm, .981); tx.sort(key=lambda o: -V(o["home"]).y)
    for o in tx + dk: W.attach(o, W.z.shades)
    W.area((3.4, -2.4, 5.2), (.8, 0, 2.5), 260, "#FFE9D0", .7); W.area((4.6, .9, 3.0), (.98, 0, 2.3), 60, "#FFF2E0", 1.0); W.area((2.2, 3.0, 3.6), (.8, 0, 2.4), 170, "#FF3A22", .9); W.area((-2, -1.6, 4.4), (.5, 0, 2.6), 240, "#FF4A30", 1.0); W.spot((2.6, 0, .4), (-6, 0, 2.6), 700, "#FF3A30", 74, .5, 1)
    sw = W.area((3.2, -2, 2.6), (.95, 0, 2.3), 50, "#FFFFFF", .2); hot = W.light("spk", "#FFC860", 16); R = random.Random(8); sp = [(W.ell("sp", (0, 0, 0), (1, 1, 1), hot, seg=8), R.randrange(len(tx)), R.uniform(-.5, .5), R.uniform(.2, 1.1), R.uniform(.2, .9)) for _ in range(70)]; h0 = [V(o["home"]) for o in tx]
    on = lambda k: 826 + k * 1.7
    def tick(f):
        W.key(sw, f, location=(3.2, W.mix(-2.4, 2.4, W.ramp(f, 854, 869)), 2.7))
        for k, o in enumerate(tx): t = W.back(f, on(k), on(k) + 4, 1.8); W.key(o, f, scale=(SZ * max(.0, t),) * 3 if f >= on(k) else (0, 0, 0))
        for o, k, vy, vz, vx in sp: t = (f - on(k) - 1) / 30; s = .007 * max(0, 1 - t / .5) if t > 0 else 0; W.key(o, f, location=h0[k] + V((vx * t + .03, vy * t, .05 + vz * t - 2.2 * t * t)), scale=(s,) * 3)
    c["tick"] = tick; c["pose"] = lambda f, p: p.update(lid=.3, sway=0, squash=0); c["mark"] = lambda f: {"pen": h0[max(0, min(len(tx) - 1, int((f - 826) / 1.7)))] + V((.01, 0, .07))}
    c["cam"] = move(W, 823, 870, (4.55, -.30, 2.46), (4.25, .02, 2.42), (.9, -.04, 2.34), (.9, -.01, 2.33), (50, 50), 4, (.98, 0, 2.3), roll=(.05, -.03), ease=lambda t: 1 - (1 - t) ** 3)


ENDCAM = ((0, -5.35, 1.75), (0, 0, 1.66), 34)
def s_end(W, c):
    only_shades(W); eyes_too(W); W.plane("bk", 40, 40, W.mat("red", "#7A050A", .8), (0, 5, 2)); W.spot((0, -4, -2.5), (0, 5, 1.2), 1300, "#FF3A2A", 70, .6, 1); W.area((-2.8, -4, 4.4), (0, 0, 2.1), 330, "#FFF4EA", 1.0); W.area((3, 1.6, 3), (0, 0, 2.1), 420, "#FF4A30", 1.0)
    st = W.area((-3, -3.4, 2.9), (0, -.9, 2.15), 200, "#FFFFFF", .4); gd = W.mat("eg", "#F6CB70", .2, metal=1, emit=.10); tx = W.words("زاد", 1.12, (0, -.7, .62), gd, .10, 1.15)
    c["cam"] = move(W, 871, 900, (.25, -4.9, 1.85), ENDCAM[0], (0, 0, 1.75), ENDCAM[1], (34, ENDCAM[2]), 3.2)
    c["pose"] = lambda f, p: p.update(turn=W.mix(1.5, 0, 1 - (1 - min(1, max(0, (f - 871) / 14))) ** 3), sway=0, squash=0, look=0, lid=.15, blink=1 if f in (891, 892) else .5 if f in (890, 893) else 0)
    c["tick"] = lambda f: (W.key(st, f, location=(W.mix(-2.8, 2.8, W.ramp(f, 878, 896)), -3.4, 2.9)), [W.key(o, f, scale=(1.12 * max(.001, W.back(f, 877 + 2 * (2 - o["k"]), 884 + 2 * (2 - o["k"]), 1.7)),) * 3) for o in tx])


def icons():   # the house talks: light, water, power, shopping, door, network. Line drawings about one unit high
    arc = lambda x, z, r, a, b, n=14: [(x + r * math.cos(math.radians(a + (b - a) * i / n)), z + r * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]
    return {"bolt": [([(.10, .5), (-.24, -.06), (0, -.06), (-.10, -.5), (.24, .08), (.02, .08)], True)], "drop": [([(0, .5), *arc(0, -.14, .30, 25, -205)], True)],
            "bulb": [(arc(0, .12, .30, -60, 240), False), ([(-.13, -.16), (-.13, -.40), (.13, -.40), (.13, -.16)], False)], "lock": [([(-.28, -.42), (.28, -.42), (.28, .06), (-.28, .06)], True), ([(.18, .06), *arc(0, .20, .18, 0, 180), (-.18, .06)], False)],
            "cart": [([(-.46, .32), (-.30, .32), (-.18, -.16), (.28, -.16), (.38, .18), (-.26, .18)], False), (arc(-.10, -.34, .06, 0, 360), True), (arc(.20, -.34, .06, 0, 360), True)], "wifi": [(arc(0, -.30, .20, 45, 135), False), (arc(0, -.30, .42, 45, 135), False), (arc(0, -.30, .64, 45, 135), False), (arc(0, -.28, .05, 0, 360), True)]}


def s_card(W, c):   # the shades stayed, the house lights up around him
    neon, warm = W.emi("neon", "#35FFB0", 7), W.emi("warm", "#FFC566", 6); H = 1.3; X, Z1, Z2 = 1.80, 3.05, 4.62; lines = []
    lines.append((W.neonline("house", [(-X, H, .02), (-X, H, Z1), (-X - .28, H, Z1 - .22), (0, H, Z2), (X + .28, H, Z1 - .22), (X, H, Z1), (X, H, .02)], .040, neon), 902, 911))
    for i, (n, x, z) in enumerate((("bolt", -2.52, 3.15), ("drop", -2.60, 2.05), ("bulb", -2.52, .95), ("wifi", 2.52, 3.15), ("cart", 2.60, 2.05), ("lock", 2.52, .95))):
        f0 = 908 + (i % 3) * 3 + (i // 3) * 1.5; lines.append((W.neonline("wire", [(math.copysign(X, x), H, z), (x - math.copysign(.34, x), H, z)], .008, neon), f0, f0 + 4))
        for pts, cy in icons()[n]: lines.append((W.neonline("ico", [(x + a * .52, H, z + b * .52) for a, b in pts] + ([(x + pts[0][0] * .52, H, z + pts[0][1] * .52)] if cy else []), .017, warm), f0 + 2, f0 + 8))
    gold = W.mat("tg", "#F8D07A", .2, metal=1, emit=.10); cream = W.mat("tc", "#FFF6E2", .4, emit=.30); A = W.words("البيت الذكي", .98, (0, .9, 4.98), gold, .14, 1.15); B = W.words("أول وكيل ذكي لبيتك", .50, (0, -2.2, .03), cream, .05, 1.1)
    bt = W.pivot("btn", (0, 0, 0)); face = W.mat("bface", "#2FE39C", .3, coat=.6, emit=.55); dark = W.mat("bdark", "#03130C", .6); pill = W.box((0, 0, 0), (2.56, .16, .56), face, .10); pill.modifiers["b"].segments = 6; pill.parent = bt
    for o in W.words("حمّل تطبيق زاد", .345, (-.17, -.085, -.085), dark, .010, 1.1, bevel=0): o.parent = bt
    for q in (W.box((.98, -.085, .05), (.055, .02, .17), dark), W.mesh("arr", [(.86, -.095, .02), (1.10, -.095, .02), (.98, -.095, -.12)], [(0, 2, 1)], dark, False), W.box((.98, -.085, -.165), (.26, .02, .04), dark)): q.parent = bt
    ring = W.neonline("ring", [(sx * 1.36 + .30 * math.cos(a), 0, .30 * math.sin(a)) for sx, a0 in ((1, -90), (-1, 90)) for a in [math.radians(a0 + 180 * i / 10) for i in range(11)]], .014, W.emi("ringm", "#B8FFE4", 6), True); ring.parent = bt
    ar = [(0, 0), (0, -.40), (.10, -.31), (.18, -.47), (.26, -.43), (.18, -.28), (.31, -.27)]; cu = W.pivot("cursor", (0, 0, 0))
    for k, y, m in ((1.0, 0, W.mat("cw", "#FFFFFF", .4, emit=.8)), (1.0, .03, W.mat("ck", "#04110B", .5))):
        o = W.mesh("cur", [(x * k, y, z_ * k) for x, z_ in ar], [tuple(range(7))[::-1]], m, False); o.parent = cu
        if y: s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = .02; o.scale = (1.22, 1, 1.18); o.location = (-.035, 0, .035)
    B.sort(key=lambda o: o["cl"]); word = [0, *[i for i, ch in enumerate("أول وكيل ذكي لبيتك") if ch == " "]]; at = [930, 934, 938, 942]
    def tick(f):
        for o, a, b in lines: v = W.ramp(f, a, b); W.key(o.data, f, bevel_factor_end=v); W.key(o, f, scale=(1, 1, 1) if v > .01 and f not in (904, 907) else (0, 0, 0))
        for o in A: t = W.back(f, 906 + (9 - o["k"]) * 1.2, 913 + (9 - o["k"]) * 1.2, 1.7); W.key(o, f, scale=(.98 * max(.001, t),) * 3)
        for o in B: i = sum(o["cl"] >= w for w in word) - 1; t = W.back(f, at[i], at[i] + 8, 1.3); W.key(o, f, location=V(o["home"]) + V((0, -.5 * (1 - t), 0)), scale=(.50 * max(.001, t),) * 3)
        t = W.back(f, 956, 964, 1.8); press = 1 - .08 * W.bump(f, 981.5, 1.6) + .05 * W.bump(f, 985, 2); W.key(bt, f, location=(0, -3.55, .32), scale=(max(.001, t) * press,) * 3)
        g = W.ramp(f, 981, 993); W.key(ring, f, scale=(1 + .35 * g, 1, 1 + .9 * g) if 981 <= f < 993 else (0, 0, 0))
        t = W.ramp(f, 968, 980); w = 1 - .16 * W.bump(f, 981, 1.4); W.key(cu, f, location=V((2.0, -4.3, -.9)).lerp(V((.42, -4.0, .30)), 1 - (1 - t) ** 2), scale=(w,) * 3 if f >= 966 else (0, 0, 0))
    c["tick"] = tick; grip = rig.shade_grip(0, 1)
    def pose(f, p):
        a, b = W.ramp(f, 914, 922) * (1 - W.ramp(f, 934, 943)), W.ramp(f, 958, 970) * (1 - W.ramp(f, 994, 1006)); r = V(p["armR"]).lerp(V(tuple(grip)) + V((.06, -.05, -.10)), a).lerp(V((.80, -1.25, 1.05)), b); jump = W.ramp(f, 982, 987) * (1 - W.ramp(f, 987, 992))
        p.update(armR=tuple(r), pointR=tuple(V((.15, -.1, -1)).lerp(V((-.35, -.1, 1)), a).lerp(V((-.25, -.75, -.60)), b)), palmR=tuple(V((-1, .3, 0)).lerp(V((-.4, .9, 0)), a).lerp(V((-.7, .2, -.5)), b)), look=.10 * math.sin((f - 901) / 24) * (1 - b) - .10 * b, nod=.10 * W.bump(f, 926, 4) + .12 * b, tilt=.05 * a,
                 z=.16 * jump, squash=p["squash"] + W.spring(f, 992, .08) + W.spring(f, 901, .06), smile=1, grin=.7 * W.ramp(f, 980, 986))
    c["pose"] = pose; c["mark"] = lambda f: {"btn": (0, -3.6, .32), "roof": (0, H, Z2)}
    c["cam"] = path(W, [(901, *ENDCAM, 0), (913, (0, -10.0, 3.0), (0, 0, 1.52), 35.5, 0), (926, (0, -10.4, 3.2), (0, 0, 1.45), 36, 0), (1020, (0, -9.9, 3.1), (0, 0, 1.47), 36, 0)], stop=3.6, foc=lambda f: V(FACE).lerp(V((0, -2.0, 1.6)), W.ramp(f, 901, 940)))

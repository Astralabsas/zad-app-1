"""Staging per shot: camera(f) -> (loc, aim, lens, fstop, focus point, roll), pose(f, p), props, tick(f). W is the worlds module."""
import json, math, random
from mathutils import Vector as V, Euler, Matrix
import bpy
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


def only_shades(W, extra=()):
    keep = {o for o in W.z.shades.children_recursive} | set(extra)
    for o in W.z.root.children_recursive:
        if o.type != "EMPTY" and o not in keep: o.hide_render = True


def shadow_eyes(W, light, wall, m):   # where the lens light would fall inside his giant shadow
    for s in (-1, 1):
        q = []
        for a in range(24):
            t = math.tau * a / 24; cx, sx = math.cos(t), math.sin(t); p = V((s * .40 + .25 * math.copysign(abs(cx) ** .5, cx), -.75, 2.17 + .17 * math.copysign(abs(sx) ** .5, sx) - s * .02 * cx))
            k = (wall - light[1]) / (p.y - light[1]); q.append(V(light) + (p - V(light)) * k)
        o = W.mesh("eye", [(v.x, wall - .02, v.z) for v in q], [tuple(range(24))], m, False); o.visible_diffuse = False
        e = V(light) + (V((s * .40 + .04, -.75, 2.16)) - V(light)) * ((wall - light[1]) / (-.75 - light[1]))
        W.box((e.x, wall - .05, e.z), (.26, .01, .26), W.ink("pup", W.BLACK) if W.INK else W.mat("pup", "#150002", .8))


# ------------------------------------------------------------------------------------------------ red world
def s_open(W, c):
    st = W.area((-3, -3.4, 2.9), (0, -.9, 2.15), 420, "#FFF6EE", .5)      # a strip that wipes across the lenses
    c["cam"] = move(W, 1, 27, (.05, -3.3, 2.05), (-.35, -4.5, 2.0), (0, 0, 2.17), (0, 0, 2.0), (36, 36), 2.0)
    lights = [o for o in bpy.data.objects if o.type == "LIGHT" and o is not st]; e0 = {o: o.data.energy for o in lights}
    def tick(f):
        t = W.ramp(f, 4, 13); W.key(st, f, location=(W.mix(-2.6, 2.8, W.ramp(f, 1, 24)), -3.4, 2.9))
        for o in lights: o.data.energy = e0[o] * t ** 2; o.data.keyframe_insert("energy", frame=f)
    c["tick"] = tick
    c["pose"] = lambda f, p: p.update(look=W.mix(.22, -.08, W.ramp(f, 8, 24)), nod=.05 * W.bump(f, 14, 4), lid=.2)


def s_shadow(W, c):
    for o in bpy.data.objects:
        if o.type == "LIGHT": o.data.energy *= .22
    L = (-1.1, -3.6, .75); W.spot(L, (.7, 3.6, 3.6), 2400, "#FFD9C8", 100, .015, .3); shadow_eyes(W, L, 3.45, W.light("se", "#FF2A18", 4))
    c["cam"] = move(W, 28, 41, (.7, -9.6, 1.5), (.45, -9.0, 1.6), (.55, 0, 3.0), (.5, 0, 2.95), (32, 32), 5.6)
    c["pose"] = lambda f, p: p.update(squash=p["squash"] + W.spring(f, 28, .10), look=-.12)


def s_split(W, c):
    a, b = W.words("بدلة وحدة", .82, (0, .55, 4.0), W.text_mat(), .13, 2.0), W.words("أربع عوالم", .54, (0, -1.75, .50), W.text_mat(), .09, 2.1)
    def cam(f):
        t = W.ramp(f, 78, 84) * (1 - W.ramp(f, 104, 111)); d = W.mix(W.mix(9.6, 9.0, W.ramp(f, 42, 78)), 6.6, t)
        return V((W.mix(-.25, .25, W.ramp(f, 42, 124)), -d, 1.9)) + drift(W, f), (0, 0, W.mix(2.45, 1.95, t)), 38, 2.8, FACE, 0
    c["cam"] = cam
    def tick(f):
        for o in a:
            t = W.back(f, 45 + o["k"] * 2.4, 53 + o["k"] * 2.4, 1.6); g = W.ramp(f, 77, 82); W.key(o, f, location=V(o["home"]) + V((0, 0, -.9 * (1 - t) + 1.2 * g)), scale=(.82, .82 * t * (1 - g), .82) if t * (1 - g) > .02 else (0, 0, 0))
        for o in b:
            t = W.back(f, 81 + o["k"] * 1.6, 88 + o["k"] * 1.6, 1.8); W.key(o, f, location=V(o["home"]) + V((0, 0, -.8 * (1 - t))), scale=(.54, .54 * t, .54) if t > .02 else (0, 0, 0))
    c["tick"] = tick; blinkled(W, c, 70)
    c["pose"] = lambda f, p: p.update(look=.10 * math.sin((f - 42) / 26), nod=.06 * W.bump(f, 82, 3), squash=p["squash"] + W.spring(f, 82, .06))


def blinkled(W, c, *at):
    on = W.WORLD in ("ink", "cyber"); c["led"] = lambda f: (.12 if any(abs(f - a) < 2 for a in at) else 1) if on else 0


def s_still(W, c):
    c["cam"] = lambda f: (V((0, -8.2, 1.95)), (0, 0, 1.95), 38, 2.8, FACE, 0)


def s_shard(W, c):
    c["cam"] = move(W, 125, 139, (.25, -5.2, 1.7), (-.15, -4.0, 1.85), (0, 0, 2.0), (0, 0, 2.1), (36, 36), 2.0, roll=(-.02, .14))
    c["pose"] = lambda f, p: p.update(tilt=.10 * W.ramp(f, 126, 136), look=-.18, lid=.3)


# ------------------------------------------------------------------------------------------------ comic world
def s_iface(W, c):
    c["cam"] = move(W, 140, 156, (.1, -3.7, 2.15), (0, -3.3, 2.15), (0, 0, 2.15), (0, 0, 2.15), (34, 34)); c["pose"] = lambda f, p: p.update(look=.05)


def s_istep(W, c):
    tk = W.words("تِك", .95, (-.95, -1.1, .30), W.text_mat(), .10, 1.5)
    c["cam"] = move(W, 157, 179, (.55, -4.6, .42), (.35, -4.2, .45), (-.1, 0, .95), (-.1, 0, .95), (30, 30), roll=(.05, .03))
    c["pose"] = lambda f, p: p.update(z=.55 * (1 - W.ramp(f, 157, 161)) if f < 161 else 0, squash=W.spring(f, 161, .16), x=.35)
    c["tick"] = lambda f: [W.key(o, f, scale=(.95 * W.back(f, 160, 165, 2.4),) * 3) for o in tk]


def s_iwide(W, c):
    tk = W.words("تاك", 1.05, (.55, -1.4, .35), W.text_mat(), .10, 1.5)
    c["cam"] = move(W, 180, 199, (.5, -8.2, 1.1), (.3, -7.7, 1.2), (.05, 0, 2.2), (.05, 0, 2.2), (36, 36), roll=(-.05, -.03))
    c["pose"] = lambda f, p: p.update(squash=W.spring(f, 180, .16), x=-.25, look=.1)
    c["tick"] = lambda f: [W.key(o, f, scale=(1.05 * W.back(f, 180, 185, 2.4),) * 3) for o in tk]


def s_istrip(W, c):   # a film reel of himself around the big shades
    col = W.only; col.instance_offset = (0, 0, -50); rr = 3.3; ringp = W.pivot("reel", (0, 0, 0))
    W.area((-3, -6, 7), (0, 0, 1), 1500, "#FFFFFF", .5)
    def inst(at, s, rz, par=None):
        e = bpy.data.objects.new("inst", None); e.instance_type, e.instance_collection = "COLLECTION", col; bpy.context.scene.collection.objects.link(e); e.location, e.scale, e.rotation_euler = at, (s,) * 3, (0, 0, rz); e.parent = par; return e
    for i in range(8): a = math.tau * i / 8; inst((rr * .9 * math.sin(a), -rr * .9 * math.cos(a), .12), .52, a, ringp)
    big = inst((0, 0, -.9), 1.0, 0); m, w = W.ink("film", W.BLACK), W.ink("hole", W.SHINE)
    for z0, z1 in ((0, .22), (1.85, 2.07)):
        o = W.grid("band", lambda u, v: V((rr * math.sin(math.tau * u), -rr * math.cos(math.tau * u), z0 + (z1 - z0) * v)), 96, 2, m, True); o.parent = ringp
        for i in range(56): b = W.box((0, 0, 0), (.16, .03, .11), w); a = math.tau * i / 56; b.location, b.rotation_euler = ((rr + .01) * math.sin(a), -(rr + .01) * math.cos(a), (z0 + z1) / 2), (0, 0, a); b.parent = ringp
    for i in range(8): b = W.box((0, 0, 0), (.05, .03, 2.0), w); a = math.tau * (i + .5) / 8; b.location, b.rotation_euler = (rr * math.sin(a), -rr * math.cos(a), 1.03), (0, 0, a); b.parent = ringp
    c["cam"] = move(W, 200, 237, (0, -11.5, 6.2), (0, -7.2, 1.15), (0, 0, 1.6), (0, 0, 1.1), (36, 36), ease=lambda t: t * t * (3 - 2 * t))
    c["pose"] = lambda f, p: p.update(z=-50)
    c["tick"] = lambda f: (W.key(ringp, f, rotation_euler=(0, 0, .055 * (f - 200))), W.key(big, f, location=(0, 0, -.9 + .05 * math.sin(f / 6)), scale=(1 - W.ramp(f, 222, 232),) * 3))


def s_ispot(W, c):
    for o in list(bpy.data.objects):
        if o.type == "LIGHT" or o.name.startswith(("post", "lamp")): o.hide_render = True
        elif o.name.startswith("box") and o.parent is None: o.hide_render = True
    L = (-.9, -4.2, .8); W.spot(L, (.5, 4.4, 3.7), 5200, "#FFFFFF", 62, .01, .22); W.area((-4.2, -5, 4.6), (0, 0, 1.9), 900, "#FFFFFF", .5, only=W.only); shadow_eyes(W, L, 4.4, W.ink("se", W.SHINE))
    c["cam"] = move(W, 238, 254, (.3, -12.5, 1.6), (.3, -11.6, 1.7), (.35, 0, 3.3), (.35, 0, 3.2), (34, 34)); blinkled(W, c, 247)


def s_izoom(W, c):
    c["cam"] = move(W, 255, 275, (0, -7.6, 2.0), (.42, -1.55, 2.17), (0, 0, 2.05), (.42, 0, 2.17), (36, 36), ease=lambda t: t ** 2.2)


# ------------------------------------------------------------------------------------------------ the safe
def turn_dial(W, f): W.key(W.dial, f, rotation_euler=(-.10, 1.9 * W.ramp(f, 276, 284) - 1.1 * W.ramp(f, 284, 291) + .5 * W.ramp(f, 305, 313), 0))
def s_dial(W, c):
    c["cam"] = move(W, 276, 290, (.25, -2.45, 1.1), (-.35, -2.75, 1.0), (0, -1, 1.04), (.05, -1, 1.10), (40, 36), 2.8, (0, -1.1, 1.02), roll=(-.12, .05)); c["tick"] = lambda f: turn_dial(W, f)


def s_tunnel(W, c):
    st, dk = W.mat("tun", "#33415A", .3, metal=.9), W.mat("tun2", "#10151E", .35, metal=.8)
    for i, (y, r) in enumerate(((-7.2, 2.6), (-6.7, 2.45), (-6.2, 2.3))): W.disc(r + 1.4, .5, dk if i % 2 else st, (0, y, 2.2), r, bevel=.05)
    for i in range(24): a = math.tau * i / 24; W.ell("tb", (2.95 * math.cos(a), -7.5, 2.2 + 2.95 * math.sin(a)), (.11,) * 3, st, seg=16)
    W.area((0, -9.5, 5), (0, -7, 2.2), 260, "#8FB4FF", 2)
    c["cam"] = move(W, 291, 304, (0, -15.5, 2.0), (0, -11.2, 2.05), (0, 0, 2.2), (0, 0, 2.1), (40, 38), 4, ease=lambda t: t); c["tick"] = lambda f: turn_dial(W, f)


def s_vhero(W, c):
    c["cam"] = move(W, 305, 314, (-1.2, -5.0, 1.15), (-.9, -4.7, 1.25), (0, 0, 1.95), (0, 0, 1.95), (34, 34), 2.2, roll=(.05, .04)); c["pose"] = lambda f, p: p.update(look=-.15); c["tick"] = lambda f: turn_dial(W, f)


def s_explode(W, c):   # he opens like a watch: suit front, gears, gold
    z = W.z; gd, st = W.mat("cog", "#E0A93E", .22, metal=1), W.mat("cogs", "#C3CAD6", .25, metal=1); parts = []
    for o in list(z.torso.children_recursive):
        n = o.name.split(".")[0]
        if n == "jacket":
            me = o.data; back = o.copy(); back.data = me.copy(); W.sc.collection.objects.link(back)
            for m_, keep in ((me, -1), (back.data, 1)):
                import bmesh
                b = bmesh.new(); b.from_mesh(m_); bmesh.ops.delete(b, geom=[q for q in b.faces if (q.calc_center_median().y > .12) == (keep < 0)], context="FACES"); b.to_mesh(m_); b.free()
            parts.append((o, 1.0))
        elif n in ("lapel", "notch", "flap", "pocket", "breast", "square", "button", "tie", "knot", "pin", "bolt"): parts.append((o, {"lapel": 1.22, "notch": 1.22, "button": 1.35, "tie": 1.4, "knot": 1.45, "pin": 1.55, "bolt": 1.3}.get(n, 1.08)))
        elif n == "shirt": parts.append((o, .82))
    for o, k in zip(W.dparts, (1.75, 2.05, 2.4)): parts.append((o, k))
    for o in W.dial.children:
        if o not in W.dparts: parts.append((o, 2.05 if o.get("dial") else 2.4))
    for i, (r, k, m, t, x, zz) in enumerate(((.52, .60, gd, 18, 0, 1.12), (.42, .44, st, 14, .12, 1.05), (.46, .28, gd, 16, -.10, 1.16), (.30, .52, st, 12, -.38, .84), (.26, .36, gd, 10, .40, 1.40))):
        g = W.disc(r, .07, m, (x, -.62, zz), r * .3, teeth=t, bevel=.006); attach_t(W, g); parts.append((g, k)); g["cog"] = 1 if i % 2 else -1
        h = W.disc(r * .82, .075, W.M("cogd", "#1A1E27", .4, metal=.8), (x, -.62, zz), r * .55, bevel=0); attach_t(W, h); parts.append((h, k))
    br = W.mat("brick", "#F0B840", .24, metal=1)
    for j in range(7):
        for i in range(16):
            a = math.tau * (i + .5 * (j % 2)) / 16; b = W.box((0, 0, 0), (.25, .16, .115), br, .014); b.location, b.rotation_euler = (.62 * math.sin(a), -.62 * math.cos(a), .70 + j * .13), (0, 0, a); attach_t(W, b)
    home = [(o, k, o.location.copy()) for o, k in parts]
    def tick(f):
        e = W.back(f, 316, 327, .9) + .10 * W.ramp(f, 327, 345); e -= .0 
        for o, k, h in home:
            W.key(o, f, location=h + V((0, -1.75 * k * e, .05 * k * e)))
            if o.get("cog"): W.key(o, f, rotation_euler=(0, o["cog"] * f * .10, 0))
    c["tick"] = tick
    W.area((5, -6, 4), (0, -1.6, 1.2), 420, "#FFE7C4", 2.5)
    c["cam"] = move(W, 315, 350, (4.9, -7.9, 2.5), (5.6, -7.2, 2.7), (.0, -1.55, 1.55), (.0, -1.6, 1.5), (31, 33), 4.5, (0, -1.5, 1.4), ease=lambda t: t)


def attach_t(W, o): W.attach(o, W.z.torso)


def s_bars(W, c):
    only_shades(W); gd = W.mat("bar", "#F2B53C", .24, metal=1); R = random.Random(5)
    for k in range(9):
        y = 1.4 - k * .52
        for i in range(5):
            for x, zz in ((-1.5 + i * .75, .95 - .10 * k * .4), (-1.5 + i * .75, 3.35 + .10 * k * .4)): W.box((x + R.uniform(-.03, .03) + (k % 2) * .3, y, zz), (.68, .46, .22), gd, .03)
        for i in range(8):
            for sx in (-1, 1): W.box((sx * (1.62 + .05 * k + R.uniform(0, .06)), y + (i % 2) * .2, .95 + i * .31), (.36, .5, .25), gd, .03)
    for i in range(6):
        for j in range(8): W.box((-1.6 + i * .62 + (j % 2) * .3, 1.9, 1.0 + j * .30), (.56, .4, .24), gd, .03)
    W.area((0, .9, 2.3), (0, -3, 2.1), 130, "#FFD27A", 1.0); W.area((0, -4.4, 3.1), (0, 0, 2.1), 210, "#FFF0D0", 1.2); W.area((-1.2, -2.2, 2.9), (0, 0, 2), 60, "#FFFFFF", .3)
    c["cam"] = move(W, 351, 372, (0, -5.2, 2.2), (0, -3.7, 2.15), (0, 0, 2.15), (0, 0, 2.15), (30, 30), 2.8, ease=lambda t: t)


def s_glow(W, c):
    for o in bpy.data.objects:
        if o.type == "LIGHT": o.data.energy *= .30
    c["led"] = lambda f: W.ramp(f, 374, 377) * (.14 if 381 <= f <= 383 else 1) * (.45 if f > 386 else 1)
    c["cam"] = move(W, 373, 391, (-.5, -3.1, 2.0), (-.25, -2.9, 2.05), (0, 0, 2.15), (0, 0, 2.15), (32, 34), 2.0, roll=(.08, .05)); c["pose"] = lambda f, p: p.update(look=-.1)


def s_burst(W, c):
    c["led"] = lambda f: .4; W.area((0, -.2, 1.2), (0, -5, 1.4), 900, "#FFB04A", 1.6)
    c["cam"] = move(W, 392, 402, (.4, -7.4, 1.2), (.2, -5.6, 1.4), (0, 0, 2.0), (0, 0, 2.0), (34, 34), 3, ease=lambda t: t * t, roll=(.05, 0)); c["pose"] = lambda f, p: p.update(squash=.1 * W.ramp(f, 392, 400))


# ------------------------------------------------------------------------------------------------ the counting house
def bill(W, w=.62, h=.95, tone="cream"):
    pal = {"cream": ("#FFF3DC", "#2F3E38", "#D9772B"), "mint": ("#4FD9A0", "#0B4A34", "#FFF3DC"), "dark": ("#10130F", "#D9A23A", "#D9A23A")}[tone]; ms = [W.mat("b" + str(i) + tone, x, .55) for i, x in enumerate(pal)]; nu, nv = 13, 25
    o = W.grid("bill", lambda u, v: V(((u - .5) * w, .02 * math.cos((v - .5) * 3), (v - .5) * h)), nu, nv, ms)
    for i, q in enumerate(o.data.polygons):
        r, k = divmod(i, nu - 1); q.material_index = 1 if (r in (20, 21) and 3 <= k <= 8) or (7 <= r <= 18 and r % 2 == 0 and (1 <= k <= 6 or 9 <= k <= 10)) else 2 if r in (3, 4) and 2 <= k <= 9 else 0
    s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = .012; return o


def s_ghero(W, c):
    c["cam"] = move(W, 403, 429, (0, -8.6, 1.7), (0, -7.6, 1.75), (0, 0, 2.2), (0, 0, 2.15), (36, 36), 2.2); c["pose"] = lambda f, p: p.update(squash=p["squash"] + W.spring(f, 403, .10), look=.05 * math.sin(f / 9))


def s_bill(W, c):   # shows the bill, flips it: paid
    b = bill(W, .92, 1.42); b2 = W.pivot("bp", (0, 0, 0)); b.parent = b2; g = W.mat("paid", "#0FA968", .4); t = W.words("مدفوعة", .185, (0, .03, -.10), g, .012, 1.3, bevel=0)
    for o in t: o.parent = b2; o.rotation_euler = (math.pi / 2, 0, math.pi); h = V(o["home"]); o.location = (-h.x, .045, h.z)
    c["cam"] = move(W, 430, 468, (.1, -4.7, 1.95), (.35, -4.1, 2.0), (.32, 0, 1.98), (.34, 0, 2.0), (34, 35), 1.8, (.6, -1.2, 2.0))
    at = lambda f: V((.98, -1.52, 1.78 + .9 * (W.back(f, 432, 440, 1.3) - 1)))
    def pose(f, p):
        w = at(f); p.update(look=.12 + .2 * W.ramp(f, 432, 440), gx=.8 * W.ramp(f, 432, 438), tilt=.05, armR=(w.x + .12, w.y + .16, w.z - .62), palmR=(-.2, 1, .1), pointR=(-.1, -.1, 1), bendR=1.1)
    c["pose"] = pose; c["tick"] = lambda f: W.key(b2, f, location=at(f), rotation_euler=(.05, .10 + .03 * math.sin(f / 7), .12 + math.pi * W.back(f, 446, 454, 1.1)))


def s_spin(W, c):   # every bill of the month circles the shades
    only_shades(W); gd, dk = W.mat("sg", "#E8AF45", .22, metal=1), W.mat("sd", "#0B2A1D", .45); y = .35; C = (0, y, 2.17)
    W.disc(1.42, .08, W.mat("sun", "#C98F2E", .35, metal=1), C); W.disc(1.60, .16, gd, (0, y - .04, 2.17), 1.42); W.disc(1.30, .02, dk, (0, y - .06, 2.17), 1.02); W.disc(1.02, .03, gd, (0, y - .06, 2.17), .99); W.plane("bk", 30, 30, W.mat("void", "#04100A", .8), (0, 5, 2))
    for i in range(40): a = math.tau * i / 40; W.ell("bl", (1.51 * math.cos(a), y - .14, 2.17 + 1.51 * math.sin(a)), (.036,) * 3, W.light("bl", "#FFC76A", 9 if i % 2 else 4), seg=10)
    for i in range(36): a = math.tau * i / 36; b = W.box((0, 0, 0), (.012, .02, .5), gd); b.location, b.rotation_euler = (.62 * math.sin(a), y - .06, 2.17 + .62 * math.cos(a)), (0, a, 0)
    rings = []
    for r, n, tone, sp in ((2.10, 44, "mint", .030), (2.95, 56, "cream", -.024), (3.85, 66, "dark", .020), (4.75, 74, "cream", -.016)):
        e = W.pivot(f"rg{r}", C); proto = bill(W, .52, .82, tone); rings.append((e, sp))
        for i in range(n):
            a = math.tau * i / n; o = proto if i == 0 else proto.copy()
            if i: W.sc.collection.objects.link(o)
            o.parent = e; o.location = (r * math.sin(a), .35 - .004 * i - r * .02, r * math.cos(a)); o.rotation_euler = Euler((0, 0, .22)).to_matrix().to_euler(); o.rotation_euler = (Matrix.Rotation(a, 3, "Y") @ Matrix.Rotation(.30, 3, "Z")).to_euler()
    W.area((-3, -6, 6), (0, 0, 2), 900, "#FFE8C2", 2); W.area((4, -5, 0), (0, 0, 2), 300, "#46FFB0", 2); W.area((0, -3.5, 3.6), (0, 0, 2.1), 90, "#FFFFFF", .5)
    c["cam"] = move(W, 469, 520, (0, -9.6, 2.17), (0, -6.4, 2.17), (0, 0, 2.17), (0, 0, 2.17), (33, 33), 4, (0, -.6, 2.17), roll=(0, .10), ease=lambda t: t)
    c["tick"] = lambda f: [W.key(e, f, rotation_euler=(0, (f - 469) * sp * 1.6 + 2.2 * sp / abs(sp) * W.ramp(f, 508, 521), 0)) for e, sp in rings]


def s_allin(W, c):
    pp, ed = W.mat("card", "#FFF4DC", .5), W.mat("cedge", "#E0A93E", .25, metal=1); tx = W.mat("ct", "#10120F", .35, coat=.6); cards = []
    for i, (t, w, h, s, at, r, f0) in enumerate((("كل", 1.62, 1.75, .92, (.95, .2, 4.75), .06, 523), ("شي", 1.72, 1.75, .78, (-.92, .1, 4.66), -.07, 528), ("محسوب", 3.5, 1.45, .80, (0, -1.7, .82), .03, 534))):
        e = W.pivot("cd" + str(i), (0, 0, 0)); a = W.box((0, 0, 0), (w, .07, h), pp, .05); b = W.box((0, .02, 0), (w + .09, .06, h + .09), ed, .06); a.parent = b.parent = e
        for o in W.words(t, s, (0, -.045, -.26 * s - .06), tx, .012, 1.25, bevel=0): o.parent = e
        cards.append((e, V(at), r, f0))
    def tick(f):
        for e, at, r, f0 in cards: t = W.back(f, f0, f0 + 8, 1.5); W.key(e, f, location=at + V((0, 0, 4 * (1 - t) * (1 if at.z > 3 else -1))), rotation_euler=(.04, r + 1.2 * (1 - t), .03 * math.sin(f / 9 + r * 40)))
    c["tick"] = tick; c["cam"] = move(W, 521, 555, (-.3, -10.6, 1.8), (.1, -9.7, 1.9), (0, 0, 2.7), (0, 0, 2.65), (37, 37), 3.5)
    c["pose"] = lambda f, p: p.update(squash=p["squash"] + W.spring(f, 534, .10), tilt=.04, look=-.05)


# ------------------------------------------------------------------------------------------------ the machine
def s_cfront(W, c):
    c["cam"] = move(W, 556, 582, (0, -8.8, 1.9), (0, -7.8, 1.95), (0, 0, 2.05), (0, 0, 2.05), (36, 36)); blinkled(W, c, 566, 574)


def s_cfly(W, c):
    only_shades(W); R = random.Random(3); im = [m for m in [W.emi(f"pn{i}", x, k, W.BLACK, code=1.0, base=.12) for i, (x, k) in enumerate((("#19D0FF", .6), ("#19E08F", .8), ("#FF9A3C", .9)))]]; ps = []
    for i in range(90):
        o = W.box((0, 0, 0), (R.choice((.3, .5, .9)), .02, R.choice((.2, .3, .6))), im[0 if i % 5 else R.choice((1, 2))]); o.location = (R.uniform(-3.5, 3.5), R.uniform(-3, 5), R.uniform(-1.2, 5.6)); ps.append((o, V(o.location), R.uniform(.02, .09)))
    g = W.light("ln", "#1FA8D8", 1.2, W.BLACK)
    for i in range(34): W.box((R.uniform(-4, 4), 2, R.uniform(-2, 6)), (.012, 14, .012), g)
    c["tick"] = lambda f: ([W.key(o, f, location=h + V((0, -(f - 583) * s, 0))) for o, h, s in ps], W.key(W.z.root, f, rotation_euler=(0, 0, W.mix(1.15, -.25, W.ramp(f, 583, 599)))))
    c["cam"] = move(W, 583, 599, (.5, -4.4, 2.6), (-.2, -4.0, 2.2), (0, 0, 2.17), (0, 0, 2.17), (30, 30), ease=lambda t: t)


def s_cscreen(W, c):
    c["cam"] = move(W, 600, 622, (0, -6.4, 2.0), (-.42, -1.9, 2.17), (0, 0, 2.05), (-.42, 0, 2.17), (34, 34), ease=lambda t: 0.12 * t if t < .55 else .066 + .934 * ((t - .55) / .45) ** 2); blinkled(W, c, 606)


def s_who(W, c):
    pn, bd = W.emi("pn", "#04222C", 1.0, W.BLACK, base=.6), W.light("bd", "#63E6FF", 3); e = W.pivot("pnl", (0, 0, 0))
    for o in (W.box((0, 0, 0), (3.5, .06, 1.25), pn), W.box((0, -.03, .60), (3.5, .06, .03), bd), W.box((0, -.03, -.60), (3.5, .06, .03), bd), W.box((-1.74, -.03, 0), (.03, .06, 1.2), bd), W.box((1.74, -.03, 0), (.03, .06, 1.2), bd)): o.parent = e
    e.location = (0, -1.75, 1.0); e.rotation_euler = (-.05, 0, 0); tx = W.words("من أنا؟", .82, (0, -.07, -.22), W.light("wt", "#EFFFFF", 1.3), .02, 1.15, par=e, bevel=0); tx.sort(key=lambda o: o["cl"]); cur = W.box((0, 0, 0), (.05, .03, .72), W.light("cur", "#FF9A3C", 4)); cur.parent = e
    keys = []; km, kh = W.emi("km", "#0C5266", .8, W.BLACK, base=.35, fres=.6), W.light("kh", "#FF8A2A", 3)
    for j in range(4):
        for i in range(11): k = W.box((0, 0, 0), (.27, .27, .10), kh if (i, j) in ((3, 1), (6, 2), (8, 0), (5, 1), (2, 2), (9, 1), (10, 0)) else km, .02); k.location = (-1.6 + i * .31 + j * .05, -2.5 - j * .31, .10); keys.append((k, i, j))
    hit = {(3, 1): 684, (6, 2): 688, (8, 0): 692, (5, 1): 697, (2, 2): 701, (9, 1): 706, (10, 0): 717}; n = len(tx); tm = [684, 688, 692, 697, 701, 706, 709][:n]
    def tick(f):
        shown = [o for o, t in zip(tx, tm) if f >= t]
        for o, t in zip(tx, tm): W.key(o, f, scale=(.82,) * 3 if f >= t else (0, 0, 0))
        x = V(shown[-1]["home"]).x - .34 if shown else 1.45; W.key(cur, f, location=(max(-1.55, x), -.07, .02), scale=(1, 1, 1) if (f // 6) % 2 or 684 <= f < 712 else (0, 0, 0))
        for k, i, j in keys: h = hit.get((i, j)); W.key(k, f, location=(k.location.x, k.location.y, .10 - (.07 * W.bump(f, h, 2) if h else 0)))
    c["tick"] = tick; blinkled(W, c, 712, 726)
    c["cam"] = move(W, 678, 737, (.6, -9.4, 2.2), (0, -6.0, 2.1), (0, -.5, 1.9), (0, 0, 1.95), (35, 35), roll=(-.04, 0), ease=lambda t: t * t * (3 - 2 * t))


def chrome(W, z0, z1):   # painted chrome: sky, horizon, ground, hot rim. Needs no lights
    m = W.blank("chrome"); n = W.N(m); o, e, r = n.new("OutputMaterial"), n.new("Emission"), n.new("ValToRGB"); x = n.new("SeparateXYZ"); n.link(n.new("NewGeometry").outputs["Position"], x.inputs[0]); mr = n.new("MapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = z0, z1
    n.link(x.outputs[2], mr.inputs[0]); n.link(mr.outputs[0], r.inputs[0]); cr = r.color_ramp
    for p, h in ((.0, "#FF7A1C"), (.18, "#FFE2B8"), (.40, "#8C5A3A"), (.47, "#1B0F12"), (.52, "#F4FBFF"), (.78, "#9FC4D8"), (1.0, "#FFFFFF")):
        q = cr.elements[0] if p == 0 else cr.elements[1] if p == 1 else cr.elements.new(p); q.color = (*W.lin(h), 1)
    n.link(r.outputs[0], e.inputs[0]); n.link(e.outputs[0], o.inputs[0]); n.paint(W.BLACK); return m


def s_boss(W, c):
    a = W.words("مدبّر", 1.22, (0, .9, 4.05), chrome(W, 3.7, 5.6), .22, 1.35); b = W.words("البيت", 1.18, (0, -1.7, .45), chrome(W, .35, 1.9), .20, 1.3); R = random.Random(2); sp = []
    hot = W.light("hot", "#FF7A1C", 4, W.BLACK); W.box((0, -1.2, .02), (12, .05, .03), hot)
    for i in range(130): o = W.box((0, 0, 0), (R.uniform(.02, .07), .01, R.uniform(.02, .07)), hot); sp.append((o, V((R.uniform(-2.8, 2.8), R.uniform(-2.5, 2), 0)), R.uniform(1.5, 7.5), R.uniform(-3, 3)))
    def tick(f):
        for o in a + b: s = 1.22 if o in a else 1.18; t = W.back(f, 738 + o["k"], 743 + o["k"], 1.5); W.key(o, f, scale=(s, s * max(.001, t), s))
        t = (f - 737) / 30
        for o, h, v, w in sp: W.key(o, f, location=h + V((w * t * .3, 0, max(.02, v * t * 1.5 - 1.2 * t * t))), rotation_euler=(w * t * 4, v * t * 3, 0))
    c["tick"] = tick; c["cam"] = move(W, 738, 763, (0, -9.0, 1.3), (0, -9.9, 1.5), (0, 0, 2.65), (0, 0, 2.7), (36, 36)); blinkled(W, c, 750); c["pose"] = lambda f, p: p.update(squash=p["squash"] + W.spring(f, 738, .12))


# ------------------------------------------------------------------------------------------------ projector and finale
SCREEN = ((.1, 3.3, 1.6), (4.3, 1.2, 1.6), (4.3, 1.2, 8.6), (.1, 3.3, 8.6))
def s_proj(W, c):
    fl = W.mat("pfl", "#0B0A0C", .10, coat=.8); W.mesh("floor", [(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [(0, 1, 2, 3)], fl); W.plane("bk", 40, 40, W.mat("void", "#050405", .9), (0, 9, 5))
    W.area((-4, 2.5, 4), (-1.2, 0, 2), 420, "#FF3A2A", 1.2, only=W.only); W.area((-4, -5, 4), (-1.2, 0, 2), 60, "#FFC9A8", 2, only=W.only); W.area((2.4, 1.6, 3.6), (-1.2, 0, 2.1), 160, "#DDEBFF", 1.6, only=W.only)
    lm = W.light("lampeye", "#FFF6E0", 22)
    for s in (-1, 1): y0 = -(math.sqrt(1.69 - .16) - .355) - .05; W.attach(W.box((s * .40, y0, 2.17), (.40, .012, .26), lm, .05), W.z.shades)
    c["pose"] = lambda f, p: p.update(x=-1.35, turn=2.15, nod=-.12)
    from bpy_extras.object_utils import world_to_camera_view as w2c
    c["cam"] = move(W, 623, 677, (-1.2, -9.4, 2.5), (-.7, -8.9, 2.6), (.75, 0, 3.0), (.75, 0, 3.0), (30, 30), 5.6, (-1.3, 0, 2.1), ease=lambda t: t)


def s_temple(W, c):   # the arm of the shades carries the line
    red = W.mat("red", "#8E060C", .6); W.plane("bk", 30, 30, red, (-6, 0, 2), math.pi / 2); gl = W.mat("arm", "#07080A", .14, coat=1); gd = W.mat("eng", "#F2C45A", .18, metal=1)
    W.attach(W.box((.955, -.03, 2.30), (.05, 1.36, .23), gl, .022), W.z.shades); W.attach(W.box((.99, -.62, 2.30), (.02, .05, .15), gd, .006), W.z.shades)
    for o in W.z.shades.children:
        if o.name.startswith("temple") and o.data.splines[0].bezier_points[0].co.x > 0: o.hide_render = True
    tx = W.words("النظارة ما تنشال", .150, (.985, .02, 2.255), gd, .006, 1.25, bevel=.0012, yrot=math.pi / 2); tx.sort(key=lambda o: -V(o["home"]).y)
    for o in tx: W.attach(o, W.z.shades)
    W.area((4.2, -2.6, 4.2), (.9, 0, 2.3), 190, "#FFF2E0", 1.1); W.area((3.0, 3.2, 2.2), (.9, 0, 2.3), 120, "#FF3A22", 1.0); W.area((-2, 2, 4.4), (.6, 0, 2.4), 260, "#FF4A30", 1.2); W.spot((2.6, 0, .4), (-6, 0, 2.4), 900, "#FF4438", 80, .5, 1)
    sw = W.area((3.2, -2, 2.6), (.95, 0, 2.3), 60, "#FFFFFF", .22); hot = W.light("spk", "#FFC860", 14); R = random.Random(8); sp = [(W.ell("sp", (0, 0, 0), (1, 1, 1), hot, seg=8), R.randrange(len(tx)), R.uniform(-.5, .5), R.uniform(.2, 1.1), R.uniform(.2, .9)) for _ in range(46)]; h0 = [V(o["home"]) for o in tx]
    on = lambda k: 820 + k * 1.7
    def tick(f):
        W.key(sw, f, location=(3.2, W.mix(-2.4, 2.4, W.ramp(f, 846, 866)), 2.7))
        for k, o in enumerate(tx): t = W.back(f, on(k), on(k) + 4, 2.2); W.key(o, f, scale=(.150 * max(.0, t),) * 3 if f >= on(k) else (0, 0, 0))
        for o, k, vy, vz, vx in sp: t = (f - on(k) - 1) / 30; s = .006 * max(0, 1 - t / .5) if t > 0 else 0; W.key(o, f, location=h0[k] + V((vx * t + .03, vy * t, .05 + vz * t - 2.2 * t * t)), scale=(s,) * 3)
    c["tick"] = tick; c["pose"] = lambda f, p: p.update(lid=.3, sway=0, squash=0)
    c["cam"] = move(W, 815, 870, (4.3, -.55, 2.35), (3.75, .1, 2.33), (.9, -.05, 2.28), (.9, .02, 2.27), (32, 32), 4, (.98, 0, 2.28), ease=lambda t: 1 - (1 - t) ** 3)


def s_end(W, c):
    only_shades(W); W.plane("bk", 40, 40, W.mat("red", "#7A050A", .7), (0, 5, 2)); W.spot((0, -4, -2.5), (0, 5, 1.2), 1500, "#FF3A2A", 70, .6, 1); W.area((-2.8, -4, 4.4), (0, 0, 2.1), 330, "#FFF4EA", 1.2); W.area((3, 1.6, 3), (0, 0, 2.1), 320, "#FF4A30", 1.2)
    st = W.area((-3, -3.4, 2.9), (0, -.9, 2.15), 260, "#FFFFFF", .4); gd = W.mat("eg", "#F2B94A", .2, metal=1); tx = W.words("زاد", .95, (0, -.7, .62), gd, .08, 1.3)
    e = W.z.eyes
    for x in e:
        for o in x.children_recursive: o.hide_render = o.type != "EMPTY" and o.name.split(".")[0] not in ("ball", "iris", "pupil", "spark", "spark2")
    c["cam"] = move(W, 871, 900, (.2, -6.0, 1.75), (0, -6.6, 1.75), (0, 0, 1.62), (0, 0, 1.62), (34, 34), 3.2)
    c["pose"] = lambda f, p: p.update(turn=W.mix(1.5, 0, 1 - (1 - min(1, max(0, (f - 871) / 14))) ** 3), sway=0, squash=0, look=0, lid=.15, blink=1 if f in (891, 892) else .5 if f in (890, 893) else 0)
    c["tick"] = lambda f: (W.key(st, f, location=(W.mix(-2.8, 2.8, W.ramp(f, 878, 896)), -3.4, 2.9)), [W.key(o, f, scale=(.95 * max(.001, W.back(f, 877 + 2 * (2 - o["k"]), 884 + 2 * (2 - o["k"]), 1.7)),) * 3) for o in tx])

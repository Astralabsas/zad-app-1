"""«النظارة ما تنشال»: one actor, one pose, five material worlds. blender -b -P worlds.py -- OUT --shot split --world noir --frames 60,100 [--pct 50] [--samples 16]
Files: OUT/<shot>_<world>_<frame>_<rgb|paint|lit|nrm>.png. post.py inks, glows, slices and joins them."""
import bpy, math, os, sys, json, random
bpy.ops.wm.read_factory_settings(use_empty=True)
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + "/../alive"]
from mathutils import Vector, Matrix, Euler, noise
import rig
from rig import lin, mat, mesh, grid, solid, ell, tube, pivot, attach, smooth, P
from shots import SHOTS, BEAT

A = sys.argv[sys.argv.index("--") + 1:]
opt = lambda k, d: A[A.index(k) + 1] if k in A else d
OUT, SHOT, WORLD, spec = A[0], opt("--shot", "split"), opt("--world", "noir"), opt("--frames", "60")
sc = bpy.context.scene; FPS = sc.render.fps = 30
random.seed(7); V = Vector
F0, F1 = SHOTS[SHOT]["range"]
frames = list(range(int(spec.split("-")[0]), int(spec.split("-")[1]) + 1)) if "-" in spec else [int(v) for v in spec.split(",")]
near = sorted({min(max(g, F0), F1) for f in frames for g in (f - 1, f, f + 1)})
INK, CYB = WORLD == "ink", WORLD == "cyber"
MINT, PAPER, BLACK = (0, 1, 0), (1, 1, 1), (0, 0, 0)      # paint pass: green = accent, white = paper, black = ink
GL = json.load(open(HERE + "/glyphs.json"))

mix = lambda a, b, t: a + (b - a) * t
ramp = lambda f, a, b: smooth((f - a) / (b - a))
bump = lambda f, c, w: math.exp(-((f - c) / w) ** 2)
def back(f, a, b, o=1.7):
    t = min(max((f - a) / (b - a), 0), 1) - 1
    return 1 + (o + 1) * t ** 3 + o * t * t
def spring(f, a, amp, freq=17, damp=7):
    t = (f - a) / FPS
    return amp * math.exp(-damp * t) * math.cos(freq * t) if t >= 0 else 0.0


# ---------------------------------------------------------------- materials
class N:   # tiny node helper
    def __init__(s, m): s.nt = m.node_tree; s.b = s.nt.nodes.get("Principled BSDF")
    def new(s, t, **k):
        n = s.nt.nodes.new("ShaderNode" + t)
        for a, v in k.items(): setattr(n, a, v)
        return n
    def link(s, a, b): s.nt.links.new(a, b); return b
    def math(s, op, a, b=None):
        n = s.new("Math", operation=op)
        for i, v in enumerate((a, b)):
            if v is None: continue
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: s.link(v, n.inputs[i])
        return n.outputs[0]
    def mixc(s, f, a, b):
        n = s.new("MixRGB")
        for i, v in enumerate((f, a, b)):
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            elif isinstance(v, tuple): n.inputs[i].default_value = (*v, 1)[:4]
            else: s.link(v, n.inputs[i])
        return n.outputs[0]
    def polar(s):   # (angle round the body, height)
        x = s.new("SeparateXYZ"); s.link(s.new("TexCoord").outputs["Object"], x.inputs[0])
        return s.math("ARCTAN2", x.outputs[0], s.math("MULTIPLY", x.outputs[1], -1)), x.outputs[2]
    def stripes(s, n=44, w=.09):
        a, _ = s.polar(); return s.math("LESS_THAN", s.math("FRACT", s.math("ADD", s.math("MULTIPLY", a, n / math.tau), 50.5)), w)
    def code(s, sx=3.2, sz=1.1):
        a, h = s.polar(); c = s.new("CombineXYZ"); s.link(s.math("MULTIPLY", a, sx / math.tau), c.inputs[0]); s.link(s.math("MULTIPLY", h, sz), c.inputs[1])
        t = s.new("TexImage", image=bpy.data.images.load(HERE + "/code.png", check_existing=True)); s.link(c.outputs[0], t.inputs[0]); return t.outputs[0]
    def paint(s, v):
        n = s.new("OutputAOV")
        try: n.aov_name = "paint"
        except AttributeError: n.name = "paint"
        if isinstance(v, tuple): n.inputs[0].default_value = (*v, 1)
        else: s.link(v, n.inputs[0])


def blank(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; m.node_tree.nodes.clear(); return m


def ink(name, paint, stripe=None, light=1):   # white clay for the light pass; the colour lives in the paint pass
    m = blank(name); n = N(m); o, d = n.new("OutputMaterial"), n.new("BsdfDiffuse"); d.inputs[0].default_value = (.8, .8, .8, 1); n.link(d.outputs[0], o.inputs[0])
    n.paint(n.mixc(n.stripes(*stripe), paint, (.6, .6, .6)) if stripe else paint)
    return m


def emi(name, c, k, paint=None, code=0, stripe=None, fres=0, base=.0):
    m = blank(name); n = N(m); o, e = n.new("OutputMaterial"), n.new("Emission"); n.link(e.outputs[0], o.inputs[0])
    f = base
    if code: f = n.math("ADD", f, n.math("MULTIPLY", n.code(), code))
    if stripe: f = n.math("ADD", f, n.math("MULTIPLY", n.stripes(), stripe))
    if fres:
        w = n.new("LayerWeight"); w.inputs[0].default_value = .35; f = n.math("ADD", f, n.math("MULTIPLY", n.math("POWER", w.outputs["Facing"], 3), fres))
    e.inputs[0].default_value = (*lin(c), 1)
    if isinstance(f, (int, float)): e.inputs[1].default_value = k * (f or 1)
    else: n.link(n.math("MULTIPLY", f, k), e.inputs[1])
    if INK or CYB: n.paint(paint or PAPER)
    return m


def M(name, c, rough=.5, paint=None, neon=None, **k):   # one call, the right material for the current world
    if INK: return ink(name, paint or BLACK)
    if CYB: return emi(name, neon or "#0E4A5C", .5, paint=paint or BLACK, fres=1.2, base=.03)
    return mat(name, c, rough, **k)


SHINE = (1, 0, 1)   # paint code for "white whatever the light does"
def light(m, c, k, paint=PAPER):   # glowing things keep glowing in every world
    return ink(m, SHINE) if INK else emi(m, c, k, paint)


def restyle(z):
    """Same body, new cloth. Every world keeps the silhouette, that is the whole trick."""
    skins = [m for m in bpy.data.materials if m.name.startswith(("mint", "skin"))]
    dark = [z.M["suit"]]; swap = {}
    if INK:
        for m in bpy.data.materials:
            n = m.name.split(".")[0]
            swap[m] = ink("i_" + m.name, {"mint": MINT, "skin": MINT, "leaf": MINT, "shirt": PAPER, "spark": PAPER, "teeth": PAPER, "tongue": MINT, "gold": PAPER}.get(n, BLACK), (40, .055) if n == "suit" else None)
    elif CYB:
        for m in bpy.data.materials:
            n = m.name.split(".")[0]
            swap[m] = {"mint": lambda: emi("c_skin", "#19E08F", 1.0, MINT, code=1.0, fres=1.6, base=.16), "leaf": lambda: emi("c_leaf", "#8DFF4A", 1.0, MINT, code=.6, fres=1.5, base=.25),
                       "suit": lambda: emi("c_suit", "#36D6FF", .55, BLACK, code=.22, stripe=.5, fres=.5, base=.03), "shirt": lambda: emi("c_shirt", "#BFF6FF", .7, PAPER, code=.7, base=.12)}.get("mint" if n == "skin" else n, lambda: emi("c_" + n, "#2AA7C8", .35, BLACK, fres=1.2, base=.03))()
    else:
        n = N(z.M["suit"]); st = n.stripes(44, .07)
        lineC, base = {"noir": ("#B9B4AE", "#0B0B0E"), "vault": ("#8C97A8", "#1A1E27"), "gold": ("#D9A23A", "#0C0B0A")}[WORLD]
        n.link(n.mixc(st, lin(base), lin(lineC)), n.b.inputs["Base Color"])
        if WORLD == "vault":
            n.b.inputs["Metallic"].default_value, n.b.inputs["Roughness"].default_value = .85, .34
            z.M["satin"].node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .9
            for m in skins: b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Coat Weight"].default_value, b.inputs["Roughness"].default_value, b.inputs["Subsurface Weight"].default_value = .7, .36, 0
        if WORLD == "gold": n.link(st, n.b.inputs["Metallic"])
    for o in bpy.data.objects:
        for s in o.material_slots:
            if s.material in swap and not s.material.name.startswith("led"): s.material = swap[s.material]
    if INK or CYB:   # lenses: opaque, with the two diagonal glints every world shares
        m = blank("lens2"); n = N(m); o, e = n.new("OutputMaterial"), n.new("Emission" if CYB else "BsdfDiffuse"); n.link(e.outputs[0], o.inputs[0])
        x = n.new("SeparateXYZ"); n.link(n.new("TexCoord").outputs["Object"], x.inputs[0]); u = n.math("ADD", x.outputs[0], n.math("MULTIPLY", x.outputs[2], -.45))
        fr = n.math("FRACT", n.math("ADD", n.math("MULTIPLY", u, 1.25), 10.28)); g = n.math("ADD", n.math("LESS_THAN", fr, .10), n.math("MULTIPLY", n.math("GREATER_THAN", fr, .14), n.math("LESS_THAN", fr, .165)))
        if CYB: n.link(n.mixc(g, lin("#03161C"), lin("#1C6B80")), e.inputs[0]); n.paint(BLACK)
        else: e.inputs[0].default_value = (.8,) * 3 + (1,); n.paint(n.mixc(g, BLACK, PAPER))
        for o in bpy.data.objects:
            if o.name.startswith("glass"): o.material_slots[0].material = m


# ---------------------------------------------------------------- things
TX = bpy.data.collections.new("txt")   # letters get their own light
def words(txt, size, at, m, ext=.10, tall=1.35, par=None, bevel=.012, yrot=0):
    """Arabic word as one curve per letter, standing up and facing -Y, centred on x."""
    g = GL[txt]; out = []
    for k, gl in enumerate(g["g"]):
        cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions, cu.fill_mode, cu.extrude, cu.bevel_depth, cu.bevel_resolution = "2D", "BOTH", ext / size, bevel, 2
        xs = [p[0] for c in gl["c"] for p in c]; cx = (min(xs) + max(xs)) / 2
        for c in gl["c"]:
            sp = cu.splines.new("POLY"); sp.points.add(len(c) - 1); sp.use_cyclic_u = True
            for q, (x, y) in zip(sp.points, c): q.co = (x - cx, y * tall, 0, 1)
        o = bpy.data.objects.new("t", cu); sc.collection.objects.link(o); cu.materials.append(m)
        o.scale = (size,) * 3; o.rotation_euler = (math.pi / 2, 0, yrot); off = (cx - g["w"] / 2) * size
        o.location = V(at) + V((off * math.cos(yrot), off * math.sin(yrot), 0)); o["home"], o["k"], o["cl"] = tuple(o.location), k, gl["cl"]
        if par: o.parent = par
        out.append(o); TX.objects.link(o)
    return out


def key(o, f, **k):
    for a, v in k.items(): setattr(o, a, v); o.keyframe_insert(a, frame=f)


def area(loc, aim, e, c, size, spread=180, only=None):
    d = bpy.data.lights.new("area", "AREA"); d.energy, d.color, d.size, d.spread = e, lin(c), size, math.radians(spread)
    o = bpy.data.objects.new("area", d); sc.collection.objects.link(o); o.location = loc; o.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    if only: o.light_linking.receiver_collection = only
    return o


def spot(loc, aim, e, c, deg, soft=.1, blend=.25):
    d = bpy.data.lights.new("spot", "SPOT"); d.energy, d.color, d.spot_size, d.shadow_soft_size, d.spot_blend = e, lin(c), math.radians(deg), soft, blend
    o = bpy.data.objects.new("spot", d); sc.collection.objects.link(o); o.location = loc; o.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler(); return o


def box(c, s, m, bevel=0):
    v = [(c[0] + s[0] * x, c[1] + s[1] * y, c[2] + s[2] * w) for w in (-.5, .5) for x, y in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5))]
    o = mesh("box", v, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], m, False)
    if bevel: b = o.modifiers.new("b", "BEVEL"); b.width, b.segments = bevel, 2
    return o


def disc(r, d, m, at=(0, 0, 0), r0=0.0, seg=96, bevel=.01, teeth=0):   # ring or cog facing -Y, origin at its centre
    vs, fs = [], []
    for y in (-d / 2, d / 2):
        for rr in (r, r0 or .0005):
            for i in range(seg):
                a = math.tau * i / seg; k = rr * (1 + (.11 if teeth and rr == r and (i * teeth // seg * 2 + (i * teeth * 2 // seg)) % 2 else 0)); vs.append((k * math.cos(a), y, k * math.sin(a)))
    for i in range(seg):
        k = (i + 1) % seg; a, b, c, e = 0, seg, 2 * seg, 3 * seg
        fs += [(a + i, a + k, b + k, b + i), (c + i, e + i, e + k, c + k), (a + i, c + i, c + k, a + k), (b + i, b + k, e + k, e + i)]
    o = mesh("disc", vs, fs, m, False); o.location = at
    if bevel: b = o.modifiers.new("b", "BEVEL"); b.width, b.segments, b.limit_method = bevel, 2, "ANGLE"
    return o


def plane(name, w, h, m, at, rz=0):
    o = mesh(name, [(-w / 2, 0, -h / 2), (w / 2, 0, -h / 2), (w / 2, 0, h / 2), (-w / 2, 0, h / 2)], [(0, 1, 2, 3)], m, False)
    uv = o.data.uv_layers.new(); 
    for l, c in zip(uv.data, ((0, 0), (1, 0), (1, 1), (0, 1))): l.uv = c
    o.location, o.rotation_euler = at, (0, 0, rz); return o


def cone(top, r1, h, k, c):   # a beam that costs nothing: light added over whatever is behind it
    m = blank("beam"); n = N(m); o, t, e, a = n.new("OutputMaterial"), n.new("BsdfTransparent"), n.new("Emission"), n.new("AddShader"); e.inputs[0].default_value = (*lin(c), 1)
    x = n.new("SeparateXYZ"); n.link(n.new("NewGeometry").outputs["Position"], x.inputs[0]); mr = n.new("MapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = top[2] - h, top[2]; n.link(x.outputs[2], mr.inputs[0])
    w = n.new("LayerWeight"); w.inputs[0].default_value = .4
    n.link(n.math("MULTIPLY", n.math("MULTIPLY", n.math("POWER", mr.outputs[0], 1.8), n.math("SUBTRACT", 1, w.outputs["Facing"])), k), e.inputs[1])
    n.link(t.outputs[0], a.inputs[0]); n.link(e.outputs[0], a.inputs[1]); n.link(a.outputs[0], o.inputs[0])
    b = grid("beam", lambda u, v: V(top) + V(((.15 + r1 * v) * math.cos(math.tau * u), (.15 + r1 * v) * math.sin(math.tau * u), -h * v)), 64, 20, m, True); b.visible_shadow = b.visible_diffuse = b.visible_glossy = False; return b


# ---------------------------------------------------------------- the actor
z = rig.Zado()
LEDC = {"noir": None, "vault": "#FFA62E", "gold": None, "cyber": "#7DF3FF", "ink": "#FFFFFF"}[WORLD]
leds = []
if LEDC and not SHOTS[SHOT].get("noled"):
    lm = light("led", LEDC, 9 if CYB else 14)
    for s in (-1, 1):
        x0 = s * .40
        y0 = -(math.sqrt(1.30 ** 2 - x0 * x0) - .355) - .055
        q = pivot(f"led{s}", (x0, y0, 2.16), z.shades); b = box((x0, y0, 2.16), (.17, .012, .17), lm, .02); attach(b, q); q.rotation_euler = (0, 0, s * .31); leds.append(q)
dial = None
if WORLD == "vault":   # the suit is a safe
    st, gd, bk = mat("steel", "#C9CED6", .25, metal=1), mat("brass", "#E0A93E", .2, metal=1), mat("bk", "#0A0A0C", .25, coat=1)
    dial = pivot("dial", (0, -1.03, 1.02), z.torso); dial.rotation_euler = (-.10, 0, 0)
    pd = lambda o: attach(o, dial)
    dparts = [disc(.40, .07, gd, (0, -1.02, 1.02), .345, bevel=.012), disc(.345, .10, st, (0, -1.04, 1.02), .17), disc(.17, .16, bk, (0, -1.05, 1.02))]
    for o in dparts: pd(o)
    for i in range(50):
        a = math.tau * i / 50; L = .06 if i % 5 == 0 else .03
        b = box((0, 0, .335 - L / 2), (.008, .006, L), bk); b.rotation_euler = (0, a, 0); b.location = (0, -1.092, 1.02); pd(b); b["dial"] = 1
    for s in (-1, 1): e = ell("emb", (s * .05, -1.14, 1.05), (.065, .012, .034), gd, (0, -s * .7, 0), 20); pd(e)
    pd(tube("emb", [(0, -1.14, .95), (0, -1.14, 1.03)], (1, 1), gd, .012))
    for s in (-1, 1):
        for zz, th in ((1.25, .62), (.95, .60), (.72, .52)): attach(ell("bolt", P(s * th, zz, .06), (.045,) * 3, st, seg=20), z.torso)
        for zz, th in ((2.62, .55), (1.80, 1.05)): attach(ell("rivet", P(s * th, zz, .004), (.028,) * 3, st, seg=16), z.head)
restyle(z)
only = bpy.data.collections.new("zado")
for o in z.root.children_recursive:
    if o.type != "EMPTY": only.objects.link(o)


# ---------------------------------------------------------------- the five sets
def set_noir():
    red = mat("red", "#C20A12", .55); fl = mat("rfl", "#8E060C", .16, coat=.5)
    mesh("floor", [(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [(0, 1, 2, 3)], fl)
    grid("wall", lambda u, v: V((-14 + 28 * u, 3.6 + .15 * math.cos(6 * u), 14 * v)), 40, 2, red)
    area((-3.4, -5, 5.4), (0, 0, 1.9), 520, "#FFF1E2", 1.6, only=only); area((-3.6, 2.4, 3.4), (0, 0, 2), 900, "#FF2A1E", 1.4, only=only); area((3.4, 2.2, 3.6), (0, 0, 2), 1100, "#FF3A22", 1.4, only=only)
    spot((-2.5, -4.5, 7), (.6, 3.6, 3.0), 2600, "#FF5A48", 62, .6, .9)
    area((4, -4, 1.4), (0, 0, 1.4), 40, "#FF8A70", 3)
    return dict(world=("#1A0002", .5))


def set_vault():
    a, b, h = mat("boxa", "#27344A", .36, metal=.85), mat("boxb", "#1A2536", .3, metal=.9), mat("hnd", "#8FA0B8", .25, metal=1)
    for i in range(-9, 10):
        for j in range(0, 15):
            m = a if random.random() < .6 else b; x, zz = i * .84, .36 + j * .66
            box((x, 4.4 + random.uniform(0, .06), zz), (.78, .3, .60), m, .025); box((x + .22, 4.2, zz), (.10, .05, .16), h, .01); box((x - .18, 4.23, zz + .08), (.2, .02, .09), h)
    mesh("floor", [(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [(0, 1, 2, 3)], mat("vfl", "#0B0F16", .13, metal=.3, coat=.6))
    gd = mat("line", "#D9A23A", .3, metal=1)
    for r, w in ((1.75, .012), (1.9, .03), (2.7, .012), (3.5, .02)): tube("ring", [(r * math.cos(math.tau * i / 24), r * math.sin(math.tau * i / 24), .005) for i in range(24)], [1] * 24, gd, w, True, 2)
    for i in range(48):
        q = box((0, 0, 0), (.012, .14 if i % 4 else .3, .006), gd); an = math.tau * i / 48; q.location, q.rotation_euler = (2.3 * math.sin(an), -2.3 * math.cos(an), .004), (0, 0, an)
    cone((.3, .6, 8.5), 2.2, 8.4, .15, "#BBD4FF"); spot((-.6, -2.4, 8.5), (0, 0, 1.6), 3000, "#F4F1FF", 38, .3, .6)
    area((-3.6, 2.2, 3.4), (0, 0, 2), 700, "#5B8CFF", 1.4, only=only); area((3.4, 2.0, 3.4), (0, 0, 2), 800, "#FFB057", 1.4, only=only); area((-2.6, -5.5, 2.6), (0, 0, 1.7), 170, "#FFE9CF", 2.2, only=only)
    area((-6, 0, 5), (-4, 4.4, 3), 500, "#4E7DFF", 3); area((6, 0, 3), (5, 4.4, 2), 300, "#FF9B45", 2)
    return dict(world=("#05070D", .4))


wheel = None
def coin_stack(x, y, n, m1, m2, r=.20):
    for i in range(n): c = disc(r, .05, m1 if i % 4 else m2, (x + random.uniform(-.015, .015), y + random.uniform(-.015, .015), .027 + i * .054), seg=40, bevel=.01); c.rotation_euler = (math.pi / 2, 0, random.random())
def set_gold():
    global wheel
    gd, gr, bk = mat("gold2", "#E8AF45", .22, metal=1), mat("felt2", "#0E4A33", .5), mat("bk2", "#0A0E0B", .3, coat=.6)
    mesh("floor", [(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [(0, 1, 2, 3)], mat("felt", "#052B1A", .7, sheen=.15))
    tube("ring", [(2.2 * math.cos(math.tau * i / 24), 2.2 * math.sin(math.tau * i / 24), .005) for i in range(24)], [1] * 24, gd, .014, True, 2)
    wheel = pivot("wheel", (0, 1.9, 2.35)); pw = lambda o: attach(o, wheel)   # a month, day by day
    pw(disc(2.62, .12, bk, (0, 1.95, 2.35), 2.08)); pw(disc(2.08, .10, gr, (0, 1.98, 2.35))); pw(disc(2.68, .16, gd, (0, 1.95, 2.35), 2.60)); pw(disc(2.10, .16, gd, (0, 1.93, 2.35), 2.05)); pw(disc(1.42, .14, gd, (0, 1.93, 2.35), 1.38))
    cream = mat("cream", "#F7E7BE", .4)
    for i in range(30):
        a = math.tau * i / 30; txt = "".join("٠١٢٣٤٥٦٧٨٩"[int(c)] for c in str(i + 1))
        e = pivot(f"n{i}", (0, 1.86, 2.35), wheel); 
        for o in words(txt, .30, (0, 1.86, 2.35 + 1.62), cream, .012, 1.0, bevel=0): attach(o, e)
        sp_ = box((0, 1.90, 2.35 + 1.74), (.018, .03, .62), gd); 
        q = pivot(f"s{i}", (0, 1.9, 2.35), wheel); attach(sp_, q); e.rotation_euler, q.rotation_euler = (0, a, 0), (0, a + math.tau / 60, 0)
    for i in range(44):
        a = math.tau * i / 44; bl = ell("blb", (2.35 * math.sin(a), 1.86, 2.35 + 2.35 * math.cos(a)), (.052,) * 3, light("blb", "#FFC76A", 9 if i % 2 else 3.5), seg=12); pw(bl)
    for x, y, n in ((-1.75, .2, 16), (-2.1, -.35, 9), (-1.55, -.55, 5), (1.75, .1, 13), (2.1, -.4, 18), (1.6, -.6, 6), (-2.5, .5, 20), (2.55, .4, 11)): coin_stack(x, y, n, gd, bk)
    for i in range(70): ell("bk", (random.uniform(-7, 7), 9 + random.random() * 3, random.uniform(.5, 10)), (.06,) * 3, light("bok", random.choice(("#FFB44A", "#FFD98C", "#3BD68F")), 16), seg=8)
    area((-2.8, -5, 5), (0, 0, 1.8), 620, "#FFE3B0", 1.6); area((-3.4, 1.2, 3.4), (0, 0, 2), 700, "#35FF9E", 1.2, only=only); area((3.2, 1.2, 3.6), (0, 0, 2), 900, "#FFAA3C", 1.2, only=only)
    spot((0, -3, 8), (0, 1.9, 2.6), 1500, "#FFD48A", 50, .4, .8)
    return dict(world=("#06140D", .5))


def set_cyber():
    im = bpy.data.images.load(HERE + "/hud.png", check_existing=True)
    m = blank("hud"); n = N(m); o, e, t = n.new("OutputMaterial"), n.new("Emission"), n.new("TexImage", image=im); n.link(t.outputs[0], e.inputs[0]); e.inputs[1].default_value = .55; n.link(e.outputs[0], o.inputs[0]); n.paint(BLACK)
    for i in range(-2, 3): plane("hud", 4.6, 4.6, m, (4.4 * math.sin(i * .42) * 1.9, 9.2 - 5.2 * math.cos(i * .42) * .75 - 1.0, 2.5), -i * .42); plane("hud", 4.6, 4.6, m, (4.4 * math.sin(i * .42 + .1) * 1.9, 9.2 - 5.2 * math.cos(i * .42) * .75 - 1.0, 7.1), -i * .42)
    fl = blank("cfl"); n = N(fl); o, g = n.new("OutputMaterial"), n.new("BsdfGlossy"); g.inputs[0].default_value = (.10, .16, .19, 1); g.inputs["Roughness"].default_value = .12; n.link(g.outputs[0], o.inputs[0]); n.paint(BLACK)
    mesh("floor", [(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [(0, 1, 2, 3)], fl)
    ln = light("cln", "#1FC8E8", 1.2, BLACK)
    for i in range(-10, 11): box((i * .7, 0, .003), (.008, 16, .004), ln); box((0, i * .7, .003), (16, .008, .004), ln)
    for r, w in ((1.7, .02), (1.95, .008)): tube("ring", [(r * math.cos(math.tau * i / 24), r * math.sin(math.tau * i / 24), .01) for i in range(24)], [1] * 24, light("crg", "#57E9FF", 6, BLACK), w, True, 2)
    return dict(world=("#00060A", .2))


def set_ink():
    w, bl, win = ink("wall", BLACK), ink("bld", BLACK), ink("win", SHINE); m = ink("paperwall", PAPER)
    mesh("floor", [(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [(0, 1, 2, 3)], ink("wet", BLACK))
    grid("wall", lambda u, v: V((-14 + 28 * u, 4.4, 16 * v)), 2, 2, m)
    for x, wd, h in ((3.3, 2.4, 9.5), (5.6, 2.6, 12), (-5.2, 2.2, 11)):
        box((x, 3.6, h / 2), (wd, .8, h), bl)
        for i in range(int(wd / .5)):
            for j in range(int(h / .75)):
                if random.random() < .42: box((x - wd / 2 + .3 + i * .5, 3.18, .7 + j * .75), (.2, .03, .34), win)
        for j in range(3): box((x - .3, 2.95, 2.4 + j * 2.2), (wd * .8, .5, .05), win); box((x - .3 - wd * .4, 2.7, 2.75 + j * 2.2), (.03, .03, .7), win); box((x + .3, 2.7, 3.0 + j * 2.2), (wd * .7, .03, .03), win)
    tube("post", [(-1.9, 2.2, 0), (-1.9, 2.2, 4.8), (-1.5, 2.1, 5.3), (-1.0, 2.0, 5.2)], (1, 1, 1, 1), bl, .05); ell("lamp", (-.95, 2.0, 5.12), (.30, .30, .12), win, seg=24)
    spot((-1.0, 1.4, 5.2), (-1.3, 4.4, 1.6), 3800, "#FFFFFF", 74, .02, .35)
    area((-4.2, -5, 4.6), (0, 0, 1.9), 900, "#FFFFFF", .5, only=only)
    return dict(world=("#000000", 0))


S = SHOTS[SHOT]
cfg = {"noir": set_noir, "vault": set_vault, "gold": set_gold, "cyber": set_cyber, "ink": set_ink}[WORLD]() if S.get("set", 1) else dict(world=("#000000", 0))
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
bg = sc.world.node_tree.nodes["Background"]; bg.inputs[0].default_value, bg.inputs[1].default_value = (*lin(cfg["world"][0]), 1), cfg["world"][1]


if WORLD in ("noir", "vault", "gold"): area((-1.5, -9, 5.5), (0, 0, 2), 900, {"noir": "#FFF4EA", "vault": "#E9F1FF", "gold": "#FFE9BE"}[WORLD], 4.5, only=TX)


def text_mat(kind=None):   # letters wear the world's cloth too
    k = kind or WORLD
    return {"noir": lambda: mat("tx", "#F3E9E2", .28, metal=.25, coat=.6), "vault": lambda: mat("tx", "#C6CCD6", .24, metal=1), "gold": lambda: mat("tx", "#F0B243", .2, metal=1),
            "cyber": lambda: emi("tx", "#5CE8FF", 1.5, PAPER, base=.35, fres=1.2), "ink": lambda: ink("tx", SHINE)}[k]()


# ---------------------------------------------------------------- acting
def rest(f):
    b = math.sin(f / 30 * 2.6)
    return dict(squash=.012 * b, sway=.02 * math.sin(f / 24), lid=.22, armL=(-1.22, -.10, .92 + .01 * b), armR=(1.22, -.10, .92 + .01 * b), sx=.03 * math.sin(f / 9), sy=.05 * math.sin(f / 13))


import stage   # per-shot staging: camera(f), pose(f, p), props, tick(f)
ctx = stage.build(SHOT, sys.modules[__name__])
for f in near:
    p = rest(f); ctx["pose"](f, p); z.pose(f, p)
    for q in leds: key(q, f, scale=(1, 1, max(.001, ctx["led"](f))))
    if wheel: key(wheel, f, rotation_euler=(0, f * .012, 0))
    ctx["tick"](f)
for ac in bpy.data.actions:
    for fc in ac.fcurves:
        for kp in fc.keyframe_points: kp.interpolation = "LINEAR"

# ---------------------------------------------------------------- lens and render
cd = bpy.data.cameras.new("cam"); cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
cd.sensor_fit, cd.sensor_width, cd.dof.use_dof, cd.clip_start = "HORIZONTAL", 20.25, not (INK or CYB), .02; cam.rotation_mode = "QUATERNION"
r = sc.render; r.engine = "CYCLES"; cy = sc.cycles
cy.device, cy.samples, cy.use_adaptive_sampling, cy.seed = "CPU", int(opt("--samples", "20")), False, 11
cy.use_denoising, cy.denoiser, cy.denoising_input_passes, cy.denoising_prefilter = not (INK or CYB), "OPENIMAGEDENOISE", "RGB_ALBEDO_NORMAL", "ACCURATE"
cy.max_bounces, cy.diffuse_bounces, cy.glossy_bounces, cy.transparent_max_bounces = (2, 0, 2, 6) if INK or CYB else (6, 2, 3, 8)
cy.sample_clamp_indirect, cy.caustics_reflective, cy.caustics_refractive, cy.blur_glossy = 4, False, False, 1.0
r.resolution_x, r.resolution_y, r.resolution_percentage = 1080, 1920, int(opt("--pct", "100"))
r.use_motion_blur, r.motion_blur_shutter, r.use_persistent_data = not INK, .36, True
vs = sc.view_settings; vs.view_transform, vs.look, vs.exposure = "AgX", "AgX - Medium High Contrast", {"noir": .35, "vault": .55, "gold": .35}.get(WORLD, 0)
if CYB: vs.view_transform, vs.look = "Standard", "None"
r.image_settings.file_format = "PNG"; sc.use_nodes = True; ct = sc.node_tree; ct.nodes.clear()
vl = sc.view_layers[0]; L = ct.links.new
if INK or CYB: a = vl.aovs.add(); a.name, a.type = "paint", "COLOR"; vl.use_pass_normal = True; vl.use_pass_diffuse_direct = True
rl, co = ct.nodes.new("CompositorNodeRLayers"), ct.nodes.new("CompositorNodeComposite")
if INK or CYB:
    L(rl.outputs["Image"], co.inputs[0]); fo = ct.nodes.new("CompositorNodeOutputFile"); fo.base_path = OUT; fo.format.file_format = "PNG"
    fo.format.color_management = "OVERRIDE"; fo.format.view_settings.view_transform = "Raw"; fo.format.display_settings.display_device = "sRGB"
    fo.file_slots.clear()
    nm = ct.nodes.new("CompositorNodeMixRGB"); nm.blend_type = "MULTIPLY"; nm.inputs[2].default_value = (.5, .5, .5, 1); na = ct.nodes.new("CompositorNodeMixRGB"); na.blend_type = "ADD"; na.inputs[2].default_value = (.5, .5, .5, 1)
    L(rl.outputs["Normal"], nm.inputs[1]); L(nm.outputs[0], na.inputs[1])
    for nme, src in (("paint", rl.outputs["paint"]), ("lit", rl.outputs["DiffDir"]), ("nrm", na.outputs[0])): fo.file_slots.new(f"{SHOT}_{WORLD}_####_{nme}"); L(src, fo.inputs[-1])
else:
    fog, hs = ct.nodes.new("CompositorNodeGlare"), ct.nodes.new("CompositorNodeHueSat"); hs.inputs["Saturation"].default_value = 1.12
    fog.glare_type, fog.quality, fog.threshold, fog.size, fog.mix = "FOG_GLOW", "HIGH", 1.1, 8 if r.resolution_percentage > 70 else 7, -.78
    L(rl.outputs["Image"], fog.inputs[0]); L(fog.outputs[0], hs.inputs["Image"]); L(hs.outputs[0], co.inputs[0])
os.makedirs(OUT, exist_ok=True); sc.frame_start, sc.frame_end = 1, 900
for f in frames:
    cam.animation_data_clear()
    for g in (f - 1, f, f + 1):
        loc, aim, lens, stop, foc, roll = ctx["cam"](min(max(g, F0), F1))
        key(cam, g, location=V(loc), rotation_quaternion=(V(aim) - V(loc)).to_track_quat("-Z", "Y") @ Euler((0, 0, roll)).to_quaternion())
    cd.lens, cd.dof.aperture_fstop, cd.dof.focus_distance = lens, stop, (V(foc) - V(loc)).length
    sc.frame_set(f); r.filepath = f"{OUT}/{SHOT}_{WORLD}_{f:04d}_rgb.png"; bpy.ops.render.render(write_still=True)
print("SHADES_DONE", SHOT, WORLD, len(frames))

"""«النظارة ما تنشال»: one actor, one pose, five material worlds. blender -b -P worlds.py -- OUT --shot split --world noir --frames 60,100 [--pct 50] [--samples 16]
Files: OUT/<shot>_<world>_<frame>_<rgb|aux|paint|lit|nrm>.png and .json (where things are on screen). aux = actor, shades, depth. post.py inks and glows, edit.py cuts."""
import bpy, math, os, sys, json, random
bpy.ops.wm.read_factory_settings(use_empty=True)
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + "/../alive"]
from mathutils import Vector, Matrix, Euler, noise
import rig
from rig import lin, mat, mesh, grid, solid, ell, tube, pivot, attach, smooth, P
from shots import SHOTS, BEAT, END, EV, slice_of

A = sys.argv[sys.argv.index("--") + 1:]
opt = lambda k, d: A[A.index(k) + 1] if k in A else d
OUT, SHOT, WORLD, spec = A[0], opt("--shot", "split"), opt("--world", "noir"), opt("--frames", "60")
sc = bpy.context.scene; FPS = sc.render.fps = 30
random.seed(7); V = Vector
F0, F1 = SHOTS[SHOT]["range"]
frames = list(range(int(spec.split("-")[0]), int(spec.split("-")[1]) + 1)) if "-" in spec else [int(v) for v in spec.split(",")]
near = sorted({min(max(g, F0), F1) for f in frames for g in (f - 1, f, f + 1)})
INK, CYB, HOME = WORLD == "ink", WORLD == "cyber", WORLD == "home"; PHOTO = not (INK or CYB)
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
    def aov(s, name, v, i=0):
        n = s.new("OutputAOV")
        try: n.aov_name = name
        except AttributeError: n.name = name
        if isinstance(v, tuple): n.inputs[i].default_value = (*v, 1)
        elif isinstance(v, (int, float)): n.inputs[i].default_value = v
        else: s.link(v, n.inputs[i])
    def paint(s, v): s.aov("paint", v)
    def tone(s, v): s.aov("tone", v, 1)       # how lit a flat surface pretends to be, in the comic
    def xyz(s, kind="Object"): x = s.new("SeparateXYZ"); s.link(s.new("TexCoord").outputs[kind], x.inputs[0]); return x.outputs
    def vec(s, x, y, z=0):
        c = s.new("CombineXYZ")
        for i, v in enumerate((x, y, z)):
            if isinstance(v, (int, float)): c.inputs[i].default_value = v
            else: s.link(v, c.inputs[i])
        return c.outputs[0]
    def tex(s, file, v, clip=False):
        t = s.new("TexImage", image=bpy.data.images.load(f"{HERE}/{file}", check_existing=True)); t.extension = "CLIP" if clip else "REPEAT"; s.link(v, t.inputs[0]); return t.outputs[0]
    def bump(s, h, k, d=.01): b = s.new("Bump"); b.inputs["Strength"].default_value, b.inputs["Distance"].default_value = k, d; s.link(h, b.inputs["Height"]); s.link(b.outputs[0], s.b.inputs["Normal"])


def blank(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; m.node_tree.nodes.clear(); return m


def ink(name, paint, stripe=None, light=1):   # white clay for the light pass; the colour lives in the paint pass
    m = blank(name); n = N(m); o, d = n.new("OutputMaterial"), n.new("BsdfDiffuse"); d.inputs[0].default_value = (.8, .8, .8, 1); n.link(d.outputs[0], o.inputs[0])
    n.paint(n.mixc(n.stripes(*stripe), paint, (.6, .6, .6)) if stripe else paint)
    return m


def emi(name, c, k, paint=None, code=0, stripe=None, fres=0, base=.0, ramp=None):
    m = blank(name); n = N(m); o, e = n.new("OutputMaterial"), n.new("Emission"); n.link(e.outputs[0], o.inputs[0])
    f = base
    if code: f = n.math("ADD", f, n.math("MULTIPLY", n.code(), code))
    if stripe: f = n.math("ADD", f, n.math("MULTIPLY", n.stripes(), stripe))
    if fres:
        w = n.new("LayerWeight"); w.inputs[0].default_value = .35; f = n.math("ADD", f, n.math("MULTIPLY", n.math("POWER", w.outputs["Facing"], 3), fres))
    e.inputs[0].default_value = (*lin(c), 1)
    if ramp:   # (low colour, high colour, z low, z high)
        mr = n.new("MapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = ramp[2:]; n.link(n.xyz()[2], mr.inputs[0]); n.link(n.mixc(mr.outputs[0], lin(ramp[0]), lin(ramp[1])), e.inputs[0])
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
            swap[m] = ink("i_" + m.name, {"mint": MINT, "skin": MINT, "leaf": MINT, "shirt": PAPER, "spark": PAPER, "teeth": PAPER, "tongue": MINT, "gold": PAPER, "silver": PAPER}.get(n, BLACK), (40, .055) if n == "suit" else None)
    elif CYB:
        for m in bpy.data.materials:
            n = m.name.split(".")[0]
            swap[m] = {"mint": lambda: emi("c_skin", "#19E08F", 1.15, MINT, code=.75, fres=1.0, base=.42, ramp=("#00C890", "#C2FF3E", 1.35, 3.0)), "leaf": lambda: emi("c_leaf", "#B9FF3A", 1.3, MINT, code=.4, fres=1.0, base=.55),
                       "suit": lambda: emi("c_suit", "#2F9FC4", .5, BLACK, code=.12, stripe=.55, fres=.35, base=.05), "shirt": lambda: emi("c_shirt", "#BFF6FF", .7, PAPER, code=.7, base=.12), "silver": lambda: emi("c_silver", "#DFFBFF", .9, PAPER, base=.5), "gold": lambda: emi("c_gold", "#DFFBFF", .9, PAPER, base=.5)}.get("mint" if n == "skin" else n, lambda: emi("c_" + n, "#2AA7C8", .35, BLACK, fres=1.2, base=.03))()
    else:
        n = N(z.M["suit"]); st = n.stripes(44, .07)
        lineC, base = {"noir": ("#A39D96", "#050507"), "vault": ("#8C97A8", "#12151D"), "gold": ("#D9A23A", "#070605"), "home": ("#CFC5A4", "#050706")}[WORLD]
        for m in skins + [z.M["leaf"]]:   # deeper, richer mint: the light is hard here and AgX pales it
            q = N(m); i = q.b.inputs["Base Color"]; g = q.new("Gamma"); g.inputs[1].default_value = 1.55 if m is not z.M["leaf"] else 1.25
            if i.is_linked: q.link(i.links[0].from_socket, g.inputs[0])
            else: g.inputs[0].default_value = i.default_value
            q.link(g.outputs[0], i); q.b.inputs["Subsurface Weight"].default_value = .18
        n.link(n.mixc(st, lin(base), lin(lineC)), n.b.inputs["Base Color"])
        if WORLD == "vault":
            n.b.inputs["Metallic"].default_value, n.b.inputs["Roughness"].default_value = .85, .34
            z.M["satin"].node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .9
            for m in skins: b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Coat Weight"].default_value, b.inputs["Roughness"].default_value, b.inputs["Subsurface Weight"].default_value = .7, .36, 0
        if WORLD == "gold": n.link(st, n.b.inputs["Metallic"])
        lens = next(m for m in bpy.data.materials if m.name == "lens"); q = N(lens); x = q.xyz(); u = q.math("ADD", x[0], q.math("MULTIPLY", x[2], -.45))   # the two diagonal glints every world shares
        fr = q.math("FRACT", q.math("ADD", q.math("MULTIPLY", u, 1.25), 10.28)); g = q.math("ADD", q.math("LESS_THAN", fr, .10), q.math("MULTIPLY", q.math("GREATER_THAN", fr, .14), q.math("LESS_THAN", fr, .165)))
        fade = q.new("MapRange"); fade.inputs[1].default_value, fade.inputs[2].default_value = 2.0, 2.42; q.link(x[2], fade.inputs[0]); e = q.new("Emission"); e.inputs[0].default_value = (1, .97, .93, 1); q.link(q.math("MULTIPLY", q.math("MULTIPLY", g, fade.outputs[0]), .30), e.inputs[1])
        out = next(a for a in lens.node_tree.nodes if a.type == "OUTPUT_MATERIAL"); ad = q.new("AddShader"); q.link(out.inputs[0].links[0].from_socket, ad.inputs[0]); q.link(e.outputs[0], ad.inputs[1]); q.link(ad.outputs[0], out.inputs[0])
    for o in bpy.data.objects:
        for s in o.material_slots:
            if s.material in swap and not s.material.name.startswith("led"): s.material = swap[s.material]
    if INK or CYB:   # lenses: opaque, with the two diagonal glints every world shares
        m = blank("lens2"); n = N(m); o, e = n.new("OutputMaterial"), n.new("Emission" if CYB else "BsdfDiffuse"); n.link(e.outputs[0], o.inputs[0])
        x = n.new("SeparateXYZ"); n.link(n.new("TexCoord").outputs["Object"], x.inputs[0]); u = n.math("ADD", x.outputs[0], n.math("MULTIPLY", x.outputs[2], -.45))
        fr = n.math("FRACT", n.math("ADD", n.math("MULTIPLY", u, 1.25), 10.28)); g = n.math("ADD", n.math("LESS_THAN", fr, .10), n.math("MULTIPLY", n.math("GREATER_THAN", fr, .14), n.math("LESS_THAN", fr, .165)))
        if CYB:
            x2 = n.xyz(); gr = n.math("MAXIMUM", n.math("LESS_THAN", n.math("FRACT", n.math("MULTIPLY", x2[0], 13)), .07), n.math("LESS_THAN", n.math("FRACT", n.math("MULTIPLY", x2[2], 13)), .07))   # a small display grid
            n.link(n.mixc(g, n.mixc(gr, lin("#010C10"), lin("#0C3F4C")), lin("#2B93AB")), e.inputs[0]); n.paint(BLACK)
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
LEDC = {"vault": "#FFA62E", "cyber": "#7DF3FF", "ink": "#FFFFFF"}.get(WORLD)
leds = []
if LEDC:   # flat square pupils. In the vault they are lamps burning behind the dark glass
    lm = light("led", LEDC, 9 if CYB else 300)
    for s in (-1, 1):
        x0 = s * .40; y0 = -(math.sqrt(1.30 ** 2 - x0 * x0) - .355) + (.03 if PHOTO else -.055)
        q = pivot(f"led{s}", (x0, y0, 2.16), z.shades); b = box((x0, y0, 2.16), (.19, .003, .19), lm); attach(b, q); q.rotation_euler = (0, 0, s * .31); leds.append(q)


def bling(z):   # what makes a suit expensive: a chain, a pin, metal buttons
    m = z.M["gold"] if WORLD in ("gold", "home", "vault") else mat("silver", "#D8DCE2", .2, metal=1)
    for a, b, sag, n in (((.40, 1.37), (.80, 1.20), .13, 20), ((.40, 1.37), (.66, 1.02), .16, 18)):
        for i in range(n):
            t = i / (n - 1); p = P(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - sag * 4 * t * (1 - t), .125 - .02 * t); o = disc(.021, .009, m, p, .012, seg=12, bevel=0); o.rotation_euler = (0, 0, 1.45) if i % 2 else (.25, .5, .3); attach(o, z.torso)
    for s in (-1, 1): attach(ell("pinleaf", P(-.44 + s * .035, 1.40, .118), (.046, .012, .022), z.M["gold"], (0, -s * .6, 0), 16), z.torso)
    if WORLD != "vault":
        for s in (-1, 1):
            for zz in (1.02, .84): attach(ell("btn", P(s * .33, zz, .07), (.048, .02, .048), m, (0, 0, s * .33), 20), z.torso); attach(disc(.05, .02, m, P(s * .33, zz, .078), .036, seg=24, bevel=0), z.torso)


bling(z)
dial = None
if WORLD == "vault":   # the suit is a safe
    st, gd, bk = mat("steel", "#C9CED6", .25, metal=1), mat("brass", "#F0BE5A", .2, metal=1), mat("bk", "#0A0A0C", .25, coat=1)
    fc = mat("dialface", "#FFFFFF", .30, metal=.9); n = N(fc); x = n.xyz(); uv = n.vec(n.math("ADD", n.math("MULTIPLY", x[0], .5 / .345 * .98), .5), n.math("ADD", n.math("MULTIPLY", x[2], .5 / .345 * .98), .5)); n.link(n.tex("art/dial.jpg", uv), n.b.inputs["Base Color"]); n.bump(n.tex("art/dial_bump.jpg", uv), .5)
    dial = pivot("dial", (0, -1.03, 1.02), z.torso); dial.rotation_euler = (-.10, 0, 0)
    pd = lambda o: attach(o, dial)
    dparts = [disc(.41, .09, gd, (0, -1.02, 1.02), .345, bevel=.014), disc(.345, .10, fc, (0, -1.04, 1.02), .17), disc(.17, .16, bk, (0, -1.05, 1.02), bevel=.02)]
    for o in dparts: pd(o)
    for i in range(12): a = math.tau * i / 12; e = ell("emb", (.378 * math.sin(a), -1.068, 1.02 + .378 * math.cos(a)), (.011, .008, .011), bk, seg=12); pd(e)
    for s in (-1, 1): e = ell("emb", (s * .052, -1.135, 1.055), (.072, .014, .038), gd, (0, -s * .7, 0), 24); pd(e)
    pd(tube("emb", [(0, -1.137, .94), (0, -1.137, 1.03)], (1, 1), gd, .013))
    for s in (-1, 1):
        for zz, th in ((1.25, .62), (.95, .60), (.72, .52)): attach(disc(.062, .03, st, P(s * th, zz, .052), .034, seg=24, bevel=.006), z.torso); attach(ell("bolt", P(s * th, zz, .058), (.036,) * 3, st, seg=20), z.torso)
        for zz, th in ((2.62, .55), (1.80, 1.05)): attach(ell("rivet", P(s * th, zz, .004), (.028,) * 3, st, seg=16), z.head)
restyle(z)
only = bpy.data.collections.new("zado")
for o in z.root.children_recursive:
    if o.type != "EMPTY": only.objects.link(o)


# ---------------------------------------------------------------- the sets
def motes(n, lo, hi, c, k, r=(.003, .010)):   # dust in the light: the lens turns it into soft discs
    m = light("mote", c, k)
    for i in range(n): ell("mote", tuple(random.uniform(a, b) for a, b in zip(lo, hi)), (random.uniform(*r),) * 3, m, seg=6)


FLOOR = [(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [(0, 1, 2, 3)]
def set_noir():
    red, fl = mat("red", "#A60A13", .8, bump=(2.2, .6)), mat("rfl", "#3E0408", .13, coat=.5, bump=(9, .04)); mesh("floor", *FLOOR, fl)
    grid("wall", lambda u, v: V((-14 + 28 * u, 3.6 + .15 * math.cos(6 * u), 14 * v)), 40, 2, red)
    area((-3.1, -3.9, 5.0), (0, -.2, 2.0), 300, "#FFF0E0", .9, only=only); area((3.6, -4, 1.2), (0, 0, 1.6), 30, "#FF4A30", 3, only=only)      # one hard key, almost no fill
    area((-3.4, 2.3, 3.0), (0, 0, 2), 620, "#FF3A22", .9, only=only); area((3.2, 2.1, 3.4), (0, 0, 2), 1500, "#FF2A18", 1.0, only=only)        # red knives on both edges
    spot((-.5, -2.6, 6.8), (.25, 3.6, 2.7), 3400, "#FF4436", 42, .5, 1); spot((0, -.6, 7), (0, -.4, 0), 520, "#FFB49A", 34, .4, 1)
    motes(46, (-2, -5.5, .3), (2, 2, 5), "#FFB59A", 5)
    return dict(world=("#140002", .12))


def crate(name, k, rough):
    m = mat(name, "#FFFFFF", rough, metal=.85); n = N(m); x = n.xyz("Generated"); c = n.tex("art/crate.jpg", n.vec(x[0], x[2])); g = n.new("MixRGB", blend_type="MULTIPLY"); g.inputs[0].default_value, g.inputs[2].default_value = 1, (k, k, k * 1.12, 1)
    n.link(c, g.inputs[1]); n.link(g.outputs[0], n.b.inputs["Base Color"]); n.bump(c, .35); return m


def set_vault():
    ms = [crate("boxa", 1.0, .36), crate("boxb", .62, .30), crate("boxc", .8, .42)]
    for i in range(-9, 10):
        for j in range(0, 15): box((i * .84, 4.4 + random.uniform(0, .10), .36 + j * .66), (.79, .3, .61), random.choice(ms), .025)
    mesh("floor", *FLOOR, mat("vfl", "#0A0E15", .12, metal=.3, coat=.6, bump=(7, .03)))
    gd = mat("line", "#E8B95A", .3, metal=1)
    for r, w in ((1.75, .012), (1.9, .03), (2.7, .012), (3.5, .02)): tube("ring", [(r * math.cos(math.tau * i / 24), r * math.sin(math.tau * i / 24), .005) for i in range(24)], [1] * 24, gd, w, True, 2)
    for i in range(48):
        q = box((0, 0, 0), (.012, .14 if i % 4 else .3, .006), gd); an = math.tau * i / 48; q.location, q.rotation_euler = (2.3 * math.sin(an), -2.3 * math.cos(an), .004), (0, 0, an)
    cone((.3, .6, 8.5), 2.2, 8.4, .20, "#BBD4FF"); spot((-.6, -2.0, 8.5), (0, 0, 1.6), 1900, "#F4F1FF", 34, .2, .5)
    area((-3.4, 2.2, 3.2), (0, 0, 2), 760, "#4E84FF", 1.1, only=only); area((3.2, 2.0, 3.4), (0, 0, 2), 1100, "#FFA648", 1.1, only=only); area((-2.8, -4.6, 2.6), (0, 0, 1.6), 110, "#FFE9CF", 1.6, only=only).visible_glossy = False
    area((-5, 0, 6), (-3, 4.4, 3.4), 420, "#4E7DFF", 2.4); area((5, 0, 2.4), (4, 4.4, 1.6), 300, "#FF9B45", 1.6)
    motes(60, (-2, -5, .3), (2, 2, 6), "#CFE0FF", 4)
    return dict(world=("#05070D", .25))


wheel = None
def coin_stack(x, y, n, m1, m2, r=.20):
    for i in range(n): c = disc(r, .05, m1 if i % 4 else m2, (x + random.uniform(-.015, .015), y + random.uniform(-.015, .015), .027 + i * .054), seg=40, bevel=.01); c.rotation_euler = (math.pi / 2, 0, random.random())
def set_gold():
    global wheel
    gd, gr, bk = mat("gold2", "#F3C368", .22, metal=1), mat("felt2", "#0C3F2C", .55), mat("bk2", "#080B09", .3, coat=.6); q, cz, wy = 1.24, 2.95, 2.1
    mesh("floor", *FLOOR, mat("felt", "#06331F", .85, sheen=.2, bump=(160, .3)))
    for r, w in ((2.2, .016), (2.32, .008)): tube("ring", [(r * math.cos(math.tau * i / 24), r * math.sin(math.tau * i / 24), .005) for i in range(24)], [1] * 24, gd, w, True, 2)
    wheel = pivot("wheel", (0, wy - .05, cz)); pw = lambda o: attach(o, wheel)   # a month, day by day
    pw(disc(2.62 * q, .12, bk, (0, wy, cz), 2.08 * q)); pw(disc(2.08 * q, .10, gr, (0, wy + .03, cz))); pw(disc(2.68 * q, .16, gd, (0, wy, cz), 2.60 * q)); pw(disc(2.10 * q, .16, gd, (0, wy - .02, cz), 2.05 * q)); pw(disc(1.42 * q, .14, gd, (0, wy - .02, cz), 1.38 * q))
    cream = mat("cream", "#F7E7BE", .4)
    for i in range(30):
        a = math.tau * i / 30; txt = "".join("٠١٢٣٤٥٦٧٨٩"[int(c)] for c in str(i + 1)); e = pivot(f"n{i}", (0, wy - .09, cz), wheel)
        for o in words(txt, .40 if i < 9 else .33, (0, wy - .09, cz + 1.60 * q), cream, .012, 1.0, bevel=0): attach(o, e)
        sp_ = box((0, wy - .05, cz + 1.74 * q), (.018, .03, .62 * q), gd); s_ = pivot(f"s{i}", (0, wy - .05, cz), wheel); attach(sp_, s_); e.rotation_euler, s_.rotation_euler = (0, a, 0), (0, a + math.tau / 60, 0)
    bl = [light("blb", "#FFC76A", 10), light("blb", "#FFB347", 3)]
    for i in range(52): a = math.tau * i / 52; pw(ell("blb", (2.35 * q * math.sin(a), wy - .09, cz + 2.35 * q * math.cos(a)), (.062,) * 3, bl[i % 2], seg=12))
    near = SHOT in ("ghero", "allin", "still", "split")
    for x, y, n in ((-1.45, .35, 15), (-1.80, -.10, 23), (-1.42, -.62, 6), (1.48, .30, 19), (1.86, -.12, 12), (1.45, -.66, 8), (-2.3, .6, 27), (2.4, .5, 17)) + (((-1.42, -3.3, 9), (1.50, -3.1, 12)) if near else ()): coin_stack(x, y, n, gd, bk)
    for i in range(26): c = disc(.2, .05, gd if i % 3 else bk, (random.uniform(-2.2, 2.2), random.uniform(-2.2, -.7), .03), seg=32, bevel=.01); c.rotation_euler = (math.pi / 2 + random.uniform(-.04, .04), 0, 0)
    bm = [light("bok", c, 11) for c in ("#FFB44A", "#FFD98C", "#3BD68F")]
    for i in range(110): ell("bk", (random.uniform(-6, 6), 8 + random.random() * 4, random.uniform(1.5, 12)), (random.uniform(.035, .07),) * 3, random.choice(bm), seg=8)
    area((-2.7, -4.4, 4.9), (0, 0, 1.8), 330, "#FFEFD4", 1.1, only=only); area((-2.7, -4.6, 5.4), (0, 0, 1.0), 200, "#FFE0A6", 2); area((-3.0, 1.9, 3.2), (0, 0, 2), 460, "#38FFA8", .9, only=only); area((2.9, 1.8, 3.6), (0, 0, 2), 1000, "#FFA02E", .9, only=only)
    spot((0, -3, 9), (0, wy, 3.2), 1500, "#FFD48A", 54, .4, .9); motes(50, (-2, -5, .3), (2, 1.5, 6), "#FFD98C", 4)
    return dict(world=("#04100A", .3))


def set_cyber():
    m = blank("hud"); n = N(m); o, e = n.new("OutputMaterial"), n.new("Emission"); n.link(n.tex("art/hud.jpg", n.new("TexCoord").outputs["UV"]), e.inputs[0]); e.inputs[1].default_value = .8; n.link(e.outputs[0], o.inputs[0]); n.paint(BLACK)
    for i in range(-2, 3):
        for q, zz in ((0, 2.5), (.1, 7.1)): plane("hud", 4.55, 4.55, m, (4.4 * math.sin(i * .42 + q) * 1.9, 8.2 - 5.2 * math.cos(i * .42) * .75, zz), -i * .42)
    fl = blank("cfl"); n = N(fl); o, g = n.new("OutputMaterial"), n.new("BsdfGlossy"); g.inputs[0].default_value = (.16, .24, .28, 1); g.inputs["Roughness"].default_value = .09; n.link(g.outputs[0], o.inputs[0]); n.paint(BLACK); mesh("floor", *FLOOR, fl)
    for r, w, k in ((1.62, .014, 2.4), (1.80, .006, 1.4), (2.9, .005, .8)): tube("ring", [(r * math.cos(math.tau * i / 24), r * math.sin(math.tau * i / 24), .01) for i in range(24)], [1] * 24, light("crg", "#57E9FF", k, BLACK), w, True, 2)
    ln = light("cln", "#1FA8C8", .7, BLACK)
    for i in range(48): a = math.tau * i / 48; b = box((0, 0, 0), (.006, .10 if i % 4 else .22, .004), ln); b.location, b.rotation_euler = (2.2 * math.sin(a), -2.2 * math.cos(a), .003), (0, 0, a)
    return dict(world=("#00060A", .1))


def bricks(name, k=.40, w=.46, h=.20):   # a wall drawn with a few loose lines
    m = blank(name); n = N(m); o, d = n.new("OutputMaterial"), n.new("BsdfDiffuse"); d.inputs[0].default_value = (.8, .8, .8, 1); n.link(d.outputs[0], o.inputs[0]); x = n.xyz()
    b = n.new("TexBrick"); n.link(n.vec(x[0], x[2]), b.inputs["Vector"]); b.inputs["Scale"].default_value, b.inputs["Mortar Size"].default_value, b.inputs["Mortar Smooth"].default_value, b.inputs["Brick Width"].default_value, b.inputs["Row Height"].default_value = 1, .010, 0, w, h
    q = n.new("TexNoise"); q.inputs["Scale"].default_value = 1.15; n.link(n.vec(x[0], x[2], 3.1), q.inputs["Vector"]); n.paint(n.mixc(n.math("MULTIPLY", b.outputs["Fac"], n.math("GREATER_THAN", q.outputs[0], .5 + (.5 - k) * .5)), BLACK, SHINE)); return m


def drawn(name, tone):   # paper that shines by drawing: tone(n, x, z) -> 0 black .. 1 white, dots in between
    m = blank(name); n = N(m); o, d = n.new("OutputMaterial"), n.new("BsdfDiffuse"); d.inputs[0].default_value = (.8, .8, .8, 1); n.link(d.outputs[0], o.inputs[0]); x = n.xyz(); n.paint(PAPER); n.tone(n.math("MAXIMUM", .02, tone(n, *x))); return m


def set_ink():
    bl, wall, win = ink("bld", BLACK), bricks("brick"), ink("win", SHINE); mesh("floor", *FLOOR, ink("wet", BLACK)); LX, LY = -1.35, 2.2
    grid("sky", lambda u, v: V((-16 + 32 * u, 8.5, 20 * v)), 2, 2, bl)
    for x, y, wd, h in ((2.7, 3.6, 2.5, 9.5), (5.4, 3.2, 2.6, 13), (-4.3, 4.2, 2.6, 11.5), (.1, 6.8, 2.2, 7.6)):
        yf = y - .4; box((x, y, h / 2), (wd, .8, h), wall)
        for i in range(int(wd / .56)):
            for j in range(int(h / .80)):
                X, Z = x - wd / 2 + .36 + i * .56, .8 + j * .80
                if random.random() < .30: box((X, yf - .02, Z), (.24, .03, .40), win); box((X, yf - .04, Z), (.03, .03, .40), bl); box((X, yf - .04, Z), (.24, .03, .03), bl)
                elif random.random() < .5: box((X, yf - .02, Z), (.24, .03, .40), bl); box((X, yf - .03, Z - .22), (.32, .06, .03), win)
        if y < 4:
            for j in range(4):   # fire escape
                zz = 2.2 + j * 1.9; box((x - .2, yf - .3, zz), (wd * .84, .6, .05), win)
                for i in range(9): box((x - .2 - wd * .42 + wd * .84 * i / 8, yf - .58, zz + .25), (.018, .018, .5), win)
                box((x - .2, yf - .58, zz + .5), (wd * .84, .03, .03), win); r = box((0, 0, 0), (.05, .05, 2.1), win); r.location, r.rotation_euler = (x - .2, yf - .35, zz + .95), (0, .75 * (-1) ** j, 0)
    if SHOT == "ispot": return dict(world=("#000000", 0))
    half = lambda n, z: n.math("ADD", .15, n.math("MULTIPLY", n.math("SUBTRACT", 5.0, z), .30))
    cn = drawn("cone", lambda n, x, y, z: n.math("MULTIPLY", n.math("SUBTRACT", 1, n.math("DIVIDE", n.math("ABSOLUTE", n.math("SUBTRACT", x, LX)), half(n, z))), 3.4))
    mesh("cone", [(LX - .15, LY + .3, 5), (LX + .15, LY + .3, 5), (LX + 1.65, LY + .3, 0), (LX - 1.65, LY + .3, 0)], [(3, 2, 1, 0)], cn, False)
    pl = drawn("pool", lambda n, x, y, z: n.math("MULTIPLY", n.math("SUBTRACT", 1, n.math("POWER", n.math("ADD", n.math("POWER", n.math("DIVIDE", n.math("SUBTRACT", x, LX + .5), 2.5), 2), n.math("POWER", n.math("DIVIDE", n.math("SUBTRACT", y, .9), 1.9), 2)), .5)), 2.4))
    mesh("pool", [(LX + .5 + 2.5 * math.cos(math.tau * i / 48), .9 + 1.9 * math.sin(math.tau * i / 48), .004) for i in range(48)], [tuple(range(48))], pl, False)
    tube("post", [(LX - .75, LY, 0), (LX - .75, LY, 4.7), (LX - .45, LY, 5.25), (LX, LY, 5.2)], (1, 1, 1, 1), bl, .055); ell("lamp", (LX, LY, 5.08), (.36, .36, .15), bl, seg=24); ell("bulb", (LX, LY, 4.98), (.24, .24, .08), win, seg=24)
    area((-5.2, -1.9, 4.4), (0, 0, 1.9), 900, "#FFFFFF", .35, only=only)
    return dict(world=("#000000", 0))


def neonline(name, pts, r, m, cyclic=False):   # drawn on by bevel_factor_end
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.use_fill_caps = "3D", r, 4, True
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1); sp.use_cyclic_u = cyclic
    for q, c in zip(sp.points, pts): q.co = (*c, 1)
    o = bpy.data.objects.new(name, cu); sc.collection.objects.link(o); cu.materials.append(m); return o


def set_home():
    mesh("floor", *FLOOR, mat("hfl", "#03130D", .10, coat=.6, bump=(8, .03))); grid("wall", lambda u, v: V((-14 + 28 * u, 4.4, 16 * v)), 2, 2, mat("hwall", "#0B4A35", .8, bump=(2.2, .6)))
    area((-3.1, -4.2, 5.0), (0, -.2, 2.0), 310, "#FFF1DC", .9, only=only); area((3.4, -4, 1.4), (0, 0, 1.6), 36, "#59FFC0", 3, only=only)
    area((-3.3, 2.2, 3.0), (0, 0, 2), 700, "#2BFFA5", .9, only=only); area((3.2, 2.0, 3.4), (0, 0, 2), 1200, "#FFA33C", 1.0, only=only)
    spot((-.2, -2.6, 7.5), (0, 4.4, 3.2), 3000, "#3DFFB4", 50, .5, 1); spot((0, -1, 7), (0, -1, 0), 420, "#FFE0B0", 40, .4, 1); motes(56, (-2.4, -6, .3), (2.4, 3, 7), "#B8FFE0", 4)
    return dict(world=("#02100B", .2))


S = SHOTS[SHOT]
cfg = {"noir": set_noir, "vault": set_vault, "gold": set_gold, "cyber": set_cyber, "ink": set_ink, "home": set_home}[WORLD]() if S.get("set", 1) else dict(world=("#000000", 0))
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
bg = sc.world.node_tree.nodes["Background"]; bg.inputs[0].default_value, bg.inputs[1].default_value = (*lin(cfg["world"][0]), 1), cfg["world"][1]


if PHOTO: area((-1.5, -9, 5.5), (0, 0, 2), 460, {"noir": "#FFF4EA", "vault": "#E9F1FF"}.get(WORLD, "#FFE9BE"), 4.5, only=TX)


METAL = {"chrome": ((0, "#55657A"), (.24, "#B9C9DA"), (.43, "#F2F8FF"), (.49, "#151B24"), (.55, "#6F859F"), (.80, "#E3EDF7"), (1, "#FFFFFF")), "gold": ((0, "#8A4508"), (.24, "#EDA636"), (.43, "#FFE9AE"), (.49, "#4A2204"), (.55, "#C97F1E"), (.80, "#FFD27C"), (1, "#FFF4D2")),
         "fire": ((0, "#FF5E0A"), (.20, "#FFB873"), (.40, "#FFF1E2"), (.46, "#2A0E0A"), (.52, "#7FA6BC"), (.78, "#E6F4FB"), (1, "#FFFFFF"))}
def painted(kind, z0, z1, k=1.0):   # metal that is painted on: horizon, sky, bright edges. It reads whatever the lights do
    m = blank("chrome" if CYB else "txm"); n = N(m); o, e, r, g = n.new("OutputMaterial"), n.new("Emission"), n.new("ValToRGB"), n.new("NewGeometry"); x, q = n.new("SeparateXYZ"), n.new("SeparateXYZ"); n.link(g.outputs["Position"], x.inputs[0]); n.link(g.outputs["Normal"], q.inputs[0])
    mr = n.new("MapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = z0, z1; n.link(n.math("ADD", x.outputs[2], n.math("MULTIPLY", q.outputs[0], .16 * (z1 - z0))), mr.inputs[0]); n.link(mr.outputs[0], r.inputs[0])
    el = r.color_ramp.elements
    for p, h in METAL[kind]: c = el[0] if p == 0 else el[len(el) - 1] if p == 1 else el.new(p); c.color = (*lin(h), 1)
    face, lip = n.math("GREATER_THAN", n.math("ABSOLUTE", q.outputs[1]), .8), n.math("MULTIPLY", n.math("GREATER_THAN", q.outputs[2], .25), 1.5); n.link(r.outputs[0], e.inputs[0]); n.link(n.math("MULTIPLY", n.math("MAXIMUM", n.math("MAXIMUM", face, lip), .26), k * 2 ** -EV.get(WORLD, 0)), e.inputs[1])
    if CYB: n.link(e.outputs[0], o.inputs[0]); n.paint(BLACK)
    else: a, gl = n.new("AddShader"), n.new("BsdfGlossy"); gl.inputs[0].default_value, gl.inputs["Roughness"].default_value = (.30, .28, .25, 1), .16; n.link(e.outputs[0], a.inputs[0]); n.link(gl.outputs[0], a.inputs[1]); n.link(a.outputs[0], o.inputs[0])
    return m


def text_mat(z=None):   # letters wear the world's cloth too
    k = WORLD
    if z and k in ("vault", "gold", "home"): return painted("chrome" if k == "vault" else "gold", *z)
    if k == "ink":   # white face, mint sides
        m = ink("tx", SHINE); n = N(m); x = n.new("SeparateXYZ"); n.link(n.new("NewGeometry").outputs["Normal"], x.inputs[0]); old = next(a for a in m.node_tree.nodes if a.type == "OUTPUT_AOV"); m.node_tree.nodes.remove(old)
        n.paint(n.mixc(n.math("GREATER_THAN", n.math("ABSOLUTE", x.outputs[1]), .75), MINT, SHINE)); return m
    return {"noir": lambda: mat("tx", "#F3E9E2", .28, metal=.25, coat=.6), "cyber": lambda: emi("tx", "#5CE8FF", 1.1, PAPER, base=.30, fres=1.0)}[k]()


# ---------------------------------------------------------------- acting
def rest(f):
    b = math.sin(f / 30 * 2.6)
    return dict(squash=.012 * b, sway=.02 * math.sin(f / 24), lid=.22, armL=(-1.22, -.10, .92 + .01 * b), armR=(1.22, -.10, .92 + .01 * b), sx=.03 * math.sin(f / 9), sy=.05 * math.sin(f / 13))


import stage   # per-shot staging: camera(f), pose(f, p), props, tick(f)
ctx = stage.build(SHOT, sys.modules[__name__])
for f in near:
    p = rest(f); ctx["pose"](f, p); z.pose(f, p)
    for q in leds: v = ctx["led"](f); key(q, f, scale=(1, 1, v) if v > .02 else (0, 0, 0))
    if wheel: key(wheel, f, rotation_euler=(0, f * .012, 0))
    ctx["tick"](f)
for ac in bpy.data.actions:
    for fc in ac.fcurves:
        for kp in fc.keyframe_points: kp.interpolation = "LINEAR"


def masks():   # who is who, for the edit: red = actor (letters .5), green = his shades, blue = depth
    cp = {}
    for o in z.shades.children_recursive:   # the shades get their own copies
        for s in o.material_slots:
            if s.material: cp.setdefault(s.material, s.material.copy()); s.material = cp[s.material]
    body = {s.material for o in z.root.children_recursive for s in o.material_slots if s.material}; txt = {s.material for o in TX.objects for s in o.material_slots if s.material}
    for m in bpy.data.materials:
        if not m.use_nodes or m.name.startswith("beam"): continue
        named = next((v for k, v in (("chrome", .2), ("txm", .5), ("holo", .5), ("bd", .5), ("cream", 0), ("km", .3), ("kh", .4), ("pn", .3), ("film", .3)) if m.name.startswith(k)), None)
        a = 1 if m in body else named if named is not None else .5 if m in txt else 0; n = N(m); n.aov("aux", n.vec(a, 1 if m in set(cp.values()) else 0, n.math("DIVIDE", n.new("CameraData").outputs["View Z Depth"], 24)))
masks()

# ---------------------------------------------------------------- lens and render
cd = bpy.data.cameras.new("cam"); cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
cd.sensor_fit, cd.sensor_width, cd.dof.use_dof, cd.clip_start = "HORIZONTAL", 20.25, PHOTO, .02; cam.rotation_mode = "QUATERNION"
r = sc.render; r.engine = "CYCLES"; cy = sc.cycles
cy.device, cy.samples, cy.use_adaptive_sampling, cy.seed = "CPU", int(opt("--samples", "20")), False, 11
cy.use_denoising, cy.denoiser, cy.denoising_input_passes, cy.denoising_prefilter = PHOTO, "OPENIMAGEDENOISE", "RGB_ALBEDO_NORMAL", "ACCURATE"
cy.max_bounces, cy.diffuse_bounces, cy.glossy_bounces, cy.transparent_max_bounces = (6, 2, 3, 8) if PHOTO else (2, 0, 2, 6)
cy.sample_clamp_indirect, cy.caustics_reflective, cy.caustics_refractive, cy.blur_glossy = 4, False, False, 1.0
r.resolution_x, r.resolution_y, r.resolution_percentage = 1080, 1920, int(opt("--pct", "100"))
r.use_motion_blur, r.motion_blur_shutter, r.use_persistent_data = PHOTO, .36, True      # drawn worlds stay sharp, the edit smears them
vs = sc.view_settings; vs.view_transform, vs.look, vs.exposure = "AgX", "AgX - High Contrast", EV.get(WORLD, 0) + S.get("ev", 0)
if CYB: vs.view_transform, vs.look = "Standard", "None"
r.image_settings.file_format = "PNG"; sc.use_nodes = True; ct = sc.node_tree; ct.nodes.clear()
vl = sc.view_layers[0]; L = ct.links.new; a = vl.aovs.add(); a.name, a.type = "aux", "COLOR"
if not PHOTO:
    a = vl.aovs.add(); a.name, a.type = "paint", "COLOR"; a = vl.aovs.add(); a.name, a.type = "tone", "VALUE"; vl.use_pass_normal = True; vl.use_pass_diffuse_direct = True
rl, co = ct.nodes.new("CompositorNodeRLayers"), ct.nodes.new("CompositorNodeComposite")
fo = ct.nodes.new("CompositorNodeOutputFile"); fo.base_path = OUT; fo.format.file_format = "PNG"; fo.format.color_management = "OVERRIDE"; fo.format.view_settings.view_transform = "Raw"; fo.format.display_settings.display_device = "sRGB"; fo.file_slots.clear(); outs = [("aux", rl.outputs["aux"])]
if not PHOTO:
    L(rl.outputs["Image"], co.inputs[0])
    nm = ct.nodes.new("CompositorNodeMixRGB"); nm.blend_type = "MULTIPLY"; nm.inputs[2].default_value = (.5, .5, .5, 1); na = ct.nodes.new("CompositorNodeMixRGB"); na.blend_type = "ADD"; na.inputs[2].default_value = (.5, .5, .5, 1)
    L(rl.outputs["Normal"], nm.inputs[1]); L(nm.outputs[0], na.inputs[1]); sp, cc = ct.nodes.new("CompositorNodeSeparateColor"), ct.nodes.new("CompositorNodeCombineColor"); L(rl.outputs["DiffDir"], sp.inputs[0]); L(sp.outputs[0], cc.inputs[0]); L(rl.outputs["tone"], cc.inputs[1])
    outs += [("paint", rl.outputs["paint"]), ("lit", cc.outputs[0]), ("nrm", na.outputs[0])]
else:
    fog, hs = ct.nodes.new("CompositorNodeGlare"), ct.nodes.new("CompositorNodeHueSat"); hs.inputs["Saturation"].default_value = 1.15
    fog.glare_type, fog.quality, fog.threshold, fog.size, fog.mix = "FOG_GLOW", "HIGH", 1.1, 8 if r.resolution_percentage > 70 else 7, -.72
    L(rl.outputs["Image"], fog.inputs[0]); L(fog.outputs[0], hs.inputs["Image"]); L(hs.outputs[0], co.inputs[0])
for nme, src in outs: fo.file_slots.new(f"{SHOT}_{WORLD}_####_{nme}"); L(src, fo.inputs[-1])
os.makedirs(OUT, exist_ok=True); sc.frame_start, sc.frame_end = 1, END
from bpy_extras.object_utils import world_to_camera_view as w2c
for f in frames:
    cam.animation_data_clear()
    for g in (f - 1, f, f + 1):
        loc, aim, lens, stop, foc, roll = ctx["cam"](min(max(g, F0), F1))
        key(cam, g, location=V(loc), rotation_quaternion=(V(aim) - V(loc)).to_track_quat("-Z", "Y") @ Euler((0, 0, roll)).to_quaternion())
        if g == f: hold = lens, stop, (V(foc) - V(loc)).length
    cd.lens, cd.dof.aperture_fstop, cd.dof.focus_distance = hold
    if SHOT == "split": lo, hi = slice_of(WORLD, f); r.use_border, r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = True, lo, hi, 0, 1
    sc.frame_set(f); bpy.context.view_layer.update(); name = f"{OUT}/{SHOT}_{WORLD}_{f:04d}"
    pts = {"l": z.shades.matrix_world @ V((-.40, -.98, 0)), "r": z.shades.matrix_world @ V((.40, -.98, 0)), "feet": z.root.matrix_world @ V((0, -.35, 0)), "top": z.head.matrix_world @ V((0, 0, 1.5)), **{k: V(v) for k, v in ctx.get("mark", lambda f: {})(f).items()}}
    json.dump({k: [round(v.x, 5), round(1 - v.y, 5)] for k, v in ((k, w2c(sc, cam, p)) for k, p in pts.items())}, open(name + ".json", "w"))
    r.filepath = name + "_rgb.png"; bpy.ops.render.render(write_still=True)
    if PHOTO and "--wedge" in A and f % 12 == 0:   # the same light developed darker and brighter, to choose from
        for i, d in enumerate((-.7, -.35, .35)): vs.exposure += d; bpy.data.images["Render Result"].save_render(f"{name}_ev{i}.png", scene=sc); vs.exposure -= d
print("SHADES_DONE", SHOT, WORLD, len(frames))

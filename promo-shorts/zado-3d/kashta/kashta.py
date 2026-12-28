# blender -b -P kashta.py -- OUT x kashta pct samples "0,30,60"   Zado's winter camp, all in code: 8 s at 15 a second.
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); W_ = open(os.path.join(HERE, "../film/world.py"), encoding="utf-8").read()
exec(compile(W_.split("# ---------- who does what this morning")[0], "world.py", "exec"))   # materials, shapes and the family body
FPS = 15; FRAMES = [int(v) for v in A[5].split(",")]
FAM["zado"] = ("#6FE0B0", "#3FB588", 1, 1)   # the official sheet's mint
def ease(t, a, b): u = min(max((t - a) / (b - a), 0), 1); return u * u * (3 - 2 * u)
def pop(t, a): u = max(t - a, 0) / .4; return 0 if u <= 0 else 1 - math.exp(-5 * u) * math.cos(8 * u)
def rgb(h): return np.array(lin(h)[:3])
def noise_bump(m, scale, k, wave=False):
    n, l = m.node_tree.nodes, m.node_tree.links; tc = n.new("ShaderNodeTexCoord"); b = n.new("ShaderNodeBump"); b.inputs["Strength"].default_value = k; b.inputs["Distance"].default_value = .05
    if wave: x = n.new("ShaderNodeTexWave"); x.inputs["Scale"].default_value = scale; x.inputs["Distortion"].default_value = 5; x.inputs["Detail"].default_value = 3; x.bands_direction = "Y"
    else: x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = 6
    l.new(tc.outputs["Object"], x.inputs["Vector"]); l.new(x.outputs["Fac"], b.inputs["Height"]); l.new(b.outputs[0], n["Principled BSDF"].inputs["Normal"])

# ---------- sand ----------
def dune(x, y):
    f = np.clip((y - 9) / 26, 0, 1); f = f * f * (3 - 2 * f); s = lambda p: (1 - np.abs(np.sin(p))) ** 1.4
    return f * (6.5 * s(y * .052 + x * .030 + .4) + 3.2 * s(y * .09 - x * .055 + 1.9)) + .05 * np.sin(x * .9 + y * .5) * np.clip((np.hypot(x, y) - 3) / 4, 0, 1)
X, Y_ = np.meshgrid(np.linspace(-60, 60, 300), -13 + 150 * np.linspace(0, 1, 300) ** 2, indexing="ij"); sand = mat("sand", "#D9A566", .95); noise_bump(sand, 2.6, .35, True)
mesh("sand", np.stack([X, Y_, dune(X, Y_)], -1).reshape(-1, 3), gridF(300, 300, False), sand)

# ---------- rug: our own bands, diamonds and triangles ----------
nu, nv = 420, 300; U, V = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij"); red, ink, cr, gn = rgb("#A5241F"), rgb("#231A1C"), rgb("#F0E2C4"), rgb("#1B734E"); c = np.tile(red, (nu, nv, 1))
band = np.floor(V * 9).astype(int); w = V * 9 % 1; p = U * 18 % 1; dia = np.abs(p - .5) + np.abs(w - .5)
c[band % 4 == 1] = ink; c[(band % 4 == 1) & (dia < .42)] = cr; c[(band % 4 == 1) & (dia < .22)] = red; c[band % 4 == 3] = gn; c[(band % 4 == 3) & (np.abs(p - .5) * 1.6 < w - .15)] = cr; c[(w < .07) & (band > 0)] = cr
edge = np.minimum(np.minimum(U, 1 - U) * 4.4, np.minimum(V, 1 - V) * 3.0); c[edge < .10] = ink
rug = mat("rug", rough=.95, attr="col"); noise_bump(rug, 160, .5); RX, RY = (U - .5) * 4.4 + .15, (V - .5) * 3.0 + .05
mesh("rug", np.stack([RX, RY, dune(RX, RY) + .035 + .012 * np.sin(RX * 3) * np.sin(RY * 4)], -1).reshape(-1, 3), gridF(nu, nv, False), rug, c.reshape(-1, 3))

# ---------- tent: dark wool with pale stripes, open front, warm inside ----------
wool = mat("wool", rough=1, attr="col"); noise_bump(wool, 60, .4); TX, TY = 1.3, 6.0; nu, nv = 160, 90
def roof(u, v):   # u along the tent, v from front edge to the back
    x = TX + (u - .5) * 9; sag = .28 * np.abs(np.sin(u * 3 * np.pi)) ; z = np.interp(v, [0, .32, 1], [2.55, 3.35, .15]) - sag * (1 - v) - .10 * np.sin(v * 7); return np.stack([x, TY + v * 3.6, z], -1)
U, V = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij"); s = (V * 7 % 1); c = np.where((s < .16)[..., None], rgb("#E9DCC2"), rgb("#33261F")); mesh("roof", roof(U, V).reshape(-1, 3), gridF(nu, nv, False), wool, c.reshape(-1, 3))
U, V = np.meshgrid(np.linspace(0, 1, 60), np.linspace(0, 1, 40), indexing="ij"); q = roof(np.zeros_like(U), U); q[..., 2] *= V; c = np.where((V * 6 % 1 < .16)[..., None], rgb("#E9DCC2"), rgb("#33261F")); mesh("side", q.reshape(-1, 3), gridF(60, 40, False), wool, c.reshape(-1, 3))
U, V = np.meshgrid(np.linspace(0, 1, 360), np.linspace(0, 1, 80), indexing="ij"); d = np.abs(U * 26 % 1 - .5) + np.abs(V * 3 % 1 - .5); c = np.where((d < .4)[..., None], rgb("#F0E2C4"), rgb("#A5241F")); c[d < .2] = ink; mesh("back", np.stack([TX + (U - .5) * 8.8, np.full_like(U, TY + 2.7), V * 1.7], -1).reshape(-1, 3), gridF(360, 80, False), wool, c.reshape(-1, 3))
for u in (0, 1 / 3, 2 / 3, 1): e_ = roof(np.array(u), np.array(0.)); tube([(e_[0], e_[1], 0), (e_[0], e_[1], 1.2), tuple(e_ + [0, 0, .12])], .05, WOODL); tube([tuple(e_), tuple((e_ + [-.6 if u < .5 else .3, -1.9, 0]) * [1, 1, .5]), (e_[0] - (.9 if u < .5 else -.5), e_[1] - 2.6, 0)], .012, CREAM)
for i in range(5): ell((TX - 3.3 + i * 1.25, TY + 1.9, .28), (.5, .26, .24), mat("cush", ("#A5241F", "#D9A441", "#1B734E")[i % 3], .9))
BULB = []
for i in range(17):
    u = .02 + i * .06; e_ = roof(np.array(u), np.array(0.)); m = mat("bulb%d" % i, "#FFC061", .3); BULB.append((m, i)); ell(tuple(e_ + [0, -.06, -.14 - .05 * math.sin(i * 1.9) ** 2]), (.06, .06, .08), m)

# ---------- fire, wood, stones, coffee pot ----------
FX, FY = -.98, -1.75; BARK, ASH = mat("bark", "#4A2E1E", .95), mat("ash", "#2A2320", 1); noise_bump(BARK, 14, .9); ell((FX, FY, .0), (.62, .55, .05), ASH)
for i in range(11): a = i * 2 * math.pi / 11 + .2; k = g.uniform(.85, 1.2); ell((FX + .62 * math.cos(a), FY + .54 * math.sin(a), .07), (.13 * k, .12, .10 * k), mat("st%d" % i, ("#8C8078", "#A3968A", "#756B66")[i % 3], .95), (0, 0, a))
for i in range(5): a = i * 2 * math.pi / 5 + .5; tube([(FX + .46 * math.cos(a), FY + .42 * math.sin(a), .10), (FX + .2 * math.cos(a), FY + .18 * math.sin(a), .20), (FX - .07 * math.cos(a), FY - .07 * math.sin(a), .34)], (.075, .07, .055), BARK)
for i in range(9): ell((FX + g.normal(0, .15), FY + g.normal(0, .13), .10), (.06, .05, .04), mat("coal%d" % i, "#FF5A1E", .8, emit=2.2))
POT = mat("pot", "#C8963E", .22, .5); POT.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 1; px, py = 1.62, -1.15
lathe([[.001, 0], [.20, .0], [.25, .10], [.20, .26], [.11, .40], [.13, .50], [.15, .53]], (px, py, .05), POT); lathe([[.15, .53], [.10, .62], [.03, .70], [.035, .76], [.001, .79]], (px, py, .05), POT); tube([(px - .17, py, .26), (px - .34, py, .36), (px - .36, py, .50), (px - .47, py, .56)], (.06, .045, .03, .018), POT); tube([(px + .12, py, .52), (px + .33, py, .50), (px + .34, py, .28), (px + .22, py, .20)], .028, POT)
for x, y in ((1.12, -1.38), (.92, -1.22)): lathe([[.001, 0], [.05, .0], [.075, .05], [.09, .13]], (x, y, .05), WHITE); ell((x, y, .155), (.078, .078, .006), mat("coffee", "#B9852F", .15))
lathe([[.001, .0], [.20, .01], [.27, .07], [.25, .07], [.18, .035]], (1.42, -1.62, .05), WHITE); [ell((1.42 + .09 * math.sqrt(i) * math.cos(i * 2.4) * .8, -1.62 + .09 * math.sqrt(i) * math.sin(i * 2.4) * .8, .135 - .004 * i), (.035, .06, .032), mat("date", "#5B2A14", .25, .6), (0, 0, i)) for i in range(9)]

# ---------- Zado: the body from the family kit, arms and open eyes from the official sheet ----------
SP = cat(np.array([[.001, .10], [.35, .10], [.66, .17], [.88, .31], [1.0, .52], [1.035, .78], [1.01, 1.05], [.92, 1.33], [.75, 1.60], [.50, 1.82], [.25, 1.94], [.001, 1.98]]), 120)   # the sheet's egg
b_ = BLACK.node_tree.nodes["Principled BSDF"]; b_.inputs["Roughness"].default_value = .65; b_.inputs["Coat Weight"].default_value = 0
ZP = Vector((.32, .12, .24)); z = who("zado", ZP, 1.0, 0)
for o in list(z.children):
    if o.name.startswith(("limb", "leaf")): bpy.data.objects.remove(o)
ARC = [o for o in z.children if o.type == "CURVE" and abs(o.data.splines[0].points[0].radius - .034) < 1e-3]; assert len(ARC) == 2, len(ARC)
n0 = set(S.objects)
for s in (-1, 1): p = skin(s * .325, 1.0, -.012); ell(p, (.095, .042, .118), BLACK, (.1, 0, s * .28)); ell(skin(s * .325 + .03, 1.045, .035), (.032, .012, .038), WHITE)
OPEN = list(set(S.objects) - n0)
for o in OPEN: o.parent = z
am = mat("arm", "#66D6A7", .52, .12, .22); am.node_tree.nodes["Principled BSDF"].inputs["Sheen Weight"].default_value = .35; ARM = {}; LEAF = mat("leaf2", "#4FC25A", .45, .1, 0, None, .3)
for s in (-1, 1):
    h = bpy.data.objects.new("shoulder", None); C.objects.link(h); h.parent = z; h.location = (s * .90, -.10, 1.02); ARM[s] = h
    lathe([[.20, .42], [.25, .22], [.25, .02], [.27, -.12], [.22, -.185], [.001, -.19]], (s * .43, -.08, 0), am).parent = z
    U, V = np.meshgrid(np.linspace(0, 1, 40), np.linspace(-1, 1, 21), indexing="ij"); wd = .185 * np.sin(np.pi * np.clip(U, .001, .999) ** .85) ** .75; a = .50 if s > 0 else .36; L_ = np.stack([s * (U * .66 * math.cos(a) - V * wd * math.sin(a)), -.05 * np.sin(U * 3) + .07 * V ** 2 * np.sin(U * 3), U * .66 * math.sin(a) + V * wd * math.cos(a) + .07 * np.sin(U * 3)], -1); mesh("leaf", L_.reshape(-1, 3) + [0, 0, 2.25], gridF(40, 21, False), LEAF).parent = z
    for o in (lathe([[.001, .10], [.13, .06], [.165, -.12], [.175, -.34], [.20, -.56], [.185, -.72], [.10, -.83], [.001, -.86]], (0, 0, 0), am), ell((-s * .17, -.05, -.52), (.075, .075, .12), am, (0, s * .5, 0))): o.parent = h

# ---------- night ----------
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; nn, l = w.node_tree.nodes, w.node_tree.links; tc, sep, ra = (nn.new("ShaderNode" + k) for k in ("TexCoord", "SeparateXYZ", "ValToRGB")); l.new(tc.outputs["Generated"], sep.inputs[0]); l.new(sep.outputs[2], ra.inputs[0]); l.new(ra.outputs[0], nn["Background"].inputs[0])
ra.color_ramp.elements[0].color = lin("#E08A6A"); ra.color_ramp.elements[1].color = lin("#0B1742"); ra.color_ramp.elements[1].position = .42; k_ = ra.color_ramp.elements.new(.09); k_.color = lin("#6A5A9A"); k_ = ra.color_ramp.elements.new(.20); k_.color = lin("#25357A"); nn["Background"].inputs[1].default_value = .62
star = mat("star", "#FFF6DC", emit=5); n = 150; a, b = g.uniform(-.24, .24, n), g.uniform(.09, .34, n); P = np.stack([np.sin(a) * np.cos(b), np.cos(a) * np.cos(b), np.sin(b)], -1) * 240; many("stars", LB, LBF, P, np.tile(np.eye(3), (n, 1, 1)), np.repeat((.07 + .20 * g.random(n) ** 6)[:, None], 3, 1), star)
ell((-22, 200, 42), (5.2, 5.2, 5.2), mat("moon", "#FFF1CC", emit=2.4))
def light(kind, loc, aim, en, c, size):
    d = bpy.data.lights.new(kind, kind); d.energy, d.color = en, lin(c)[:3]; o = bpy.data.objects.new(kind, d); C.objects.link(o); o.location = loc; o.rotation_euler = (Vector(loc) - Vector(aim)).to_track_quat("Z", "Y").to_euler(); setattr(d, {"SUN": "angle", "POINT": "shadow_soft_size"}.get(kind, "size"), size); return o
light("SUN", (-8, 9, 9), (0, 0, 0), .9, "#9DB4FF", .05); light("AREA", (3.5, -9, 5), (0, 0, 1), 330, "#E6ECFF", 6); light("AREA", (4.2, 3.4, 4.2), tuple(ZP + Vector((0, 0, 1.3))), 110, "#FFD9A0", 2)
fire = light("POINT", (FX, FY, .75), (0, 0, 0), 1, "#FF9448", .28); tent = light("AREA", (TX - .6, TY + 1.2, 2.3), (TX - .6, TY + 1.3, 0), 1, "#FFB45E", 3.5)
FLO, FLI = mat("flameo", "#FF4306", emit=1.7), mat("flamei", "#FFA31A", emit=2.6); SPK = mat("spark", "#FFB347", emit=14)
for m in (FLO, FLI): m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0, 0, 0, 1)
def flames(t, k):
    for o in [o for o in S.objects if o.name.startswith("FL")]: me = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
    for i, (dx, dy, r, hh, m) in enumerate(((0, .05, .25, 1.05, FLO), (-.17, .0, .17, .72, FLO), (.18, .02, .16, .66, FLO), (.02, -.14, .15, .66, FLI), (-.10, -.15, .10, .44, FLI), (.12, -.15, .09, .38, FLI))):
        L = hh * k * (1 + .13 * math.sin(t * 13 + i * 2.1) + .08 * math.sin(t * 23 + i)); u = np.linspace(0, 1, 26); a = np.linspace(0, 2 * np.pi, 28, endpoint=False); R = r * (.45 + .55 * k) * np.sin(np.pi * np.clip(u, .002, .998) ** .55) ** .9 * (1 - .35 * u)
        x = np.outer(np.cos(a), R) + dx + (.16 * u ** 1.6 * np.sin(t * 9 + i * 1.7 - u * 4)) * (.4 + .6 * k); y = np.outer(np.sin(a), R) * .8 + dy; o = mesh("FL", np.stack([x + FX, y + FY, np.tile(u * L, (28, 1)) + .13], -1).reshape(-1, 3), gridF(28, 26, True), m); o.visible_shadow = False
    for i in range(26):
        q = (t * .55 + i * .618) % 1; b = 1.7 * math.exp(-1.2 * max(t - 2.1, 0)) if t > 2.1 else 0; s = .020 * (1 - q) * min(k + b, 1.6)
        if k > .5: o = ell((FX + .5 * math.sin(i * 2.4) * q + .1 * math.sin(t * 5 + i), FY + .3 * math.cos(i * 3.1) * q, .5 + (2.2 + b) * q), (s, s, s * 1.7), SPK); o.name = "FL"; o.visible_shadow = False
c = bpy.data.cameras.new("c"); cam = bpy.data.objects.new("c", c); C.objects.link(cam); S.camera = cam; c.sensor_fit = "VERTICAL"; c.sensor_height = 24; c.lens = 36; c.clip_end = 600; c.dof.use_dof = True; c.dof.aperture_fstop = .9
def at(i):
    t = i / FPS; cold = 1 - ease(t, 1.9, 2.4); blow = ease(t, 1.0, 1.45) - ease(t, 1.95, 2.2); k = .30 + .05 * math.sin(t * 7) + .82 * pop(t, 2.05) - .12 * ease(t, 3, 4); joy = ease(t, 2.3, 2.5) * (1 - ease(t, 3.5, 3.9)); warm = ease(t, 3.8, 4.4) * (1 - ease(t, 6.0, 6.4)); bye = ease(t, 6.1, 6.5); hop = abs(math.sin((t - 2.3) * math.pi / .4)) * joy; br = .012 * math.sin(t * 2.1)
    z.location = ZP + Vector((.018 * math.sin(t * 46) * cold * (1 - blow), 0, .24 * hop)); z.rotation_euler = (.03 + .20 * blow - .05 * joy + .05 * warm, .035 * math.sin(t * 2.6) * (1 - cold) - .08 * blow, -.30 * cold - .10 * warm); q = br - .05 * (1 - hop) * joy - .03 * blow; z.scale = (1 - q * .5, 1 - q * .5, 1 + q)
    for s, h in ARM.items():
        out = .30 * (1 - joy) + 2.15 * joy + (1.95 + .28 * math.sin(t * 11)) * bye * (s > 0); out = min(out, 2.4); fwd = 1.15 * cold * (1 - .3 * blow) + (1.25 + .10 * math.sin(t * 4 + s)) * warm; out = out * (1 - .9 * max(cold, warm)); h.rotation_euler = (-fwd, -s * out, s * .35 * max(cold, warm))
    blink = t % 2.7 < .12
    for o in OPEN: o.hide_render = t > 2.25 or blink
    for o in ARC: o.hide_render = not (t > 2.25 or blink)
    flames(t, max(k, .2)); fire.data.energy = 230 * max(k, .15) * (1 + .07 * math.sin(t * 17) + .05 * math.sin(t * 29)); fire.location = (FX, FY, .45 + .4 * k); on_ = 0
    for m, j in BULB: v = pop(t, 3.0 + j * .07); on_ += v / len(BULB); m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = max(v, 0) * 9
    tent.data.energy = 25 + 330 * max(on_, 0); e_ = ease(t, 0, 8); p = Vector((-.15 + .35 * e_, -11.4 + 1.1 * e_, 2.15)); cam.location = p; cam.rotation_euler = (Vector((.12, 0, 1.85)) - p).to_track_quat("-Z", "Y").to_euler(); c.dof.focus_distance = (ZP + Vector((0, -.95, 1)) - p).length
exec(compile("S.render.engine" + W_.split("S.render.engine", 1)[1].split("os.makedirs(")[0], "world.py", "exec"))
S.render.resolution_x, S.render.resolution_y = 1080, 1920; S.view_settings.exposure = .35; S.render.image_settings.file_format = "PNG"; os.makedirs(OUT, exist_ok=True)
for i in FRAMES:
    at(i); S.render.filepath = os.path.join(os.path.abspath(OUT), f"k-{i:03d}.png"); bpy.ops.render.render(write_still=True); assert os.path.getsize(S.render.filepath) > 1000; print("FILM_DONE", i, flush=True)

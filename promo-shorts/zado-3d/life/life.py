# blender -b -P life.py -- OUT x life pct samples kitchen,market,karak,sofa   Zado's ordinary day, every picture all in code.
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); K_ = open(os.path.join(HERE, "../kashta/kashta.py"), encoding="utf-8").read().split("\n# ---------- ")
def part(name): p = [x for x in K_ if x.startswith(name)]; assert len(p) == 1, name; return compile("# " + p[0], name, "exec")
SCENE = sys.argv[-1]; sys.argv[-1] = "0"; assert SCENE in ("kitchen", "market", "karak", "sofa"), SCENE
exec(compile(K_[0], "head", "exec")); exec(part("Zado:"))
ORG = mat("bread", "#D08A42", .8); MINT, TEAL, YEL, GREY = mat("mintp", "#A9E5CB", .6), mat("teal", "#1E7F78", .7), mat("yel", "#F3BE4A", .5), mat("steel", "#C9CED2", .25); GREY.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .9
def light(kind, loc, aim, en, c, size):
    d = bpy.data.lights.new(kind, kind); d.energy, d.color = en, lin(c)[:3]; o = bpy.data.objects.new(kind, d); C.objects.link(o); o.location = loc; o.rotation_euler = (Vector(loc) - Vector(aim)).to_track_quat("Z", "Y").to_euler(); setattr(d, {"SUN": "angle", "POINT": "shadow_soft_size"}.get(kind, "size"), size); return o
def sky(lo, hi, k):
    w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; nn, l = w.node_tree.nodes, w.node_tree.links; tc, sep, ra = (nn.new("ShaderNode" + k_) for k_ in ("TexCoord", "SeparateXYZ", "ValToRGB")); l.new(tc.outputs["Generated"], sep.inputs[0]); l.new(sep.outputs[2], ra.inputs[0]); l.new(ra.outputs[0], nn["Background"].inputs[0]); ra.color_ramp.elements[0].color = lin(lo); ra.color_ramp.elements[1].color = lin(hi); ra.color_ramp.elements[1].position = .45; nn["Background"].inputs[1].default_value = k
def tiles(P0, DU, DV, nu, nv, cols, m, line="#E9E2D2", gap=.05, seed=3):   # a flat wall or floor of square tiles
    r = np.random.default_rng(seed); q = 12; pick = r.integers(0, len(cols), (nu, nv)); pal = np.array([rgb(c) for c in cols]); u = np.linspace(0, nu, nu * q + 1); v = np.linspace(0, nv, nv * q + 1); U, V = np.meshgrid(u, v, indexing="ij")
    c = pal[pick[np.minimum(U.astype(int), nu - 1), np.minimum(V.astype(int), nv - 1)]]; c[(U % 1 < gap) | (V % 1 < gap)] = rgb(line); P = np.array(P0, float) + (U / nu)[..., None] * np.array(DU, float) + (V / nv)[..., None] * np.array(DV, float); return mesh("tiles", P.reshape(-1, 3), gridF(len(u), len(v), False), m, c.reshape(-1, 3))
def pose(at, yaw=0, lean=0, L=(.15, .3, 0), R=(.15, .3, 0), happy=True, sit=False):   # each arm: forward, outward, inward
    z.location = at; z.rotation_euler = (lean, 0, yaw)
    for s, (f, o, i) in ((-1, L), (1, R)): ARM[s].rotation_euler = (-f, -s * o, -s * i)
    for o in OPEN: o.hide_render = happy
    for o in ARC: o.hide_render = not happy
    if sit:
        for o in z.children:
            if o.name.startswith("l") and not o.name.startswith("leaf"): o.rotation_euler = (-1.45, 0, 0); o.location = (0, -.88, .30)
    bpy.context.view_layer.update()
def hand(s, d=(0, 0, 0)): return np.array(ARM[s].matrix_world @ Vector((0, -.02, -.74))) + d
def bulbs(a, b, n, sag, c="#FFC061", e=8):
    a, b = np.array(a, float), np.array(b, float); P = [a + (b - a) * u - [0, 0, sag * 4 * u * (1 - u)] for u in np.linspace(0, 1, n * 3)]; tube(P, .012, BLACK); m = mat("bulb", c, emit=e)
    for p in P[1::3]: ell(p - [0, 0, .09], (.055, .055, .075), m)
def pack(c, s, i):   # one product: a carton with a paler label
    col = ("#E2584A", "#F3BE4A", "#3FA980", "#4C8FC9", "#F28A2E", "#B66BB0", "#F7E8CC")[i % 7]; m = PK.setdefault(col, mat("pk" + col, col, .5)); box(c, s, m, .02); box(np.array(c) - [0, s[1] / 2, 0], (s[0] * .62, .02, s[2] * .34), WHITE, .008)
PK = {}; FLOOR = mat("floor", rough=.28, attr="col"); WALL = mat("wall", rough=.7, attr="col"); aim, cz = 1.95, 2.25

if SCENE == "kitchen":   # morning: Zado cooks behind the counter
    sky("#FFE9CF", "#CFE6FF", .42); aim = 2.1; cz = 2.7
    tiles((-5, 2.6, 0), (10, 0, 0), (0, 0, 7), 25, 17, ("#F4EBDA", "#EFE4CF", "#F7F0E2", "#BFE3D0"), WALL, "#DDD2BC", .07); tiles((-5, -8, 0), (10, 0, 0), (0, 11, 0), 10, 11, ("#D9A878", "#CF9C6C"), FLOOR, "#B98757", .03)
    box((-1.05, 2.5, 3.5), (1.9, .16, 2.2), WOODL, .05); box((-1.05, 2.44, 3.5), (1.66, .1, 1.96), mat("pane", "#BDE3FF", emit=1.5), .02); box((-1.05, 2.37, 3.5), (.07, .08, 1.96), WOODL, .02); box((-1.05, 2.37, 3.5), (1.66, .08, .07), WOODL, .02); box((-1.05, 2.2, 2.36), (2.2, .6, .1), WOODL, .04)
    for x, k in ((-1.6, 1), (-.7, .8)): lathe([[.001, 0], [.16, 0], [.21, .30], [.23, .32]], (x, 2.15, 2.42), ORG, k=k); [ell((x + .16 * math.cos(a) * k, 2.12 + .1 * math.sin(a), 2.42 + (.5 + .1 * math.sin(a * 3)) * k), (.13 * k, .10, .20 * k), GREEN, (0, .5 * math.cos(a), 0)) for a in np.linspace(0, 5.4, 7)]
    for h_, off in ((3.1, 0), (4.1, 3)):
        box((1.35, 2.3, h_), (2.1, .55, .09), WOODL, .03)
        for i in range(4): x = .62 + i * .48; c_ = (ORG, RED, GREEN, YEL, MINT, ORANGE)[(i + off) % 6]; lathe([[.001, 0], [.17, 0], [.18, .05], [.18, .36], [.13, .42]], (x, 2.2, h_ + .05), c_); lathe([[.15, 0], [.15, .09], [.001, .10]], (x, 2.2, h_ + .46), WOOD)
    box((0, -1.62, .42), (7, 1.35, .84), MINT, .06); box((0, -1.65, .88), (7.2, 1.5, .12), mat("top", "#F6EEDF", .25, .4), .04)
    KN = mat("knob", "#C8963E", .3)
    for x in (-1.5, 0, 1.5): box((x, -2.32, .42), (1.3, .06, .62), mat("door", "#8FD6B6", .55), .05); tube([(x - .2, -2.40, .62), (x + .2, -2.40, .62)], .03, KN)
    pose((.12, .10, 1.05), .06, 0, (1.05, .1, .1), (.5, 2.0, 0), True); px, py, pz = -1.02, -1.55, .94; pot = mat("pot", "#E2584A", .22, .6)
    lathe([[.001, 0], [.40, 0], [.47, .06], [.49, .30], [.49, .50], [.52, .53], [.47, .54], [.46, .42]], (px, py, pz), pot); ell((px, py, pz + .45), (.46, .46, .05), mat("soup", "#F0A23A", .25, .3)); [tube([(px + s * .48, py, pz + .36), (px + s * .64, py - .02, pz + .40), (px + s * .48, py, pz + .46)], .035, BLACK) for s in (-1, 1)]
    for i in range(6): ell((px + .28 * math.cos(i * 1.9), py - .1 + .22 * math.sin(i * 1.9), pz + .49), (.09, .08, .05), (RED, GREEN, ORANGE)[i % 3])
    plume((px, py - .1, pz + .6), 9, .16, .42, 1.7, .22, .30); h = hand(1); tube([h + [-.10, -.10, -.25], h + [.04, -.10, .10], h + [.22, -.10, .62]], (.035, .03, .03), WOODL); ell(h + [.26, -.10, .74], (.13, .07, .18), WOODL, (0, .3, 0))
    box((.95, -1.8, .98), (1.15, .75, .07), WOOD, .03); [ell((.62 + i * .27, -1.85 + .1 * (i % 2), 1.13), (.14, .14, .125), RED) for i in range(3)]; [ell((.62 + i * .27, -1.85 + .1 * (i % 2), 1.25), (.05, .05, .02), GREEN) for i in range(3)]; [tube([(.75 + i * .12, -1.55, 1.06), (1.35 + i * .06, -1.60 + i * .05, 1.07)], (.075, .02), ORANGE) for i in range(3)]
    light("AREA", (-5, -4, 6), (0, 0, 1.4), 270, "#FFDDAA", 3); light("AREA", (4.5, -8, 5), (0, 0, 1.6), 130, "#EAF2FF", 5); light("AREA", (2.5, 2.0, 5), (0, 0, 2), 70, "#FFF0D0", 2)
if SCENE == "market":   # Zado rides in the cart with the week's shopping
    sky("#FFFFFF", "#EAF4FF", .34); aim = 1.95; cz = 2.35; tiles((-6, -8, 0), (12, 0, 0), (0, 30, 0), 12, 30, ("#EFF3F2", "#E3EAE8"), FLOOR, "#CBD5D2", .03); r = np.random.default_rng(5); T = mat("shelf", "#F4F6F5", .4)
    for s in (-1, 1):
        box((s * 3.9, 8.5, 2.3), (.1, 17, 4.6), T, .02)
        for j in range(5):
            box((s * 3.3, 8.5, .15 + j * .92), (1.2, 17, .07), T, .02); box((s * 2.69, 8.5, .16 + j * .92), (.03, 17, .13), TEAL if s < 0 else YEL, .01); y = .3
            while y < 16: w_ = r.uniform(.34, .55); hh = r.uniform(.45, .74); col = ("#E2584A", "#F3BE4A", "#3FA980", "#4C8FC9", "#F28A2E", "#B66BB0", "#F7E8CC")[int(y / 2.1 + j * 2 + s) % 7]; m = PK.setdefault(col, mat("pk" + col, col, .5)); box((s * 3.05, y + w_ / 2, .19 + j * .92 + hh / 2), (.6, w_ * .92, hh), m, .03); box((s * 2.745, y + w_ / 2, .19 + j * .92 + hh * .55), (.02, w_ * .6, hh * .36), WHITE, .008); y += w_
    box((0, 17, 3), (9, .2, 6), MINT, .02); [box((i * .62 - 2.2, 16.5, .5 + j * .75), (.52, .5, .6), (RED, GREEN, ORANGE, YEL)[(i + j) % 4], .08) for i in range(8) for j in range(5)]; [box((0, y, 5.6), (1.0, 2.0, .06), mat("lamp", "#FFFFFF", emit=5), .02) for y in (1, 5, 9, 13)]
    pose((0, .15, .80), .05, 0, (.2, 2.2, 0), (.2, 2.2, 0), True); lo, hi = (1.12, -1.10, 1.05, .62), (1.38, -1.32, 1.25, 1.36)   # half width, front, back, height
    def ring(k): a, f_, b_, h_ = (lo[i] + (hi[i] - lo[i]) * k for i in range(4)); return [np.array(p) for p in ((-a, f_, h_), (a, f_, h_), (a, b_, h_), (-a, b_, h_))]
    for k, t_ in ((0, .03), (.2, .016), (.4, .016), (.6, .016), (.8, .016), (1, .05)): q = ring(k); [tube([q[i], q[(i + 1) % 4]], t_, GREY if k < 1 else TEAL) for i in range(4)]
    a_, b_ = ring(0), ring(1); [tube([a_[i] + (a_[(i + 1) % 4] - a_[i]) * u, b_[i] + (b_[(i + 1) % 4] - b_[i]) * u], .014, GREY) for i in range(4) for u in np.linspace(0, 1, 15)[:-1]]
    for sx in (-1, 1):
        tube([(sx * 1.05, -.95, .62), (sx * 1.02, -.95, .22)], .035, GREY); lathe([[.001, -.05], [.13, -.05], [.15, 0], [.13, .05], [.001, .05]], (sx * 1.02, -.95, .15), BLACK, (0, 1.5708, 0))
    box((0, 0, .60), (2.2, 2.1, .03), GREY, .01)
    box((-.98, -.86, 1.12), (.36, .34, .86), WHITE, .05); box((-.98, -1.04, 1.10), (.30, .02, .3), mat("milk", "#4C8FC9", .5), .01); [tube([(.82 + i * .10, -.85 + .05 * i, .75), (1.02 + i * .13, -.86, 1.78 - .1 * i)], (.09, .08), ORG) for i in range(3)]
    [ell((-.55 + i * .21, -.98 + .04 * (i % 2), .78 + .16 * (i % 2)), (.13, .13, .12), (RED, ORANGE, GREEN, RED, YEL, ORANGE)[i]) for i in range(6)]
    light("AREA", (-3, -8, 6), (0, 0, 1.4), 250, "#FFF0DA", 5); light("AREA", (4, -5, 5), (0, 0, 1.4), 100, "#EAF2FF", 4); [light("AREA", (0, y, 5.4), (0, y, 0), 150, "#FFFFFF", 2.5) for y in (2.5, 8, 13)]
if SCENE == "karak":   # a cold evening, a warm cup, the kiosk behind
    sky("#F3A06B", "#27356F", .75); tiles((-14, -8, 0), (28, 0, 0), (0, 15, 0), 28, 15, ("#B9A78F", "#C4B39B", "#AE9C84"), FLOOR, "#8F7F6A", .04); box((0, 30, -.06), (120, 46, .1), mat("road", "#3B3F4C", .35), .01); r = np.random.default_rng(8)
    WN = mat("win", "#FFCB73", emit=3)
    for i in range(26): x = -24 + i * 1.9 + r.uniform(-.4, .4); hh = r.uniform(3, 9) * (1.25 if i % 6 == 1 else 1); y = r.uniform(38, 48); box((x, y, hh / 2), (r.uniform(1.4, 2.3), 2, hh), mat("bl%d" % i, ("#4A4E7A", "#5A5684", "#3E4470")[i % 3], .8), .05); [box((x + dx, y - 1.03, zz), (.24, .03, .34), WN, .01) for dx in (-.5, 0, .5) for zz in np.arange(.8, hh - .4, .75) if r.random() < .55]
    for x, y, h_ in ((-3.3, 9, 4.6), (-5.4, 15, 5.4)):
        tube([(x, y, 0), (x + .1, y, h_ / 2), (x, y, h_)], (.19, .15, .13), WOOD)
        for i in range(13): a = i * 2 * math.pi / 13; tube([(x, y, h_), (x + .9 * math.cos(a), y + .9 * math.sin(a), h_ + .55 + .2 * (i % 2)), (x + 1.8 * math.cos(a), y + 1.8 * math.sin(a), h_ - .35 + .5 * (i % 2))], (.10, .14, .02), GREEN)
    kx = 1.25; box((kx, 4.2, .8), (4.2, 1.3, 1.6), TEAL, .06); [box((kx - 1.86 + i * .62, 3.52, .78), (.5, .05, 1.2), mat("pl", "#25938A", .7), .03) for i in range(7)]; box((kx, 4.1, 1.66), (4.4, 1.6, .12), WOODL, .04); box((kx, 5.6, 2.2), (4.2, .1, 4.4), mat("in", "#E9B877", .8), .02); [tube([(kx + s * 2.05, 3.5, 1.6), (kx + s * 2.05, 3.5, 3.9)], .06, WOOD) for s in (-1, 1)]
    for i in range(12): V_ = np.array([[kx - 2.4 + (i + a) * .4, 5.6 - 3.0 * b, 4.5 - .85 * b - .15 * b * b] for a in (0, 1) for b in np.linspace(0, 1, 9)]); mesh("awn", V_, gridF(2, 9, False), RED if i % 2 else CREAM); lathe([[.2, 0], [.19, -.12], [.12, -.2], [.001, -.23]], (kx - 2.2 + i * .4, 2.6, 3.50), RED if i % 2 else CREAM, k=1)
    for j in range(2): box((kx, 5.4, 2.4 + j * .75), (3.8, .4, .06), WOODL, .02); [lathe([[.001, 0], [.11, 0], [.15, .36], [.16, .37]], (kx - 1.6 + i * .4, 5.35, 2.44 + j * .75), (WHITE, ORG, MINT)[(i + j) % 3]) for i in range(9)]
    tp = (kx - .95, 3.9, 1.72); lathe([[.001, 0], [.36, 0], [.42, .16], [.34, .42], [.16, .52], [.05, .56], [.05, .64], [.001, .66]], tp, GREY); tube([(tp[0] - .38, 3.85, 1.95), (tp[0] - .60, 3.8, 2.08), (tp[0] - .70, 3.8, 2.25)], (.07, .05, .035), GREY); plume((tp[0] - .7, 3.7, 2.35), 8, .10, .34, 1.2, -.2, .35)
    bulbs((kx - 2.4, 2.5, 3.35), (kx + 2.4, 2.5, 3.35), 13, .12)
    pose((-.22, 0, .19), .10, 0, (.2, .45, 0), (1.35, 0, -.12), True); h = hand(1, (.02, -.20, .06)); lathe([[.001, -.26], [.15, -.26], [.17, -.1], [.20, .20], [.215, .22]], h, CREAM); lathe([[.166, -.12], [.182, -.06], [.196, .08]], h * [1, 1, 1], ORG, k=1.0); ell(h + [0, 0, .20], (.195, .195, .02), mat("tea", "#C98545", .2)); plume(h + [0, -.04, .30], 9, .09, .24, 1.05, .14, .42)
    light("AREA", (-4.5, -7, 5), (0, 0, 1.2), 300, "#FFE0C2", 5); light("AREA", (4.5, -5, 3.5), (0, 0, 1.2), 110, "#C5D0FF", 4); light("AREA", (kx, 3.6, 3.9), (kx, 4.6, 1.5), 190, "#FFB768", 2.5); light("AREA", (2.6, 2.2, 3.4), (0, 0, 1.3), 130, "#FFB768", 1.5)
if SCENE == "sofa":   # night in: the lamp, the rain and the phone
    sky("#5A5A8A", "#3A4378", .45); aim = 1.95; cz = 2.35; dune = lambda x, y: 0 * x; tiles((-6, -9, 0), (12, 0, 0), (0, 12, 0), 9, 36, ("#A9714A", "#9C6742", "#B47C54"), FLOOR, "#7E5233", .03); tiles((-6, 2.9, 0), (12, 0, 0), (0, 0, 8), 1, 1, ("#2F7D76",), WALL, "#2F7D76", 0); exec(part("rug:"))
    SF = mat("sofa", "#E3B04B", .95); noise_bump(SF, 70, .4); box((0, 1.0, .45), (3.7, 1.9, .55), SF, .16); box((0, 1.85, 1.15), (3.7, .55, 1.75), SF, .24); [box((s * 1.78, .95, .80), (.50, 2.0, .95), SF, .22) for s in (-1, 1)]; box((0, .75, .80), (3.0, 1.7, .34), SF, .13); [lathe([[.001, 0], [.06, 0], [.09, .2]], (s * 1.6, .15, 0), WOOD) for s in (-1, 1)]
    box((-1.12, 1.25, 1.35), (.80, .28, .78), RED, .13, (-.25, .15, .2)); box((1.15, 1.25, 1.33), (.78, .28, .76), CREAM, .13, (-.25, -.18, -.2))
    box((-.95, 2.8, 4.0), (1.9, .14, 1.9), CREAM, .04); box((-.95, 2.74, 4.0), (1.68, .1, 1.68), mat("npane", "#22336F", .2, emit=.9), .02); box((-.95, 2.67, 4.0), (.06, .06, 1.68), CREAM, .02); r = np.random.default_rng(4); [tube([(x, 2.68, zz), (x - .03, 2.68, zz - .16)], .008, mat("rn", "#BFD4FF", emit=1.4)) for x, zz in zip(r.uniform(-1.72, -.18, 45), r.uniform(3.35, 4.8, 45))]
    [box((.75 + i * .72, 2.82, 3.75 + .35 * (i % 2)), (.56, .06, .72), WOODL, .03) for i in range(2)]; [box((.75 + i * .72, 2.77, 3.75 + .35 * (i % 2)), (.44, .04, .60), CREAM, .02) for i in range(2)]; [ell((.75 + i * .72, 2.73, 3.70 + .35 * (i % 2)), (.13, .02, .16), (MINT, ORANGE)[i]) for i in range(2)]
    pose((-.05, .55, .90), 0, -.08, (.35, .75, 0), (1.45, .1, -.30), True, True); m_ = hand(1, (.02, -.20, .16)); box(m_, (.40, .05, .72), BLACK, .05, (.12, 0, -.15)); ell(m_ + [-.11, -.05, .25], (.045, .02, .045), GREY); light("AREA", tuple(m_ + [0, .10, .10]), (0, -.2, 2.1), 5, "#CFE6FF", .4)
    lx = 1.72; tube([(lx, 2.2, 0), (lx, 2.2, 2.75)], .035, WOOD); SH = mat("shade", "#FFE1A6", .8, emit=1.7); lathe([[.46, 0], [.30, .55]], (lx, 2.2, 2.55), SH, sm=False); light("POINT", (lx - .1, 1.9, 2.6), (0, 0, 0), 90, "#FFC27A", .3)
    lathe([[.001, .5], [.52, .5], [.55, .56], [.52, .60], [.001, .60]], (-1.25, -1.35, 0), WOODL); lathe([[.05, 0], [.08, .5]], (-1.25, -1.35, 0), WOOD); lathe([[.001, .0], [.17, .01], [.27, .17], [.25, .17], [.16, .05]], (-1.35, -1.4, .60), WHITE); r = np.random.default_rng(6); [ell((-1.35 + r.normal(0, .10), -1.4 + r.normal(0, .08), .78 + r.uniform(0, .10)), (.06, .055, .05), CREAM) for i in range(26)]; lathe([[.001, 0], [.09, 0], [.10, .2], [.105, .21]], (-.95, -1.5, .60), RED); plume((-.95, -1.5, .86), 7, .06, .16, .6, .05, .35)
    light("AREA", (-4, -8, 5), (0, 0, 1.3), 260, "#FFDDB8", 5); light("AREA", (4.5, -6, 4), (0, 0, 1.3), 120, "#C8D4FF", 4)

c = bpy.data.cameras.new("c"); cam = bpy.data.objects.new("c", c); C.objects.link(cam); S.camera = cam; c.sensor_fit = "VERTICAL"; c.sensor_height = 24; c.lens = 36; c.clip_end = 600; c.dof.use_dof = True; c.dof.aperture_fstop = 1.1
p = Vector((.1, -11.0, cz)); cam.location = p; cam.rotation_euler = (Vector((0, 0, aim)) - p).to_track_quat("-Z", "Y").to_euler(); c.dof.focus_distance = 10.2
for o in HAZE: o.rotation_euler = (o.location - p).to_track_quat("-Z", "Y").to_euler()
exec(compile("S.render.engine" + W_.split("S.render.engine", 1)[1].split("os.makedirs(")[0], "world.py", "exec"))
S.render.resolution_x, S.render.resolution_y = 1080, 1920; S.view_settings.exposure = .3 if SCENE in ("karak", "sofa") else .1; S.render.image_settings.file_format = "PNG"; os.makedirs(OUT, exist_ok=True)
S.render.filepath = os.path.join(os.path.abspath(OUT), SCENE + ".png"); bpy.ops.render.render(write_still=True); assert os.path.getsize(S.render.filepath) > 1000; print("FILM_DONE", SCENE, flush=True)

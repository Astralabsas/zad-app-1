"""Zado as an actor: every part is built in code and can be posed (eyelids, gaze, brows, mouth, arms, shades, sprout).

Front is -Y, feet on z=0, head top z=3. Colours and proportions follow mini_sheet.jpg.
"""
import bpy, math, random
from mathutils import Vector, Matrix, Euler

sc = bpy.context.scene


def lin(h):
    c = [int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mat(name, color, rough=0.5, metal=0.0, sss=0.0, coat=0.0, sheen=0.0, emit=0.0, bump=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    s = lambda k, v: b.inputs[k].__setattr__("default_value", v)
    s("Base Color", (*lin(color), 1)); s("Roughness", rough); s("Metallic", metal)
    s("Subsurface Weight", sss); s("Subsurface Radius", (0.5, 0.9, 0.6)); s("Subsurface Scale", 0.07)
    s("Coat Weight", coat); s("Coat Roughness", 0.12); s("Sheen Weight", sheen)
    if sss:
        b.subsurface_method = "BURLEY"
    if emit:
        s("Emission Color", (*lin(color), 1)); s("Emission Strength", emit)
    if bump:   # (scale, strength): fine weave or skin grain
        n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = bump[0]
        co = nt.nodes.new("ShaderNodeTexCoord"); nt.links.new(co.outputs["Object"], n.inputs["Vector"])
        bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump[1]; bp.inputs["Distance"].default_value = 0.01
        nt.links.new(n.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs[0], b.inputs["Normal"])
    return m


def mesh(name, verts, faces, m=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate(); me.update()
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    for x in (m if isinstance(m, (list, tuple)) else [m] if m else []):
        me.materials.append(x)
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return o


def grid(name, fn, nu, nv, m=None, wrap=False):
    """fn(u, v) in 0..1 -> point; quads face outward for our front-facing patches."""
    vs = [fn(i / (nu if wrap else nu - 1), j / (nv - 1)) for j in range(nv) for i in range(nu)]
    fs = []
    for j in range(nv - 1):
        for i in range(nu if wrap else nu - 1):
            k = (i + 1) % nu
            fs.append((j * nu + i, j * nu + k, (j + 1) * nu + k, (j + 1) * nu + i))
    return mesh(name, vs, fs, m)


def solid(o, t, bevel=0.0, off=1.0, sub=0):
    s = o.modifiers.new("solid", "SOLIDIFY"); s.thickness, s.offset, s.use_even_offset = t, off, True
    if bevel:
        b = o.modifiers.new("bevel", "BEVEL"); b.width, b.segments, b.limit_method, b.angle_limit = bevel, 3, "ANGLE", math.radians(50)
    if sub:
        o.modifiers.new("sub", "SUBSURF").render_levels = sub
    return o


def ell(name, loc, scale, m, rot=(0, 0, 0), seg=48):
    vs, fs, n = [], [], seg // 2
    for j in range(n + 1):
        a = math.pi * j / n
        for i in range(seg):
            b = math.tau * i / seg
            vs.append((math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), -math.cos(a)))
    for j in range(n):
        for i in range(seg):
            k = (i + 1) % seg
            fs.append((j * seg + i, j * seg + k, (j + 1) * seg + k, (j + 1) * seg + i))
    o = mesh(name, vs, fs, m)
    o.location, o.scale, o.rotation_euler = loc, scale, rot
    return o


def tube(name, pts, radii, m, bevel=1.0, cyclic=False, res=8):
    """Bezier tube through pts; handles are explicit so that animated points stay smooth."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.resolution_u, cu.use_fill_caps = "3D", bevel, res, 16, True
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    sp.use_cyclic_u = cyclic
    for p, c, r in zip(sp.bezier_points, pts, radii):
        p.co, p.radius = c, r
        p.handle_left_type = p.handle_right_type = "AUTO"
    o = bpy.data.objects.new(name, cu)
    sc.collection.objects.link(o)
    cu.materials.append(m)
    return o


REST = {}


def squash(q):   # volume is kept, so he reads as soft instead of resized
    return (1 / math.sqrt(1 - q), 1 / math.sqrt(1 - q), 1 - q)


def pivot(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    sc.collection.objects.link(e)
    REST[name] = Vector(loc)
    e.location = Vector(loc) - (REST[parent.name] if parent else Vector())
    e.parent = parent
    e.rotation_mode = "XYZ"
    return e


def attach(o, p):   # o was built in world space at rest
    o.parent = p
    o.matrix_parent_inverse = Matrix.Translation(-REST[p.name])
    return o


smooth = lambda x: (lambda t: t * t * (3 - 2 * t))(min(max(x, 0.0), 1.0))


def R(z):   # body silhouette: egg dome above 1.9, soft belly under it
    if z >= 1.9:
        return 0.86 * math.sqrt(max(0.0, 1 - ((z - 1.9) / 1.1) ** 2))
    return 0.86 + 0.09 * smooth((1.9 - z) / 0.8) - 0.17 * smooth((0.98 - z) / 0.42)


def P(th, z, off=0.0):   # point on the body: th=0 is the front, +th is +X
    r = R(z) + off
    return Vector((r * math.sin(th), -r * math.cos(th), z))


class Zado:
    def __init__(self):
        M = self.M = dict(
            mint=mat("mint", "#6BE8B4", 0.45, sss=0.35, coat=0.22, sheen=0.12, bump=(90, 0.05)),
            suit=mat("suit", "#0D0E11", 0.72, sheen=0.07, bump=(260, 0.35)),
            satin=mat("satin", "#0C0D10", 0.32, coat=0.3, bump=(260, 0.1)),
            shirt=mat("shirt", "#FFFDF6", 0.7, sheen=0.05, bump=(220, 0.2)),
            gloss=mat("gloss", "#08090A", 0.16, coat=1.0), leather=mat("leather", "#0B0A0A", 0.24, coat=0.8, bump=(60, 0.06)),
            leaf=mat("leaf", "#6CC24A", 0.42, sss=0.3, coat=0.25, bump=(40, 0.1)), eye=mat("eye", "#050807", 0.05, coat=1.0),
            iris=mat("iris", "#1B734E", 0.15, coat=1.0), spark=mat("spark", "#FFFFFF", 0.2, emit=3.0),
            ink=mat("ink", "#17382B", 0.5), mouth=mat("mouth", "#6E1B25", 0.5), tongue=mat("tongue", "#FF8088", 0.4, coat=0.4),
            teeth=mat("teeth", "#FFFDF8", 0.3), gold=mat("gold", "#E2A93A", 0.22, metal=1.0))
        self.root = pivot("root", (0, 0, 0))
        self.torso = pivot("torso", (0, 0, 0.6), self.root)
        self.head = pivot("head", (0, 0, 1.5), self.torso)
        self.shades = pivot("shades", (0, 0.1, 2.18), self.head)
        self.sprout = pivot("sprout", (0, 0, 2.97), self.head)
        self._skin(); self._face(); self._shades(); self._sprout(); self._suit(); self._legs(); self._arms()

    # ---------------------------------------------------------------- head
    def _skin(self):
        zs = [1.3 + 0.6 * j / 24 for j in range(24)] + [1.9 + 1.1 * math.sin(math.pi / 2 * j / 72) for j in range(73)]
        n = 192
        vs, fs = [], []
        for z in zs:
            r = max(R(z) - 0.05 * smooth((1.66 - z) / 0.12), 0.0005)
            vs += [(r * math.sin(math.tau * i / n), -r * math.cos(math.tau * i / n), z) for i in range(n)]
        for j in range(len(zs) - 1):
            for i in range(n):
                k = (i + 1) % n
                fs.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
        m = self.M["mint"]
        o = mesh("skin", vs, fs, m)
        col = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        a, b = lin("#6BE8B4"), lin("#FF7088")
        for i, v in enumerate(o.data.vertices):
            th = math.atan2(v.co.x, -v.co.y)
            w = max(math.exp(-(((th - s * 0.72) * 0.85 / 0.155) ** 2 + ((v.co.z - 1.90) / 0.115) ** 2)) for s in (-1, 1)) * 0.8
            col.data[i].color = (*[a[k] * (1 - w) + b[k] * w for k in range(3)], 1)
        skin = m.copy(); skin.name = "skin"
        nt = skin.node_tree
        at = nt.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Col"
        nt.links.new(at.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
        o.data.materials[0] = skin
        attach(o, self.head)

    def _face(self):
        M = self.M
        self.eyes, self.lids, self.lows, self.brows, self.irises, self.shut = [], [], [], [], [], []
        for s in (-1, 1):
            c = P(s * 0.42, 2.2, -0.012)
            e = pivot(f"eye{s}", c, self.head)
            e.rotation_euler = (math.radians(-9), 0, s * 0.42)
            e.scale = (0.135, 0.085, 0.185)
            self.eyes.append(e)
            for nm, loc, sca, mm in (("ball", (0, 0, 0), (1, 1, 1), M["eye"]), ("iris", (0, -0.30, -0.22), (0.72, 0.74, 0.62), M["iris"]),
                                     ("pupil", (0, -0.34, -0.12), (0.62, 0.74, 0.62), M["eye"]),
                                     ("spark", (-0.30, -0.86, 0.42), (0.26, 0.16, 0.2), M["spark"]), ("spark2", (0.32, -0.92, -0.28), (0.11, 0.1, 0.09), M["spark"])):
                part = ell(nm, loc, sca, mm); part.parent = e
                if nm in ("iris", "pupil"): self.irises.append((part, Vector(loc)))
            # what a closed eye looks like: one soft lash curve lying on the skin, as on the character sheet
            ln = tube("shut", [P(s * 0.42 + 0.15 * q, 2.185 - 0.055 * (1 - q * q), 0.010) for q in (-1, -0.6, -0.2, 0.2, 0.6, 1)], (0.5, 0.95, 1.1, 1.1, 0.95, 0.5), M["ink"], 0.021)
            sp = pivot(f"shut{s}", P(s * 0.42, 2.17), self.head); attach(ln, sp); self.shut.append(sp)
            for up, store in ((1, self.lids), (-1, self.lows)):
                # front hemisphere: closed at rotation 0, hidden inside the head at 180 degrees
                lid = grid("lid", lambda u, v, up=up: Vector((math.cos(math.pi * u), -math.sin(math.pi * u) * math.sin(math.pi * v),
                           up * math.sin(math.pi * u) * math.cos(math.pi * v))) * 1.09, 40, 28, M["mint"])
                lid.parent = e
                if up == 1:   # lash line on the edge that travels down
                    t = tube("lash", [(1.1 * math.cos(math.pi * i / 10), -0.05, -1.1 * math.sin(math.pi * i / 10)) for i in range(11)], [0.5] + [1] * 9 + [0.5], M["ink"], 0.085)
                    t.parent = lid
                store.append(lid)
            br = tube("brow", [P(s * (0.42 + d), 2.45 + h, 0.012) for d, h in ((-0.15, -0.012), (0, 0.03), (0.16, 0.0))], (0.7, 1, 0.55), M["ink"], 0.024)
            bp = pivot(f"brow{s}", P(s * 0.42, 2.45), self.head)
            attach(br, bp)
            self.brows.append(bp)
        # mouth: ink rim, dark inside, tongue. Shape keys are blended by the lip sync.
        shapes = {"smile": (0.125, 0.0, 0.05), "ah": (0.135, 0.21, 0.035), "oh": (0.075, 0.15, 0.0), "ee": (0.165, 0.09, 0.05), "grin": (0.20, 0.16, 0.08), "flat": (0.085, 0.0, 0.0)}
        self.mouth = []
        n, rings = 48, 9
        for layer, mm, pad, lift in (("rim", M["ink"], 0.017, 0.006), ("in", M["mouth"], 0.0, 0.010), ("tongue", M["tongue"], -1, 0.014)):
            def pts(w, op, sm):
                out = []
                for j in range(rings):
                    q = j / (rings - 1)
                    for i in range(n):
                        a = math.tau * i / n
                        x, z = math.cos(a) * q, math.sin(a) * q
                        if pad >= 0:
                            hw, up, dn = w + pad, op * 0.22 + pad, op * 0.78 + pad
                            if pad == 0 and op < 0.01:
                                hw, up, dn = w * 0.5, 0.0004, 0.0004
                            zz = z * (up if z > 0 else dn)
                        else:
                            hw = w * 0.62
                            zz = -op * 0.50 + z * op * 0.2
                        xx = x * hw
                        zz += sm * ((xx / max(w, 0.01)) ** 2) - sm * 0.5
                        out.append(P(xx / 0.86, 1.86 + zz, lift))
                return out
            fs = []
            for j in range(rings - 1):
                for i in range(n):
                    k = (i + 1) % n
                    fs.append((j * n + i, (j + 1) * n + i, (j + 1) * n + k, j * n + k))
            o = mesh("mouth_" + layer, pts(*shapes["smile"]), fs, mm)
            o.shape_key_add(name="Basis")
            for k in list(shapes)[1:]:
                kb = o.shape_key_add(name=k)
                for i, c in enumerate(pts(*shapes[k])):
                    kb.data[i].co = c
            attach(o, self.head)
            self.mouth.append(o)

    def _shades(self):
        M = self.M
        lens = bpy.data.materials.new("lens"); lens.use_nodes = True
        nt = lens.node_tree; nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial"); mx = nt.nodes.new("ShaderNodeMixShader")
        tr = nt.nodes.new("ShaderNodeBsdfTransparent"); tr.inputs[0].default_value = (0.055, 0.06, 0.065, 1)
        gl = nt.nodes.new("ShaderNodeBsdfGlossy"); gl.inputs["Roughness"].default_value = 0.03
        fr = nt.nodes.new("ShaderNodeFresnel"); fr.inputs[0].default_value = 1.7
        for a, b in ((fr.outputs[0], mx.inputs[0]), (tr.outputs[0], mx.inputs[1]), (gl.outputs[0], mx.inputs[2]), (mx.outputs[0], out.inputs[0])):
            nt.links.new(a, b)

        def way(a, k, s):   # wayfarer outline, k scales around the lens centre
            c, n = math.cos(a), math.sin(a)
            x = math.copysign(abs(c) ** 0.52, c) * 0.29 * k
            z = math.copysign(abs(n) ** 0.55, n) * 0.225 * k
            x *= 1 + 0.16 * z / 0.225
            z += 0.045 * max(0, x / 0.29) * max(0, z / 0.225)
            return s * (x + 0.40), z + 2.18

        def bend(x, z, d=0.0):
            return Vector((x, -(math.sqrt(1.30 ** 2 - x * x) - 0.355) - d + 0.05 * (2.18 - z), z))
        N = 96
        for s in (-1, 1):
            vs, fs = [], []
            for j, k in enumerate((1.0, 1.10, 1.23)):
                vs += [bend(*way(math.tau * i / N, k, s)) for i in range(N)]
            for j in range(2):
                for i in range(N):
                    q = (i + 1) % N
                    f = (j * N + i, (j + 1) * N + i, (j + 1) * N + q, j * N + q)
                    fs.append(f if s > 0 else f[::-1])
            attach(solid(mesh("rim", vs, fs, M["gloss"]), 0.075, 0.018, 0), self.shades)
            vs = [bend(*way(math.tau * i / N, k, s), 0.0) for k in (0.01, 0.35, 0.7, 1.04) for i in range(N)]
            fs = [(j * N + i, (j + 1) * N + i, (j + 1) * N + (i + 1) % N, j * N + (i + 1) % N) for j in range(3) for i in range(N)]
            attach(mesh("glass", vs, [f if s > 0 else f[::-1] for f in fs], lens), self.shades)
            corner = bend(s * 0.80, 2.33)
            attach(tube("temple", [corner, Vector((s * 0.865, -0.42, 2.30)), Vector((s * 0.845, 0.05, 2.25)), Vector((s * 0.72, 0.46, 2.10))], (1, 0.95, 0.9, 0.7), M["gloss"], 0.036), self.shades)
            attach(ell("stud", bend(s * 0.73, 2.35, 0.045), (0.022, 0.012, 0.014), M["gold"], seg=16), self.shades)
        attach(tube("bridge", [bend(-0.13, 2.25), bend(0, 2.285), bend(0.13, 2.25)], (1, 0.9, 1), M["gloss"], 0.036), self.shades)

    def _sprout(self):
        M = self.M
        attach(tube("stem", [(0, 0, 2.93), (0, 0.01, 3.10), (0, 0, 3.27)], (1.35, 0.85, 1.0), M["leaf"], 0.055), self.sprout)
        self.leaves = []
        for s in (-1, 1):
            lp = pivot(f"leaf{s}", (0, 0, 3.25), self.sprout)

            def f(u, v, s=s):
                w = 0.215 * math.sin(math.pi * min(1, u * 0.97 + 0.02) ** 0.85) ** 0.8 * (1 - 0.25 * u)
                q = (v - 0.5) * 2
                x = 0.02 + 0.68 * u
                z = 0.42 * u ** 0.75 - 0.12 * u * u + 0.10 * abs(q) ** 1.6 * w / 0.2 + 0.012 * abs(math.sin(9 * u + 3 * abs(q)))
                return Vector((s * x, q * w - 0.03 * u, 3.25 + z))
            lf = solid(grid("leaf", f, 34, 21, M["leaf"]), 0.03, 0, 0, 1)
            attach(lf, lp)
            attach(tube("rib", [f(u, 0.5) + Vector((0, 0, 0.018)) for u in (0.0, 0.35, 0.7, 0.96)], (1, 0.8, 0.5, 0.2), M["leaf"], 0.016), lp)
            self.leaves.append(lp)

    # ---------------------------------------------------------------- clothes
    def _suit(self):
        M = self.M
        put = lambda o: attach(o, self.torso)
        zb, zt, ze = 0.60, 1.66, 1.04   # hem, collar, button

        def open_(z):   # half angle of the front opening
            return 0.002 + (0.81 * ((z - ze) / (zt - ze)) ** 0.92 if z > ze else 0.20 * smooth((0.86 - z) / 0.3))

        def jk(u, v):
            z = zb + (zt - zb) * v
            a = open_(z)
            return P(a + (math.tau - 2 * a) * u, z, 0.045 + 0.02 * smooth((0.8 - z) / 0.2) + 0.006 * math.sin(7 * (u * math.tau) + 9 * z) * smooth((1.2 - z) / 0.4))
        put(solid(grid("jacket", jk, 150, 60, M["suit"]), 0.04, 0.012))
        put(grid("shirt", lambda u, v: P(-1.05 + 2.1 * u, 0.98 + 0.70 * v, 0.022), 60, 40, M["shirt"]))
        for s in (-1, 1):
            def lap(u, v, s=s):
                z = ze - 0.02 + (1.45 - ze) * v
                w = 0.03 + 0.31 * smooth(v * 1.05) ** 0.9
                return P(s * (open_(z) - 0.015 + w * u), z + 0.06 * u * v, 0.095 - 0.02 * u)

            def col(u, v, s=s):
                z = 1.455 + 0.225 * v
                return P(s * (open_(z) - 0.015 + (0.23 + 0.05 * v) * u), z + 0.02 * u * (1 - v), 0.10 - 0.018 * u)
            put(solid(grid("lapel", lap if s > 0 else lambda u, v: lap(1 - u, v), 14, 30, M["satin"]), 0.026, 0.008))
            put(solid(grid("notch", col if s > 0 else lambda u, v: col(1 - u, v), 12, 10, M["suit"]), 0.026, 0.008))

            def flap(u, v, s=s):   # shirt collar point
                th = 0.10 + 0.62 * u
                top = 1.665 + 0.035 * u
                drop = 0.245 * (1 - u) ** 0.75 + 0.05
                return P(s * (th + 0.06 * (1 - v) * (1 - u)), top - drop * (1 - v), 0.075 + 0.03 * (1 - v))
            put(solid(grid("flap", flap if s > 0 else lambda u, v: flap(1 - u, v), 20, 10, M["shirt"]), 0.02, 0.006))
            put(solid(grid("pocket", lambda u, v, s=s: P(s * 0.66 + 0.2 * (u - 0.5) * 2, 0.86 + 0.085 * v + 0.015 * s * u, 0.078), 12, 5, M["suit"]), 0.022, 0.008))
        put(solid(grid("breast", lambda u, v: P(0.60 + 0.24 * u, 1.24 + 0.05 * v + 0.03 * u, 0.078), 10, 4, M["suit"]), 0.018, 0.006))
        put(solid(grid("square", lambda u, v: P(0.63 + 0.18 * u, 1.28 + v * (0.07 + 0.05 * abs(math.sin(u * math.pi * 2))) + 0.03 * u, 0.084), 16, 6, M["shirt"]), 0.014, 0.004))
        put(tube("collar", [P(0.72 + (math.tau - 1.44) * i / 14, 1.68 + 0.02 * math.sin(math.pi * i / 14), 0.045) for i in range(15)], [1] * 15, M["suit"], 0.05))
        for z in (1.0, 0.83):
            put(ell("button", P(0.075, z, 0.092), (0.034, 0.014, 0.034), M["gloss"], (0, 0, 0), 20))

        def tie(u, v):
            z = 1.50 - 0.50 * v
            w = 0.05 + 0.062 * v
            return P((u - 0.5) * 2 * w, z, 0.062 + 0.022 * math.cos((u - 0.5) * math.pi))
        put(solid(grid("tie", lambda u, v: tie(1 - u, v), 12, 24, M["satin"]), 0.02, 0.005))
        put(solid(grid("knot", lambda u, v: P((0.5 - u) * 2 * (0.085 - 0.032 * v), 1.625 - 0.145 * v, 0.085 + 0.045 * math.cos((u - 0.5) * math.pi) * math.sin(math.pi * (0.15 + 0.7 * v))), 14, 12, M["satin"]), 0.03, 0.01))
        put(ell("pin", P(0, 1.25, 0.10), (0.07, 0.012, 0.012), M["gold"], seg=16))

    def _legs(self):
        M = self.M
        attach(grid("pelvis", lambda u, v: Vector((math.sin(-u * math.tau) * (0.30 + 0.50 * smooth(v * 1.3)), math.cos(u * math.tau) * -(0.26 + 0.50 * smooth(v * 1.3)), 0.40 + 0.34 * v)), 64, 16, M["suit"], True), self.torso)
        for s in (-1, 1):
            attach(tube("leg", [(s * 0.36, 0, 0.72), (s * 0.35, -0.02, 0.42), (s * 0.35, -0.02, 0.15)], (1.45, 1.2, 1.0), M["suit"], 0.255), self.root)

            def shoe(u, v, s=s):
                a = math.tau * u
                r = math.sin(math.pi * (0.5 + 0.5 * v))
                y = math.cos(a)
                L = 0.38 if y > 0 else 0.22
                return Vector((s * 0.37 + math.sin(-a) * 0.225 * r ** 0.5, -0.06 - y * L * r ** 0.55, 0.045 + (0.17 + 0.05 * -y * r) * v))
            attach(grid("shoe", shoe, 48, 14, M["leather"], True), self.root)
            attach(solid(grid("sole", lambda u, v, s=s: Vector((s * 0.37 + math.sin(-math.tau * u) * 0.24, -0.06 - math.cos(math.tau * u) * (0.40 if math.cos(math.tau * u) > 0 else 0.235), 0.055 * v)), 48, 3, M["gloss"], True), 0.02), self.root)

    # ---------------------------------------------------------------- arms
    def _arms(self):
        M = self.M
        self.arms, self.hands = {}, {}
        for s in (-1, 1):
            t = tube(f"arm{s}", [(s * 0.8, 0, 1.4), (s * 1.0, 0, 1.2), (s * 1.1, 0, 0.95)], (1.12, 1.0, 0.92), M["suit"], 0.185)
            for p in t.data.splines[0].bezier_points:
                p.handle_left_type = p.handle_right_type = "FREE"
            attach(t, self.torso)
            self.arms[s] = t
            h = pivot(f"hand{s}", (s * 1.1, 0, 0.95), self.torso)
            h.rotation_mode = "QUATERNION"
            # local space: +Z fingers, -Y back of the hand, +Y the palm, thumb toward +s X
            bits = [((0, 0, 0.13), (0.125, 0.085, 0.135))]
            bits += [((x, 0.012, 0.265 + dz), (0.047, 0.05, 0.095)) for x, dz in ((-0.078, -0.012), (0, 0.012), (0.078, -0.012))]
            bits += [((s * 0.13, 0.03, 0.13), (0.045, 0.047, 0.095))]
            vs, fs = [], []
            for i, (c, r) in enumerate(bits):
                e = ell("tmp", (0, 0, 0), (1, 1, 1), None, seg=24)
                rot = Euler((0, s * 0.65 if i == 4 else 0, 0)).to_matrix()
                base = len(vs)
                vs += [rot @ Vector((v.co.x * r[0], v.co.y * r[1], v.co.z * r[2])) + Vector(c) for v in e.data.vertices]
                fs += [tuple(base + k for k in p.vertices) for p in e.data.polygons]
                bpy.data.objects.remove(e, do_unlink=True)
            hm = mesh("handmesh", vs, fs, M["mint"])
            rm = hm.modifiers.new("fuse", "REMESH"); rm.mode, rm.voxel_size, rm.use_smooth_shade = "VOXEL", 0.012, True
            sm = hm.modifiers.new("soft", "SMOOTH"); sm.factor, sm.iterations = 0.5, 6
            hm.parent = h
            c1 = tube("cuff", [(0, 0, -0.05), (0, 0, 0.035)], (1, 1), M["shirt"], 0.158)
            c1.parent = h
            ell("link", (-s * 0.15, -0.05, -0.005), (0.02, 0.02, 0.02), M["gold"], seg=16).parent = h
            self.hands[s] = h

    # ---------------------------------------------------------------- pose: a dict of numbers -> keyframes on frame f
    def pose(self, f, p):
        g = p.get
        k = lambda o, path: o.keyframe_insert(path, frame=f)
        self.root.location = (g("x", 0), 0, g("z", 0)); k(self.root, "location")
        self.root.rotation_euler = (0, 0, g("turn", 0)); k(self.root, "rotation_euler")
        q = g("squash", 0)   # + is squashed
        self.torso.scale = squash(q); k(self.torso, "scale")
        self.torso.rotation_euler = (g("lean", 0), g("sway", 0), 0); k(self.torso, "rotation_euler")
        self.torso.location = (0, 0, 0.6 - 0.35 * q); k(self.torso, "location")
        self.head.rotation_euler = (g("nod", 0), g("tilt", 0), g("look", 0)); k(self.head, "rotation_euler")
        d = g("up", 0)       # shades: 0 on the eyes, 1 lifted to the forehead (they hinge at the ears)
        self.shades.location = Vector((0, 0.1 + 0.24 * max(d, 0), 0.68)); k(self.shades, "location")
        self.shades.rotation_euler = (-0.68 * d, g("skew", 0), 0); k(self.shades, "rotation_euler")
        gx, gz = g("gx", 0), g("gz", 0)
        for i, s in enumerate((-1, 1)):
            self.eyes[i].location = P(s * 0.42 + 0.03 * gx, 2.2 + 0.02 * gz, -0.012 - 0.05 * max(g("blink", 0), g("wink", 0) if s > 0 else 0)) - REST["head"]; k(self.eyes[i], "location")
            for part, at in self.irises[2 * i:2 * i + 2]:
                part.location = at + Vector((0.24 * gx, 0.05 * abs(gx), 0.16 * gz)); k(part, "location")
            b = max(g("blink", 0), g("wink", 0) if s > 0 else 0)
            self.eyes[i].scale = (0.135 * (1 + 0.05 * b), 0.085 * (1 - 0.62 * b), 0.185 * (1 - 0.28 * b)); k(self.eyes[i], "scale")
            self.shut[i].scale = (1, 1, 1) if b > 0.65 else (0, 0, 0); k(self.shut[i], "scale")
            # lids rest behind the eye (inside the head) and swing over the front to close
            self.lids[i].rotation_euler = (-math.pi * (1 - max(b, g("lid", 0.1))), 0, 0); k(self.lids[i], "rotation_euler")
            self.lows[i].rotation_euler = (math.pi * (1 - g("low", 0.0)), 0, 0); k(self.lows[i], "rotation_euler")
            br = g("browR" if s > 0 else "browL", g("brow", 0))
            self.brows[i].location = P(s * 0.42, 2.45 + 0.075 * br) - REST["head"]; k(self.brows[i], "location")
            self.brows[i].rotation_euler = (0, s * g("angry", 0), 0); k(self.brows[i], "rotation_euler")
        for o in self.mouth:
            for name in ("ah", "oh", "ee", "grin", "flat"):
                kb = o.data.shape_keys.key_blocks[name]
                kb.value = min(1, max(0, g(name, 0)))
                kb.keyframe_insert("value", frame=f)
        self.sprout.rotation_euler = (g("sx", 0), g("sy", 0), 0); k(self.sprout, "rotation_euler")
        for i, s in enumerate((-1, 1)):
            self.leaves[i].rotation_euler = (g("sx", 0) * 0.8, s * -g("flap", 0) + g("sy", 0) * 0.7, 0); k(self.leaves[i], "rotation_euler")
        for s, nm in ((-1, "L"), (1, "R")):
            w = Vector(g("arm" + nm, (s * 1.22, -0.10, 0.92)))
            face = Vector(g("palm" + nm, (-s * 1, 0.3, 0)))
            sh = Vector((s * 0.84, -0.02, 1.40))
            out = Vector((s * 0.30, 0.10, -0.16)) * (0.6 + 0.4 * min(1.0, (w - sh).length))
            el = (sh + w) / 2 + out * g("bend" + nm, 0.6)
            t = (w - sh) * 0.27
            pts = self.arms[s].data.splines[0].bezier_points
            d0, d2 = (el - sh) * 0.4, (w - el) * 0.4
            for bp, c, tan in zip(pts, (sh, el, w), (d0, t, d2)):
                bp.co, bp.handle_left, bp.handle_right = c, c - tan, c + tan
                for path in ("co", "handle_left", "handle_right"):
                    bp.keyframe_insert(path, frame=f)
            h = self.hands[s]
            z = Vector(g("point" + nm, tuple(d2))).normalized()
            y = (face - z * face.dot(z)).normalized()
            m = Matrix((y.cross(z), y, z)).transposed()
            h.location = w - REST["torso"]; k(h, "location")
            qn = m.to_quaternion()
            if getattr(self, "_q", {}).get(s) is not None and self._q[s].dot(qn) < 0:
                qn.negate()
            self.__dict__.setdefault("_q", {})[s] = qn.copy()
            h.rotation_quaternion = qn; k(h, "rotation_quaternion")


def shade_grip(up, s=1, head=(0, 0, 0)):   # torso-space point on the outer corner of the shades, for the hand to hold
    v = Euler((-0.68 * up, 0, 0)).to_matrix() @ Vector((s * 0.93, -0.66, 0.02)) + Vector((0, 0.1 + 0.24 * max(up, 0), 0.68))
    return Euler(head).to_matrix() @ v + REST["head"]

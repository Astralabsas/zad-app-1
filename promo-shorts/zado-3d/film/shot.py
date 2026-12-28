# blender -b -P shot.py -- OUT ASSETS SHOT pct samples WAV frames   Episode shots: the same world, characters that move. frames is "0,3,6" at 12 a second (drawn on twos, like hand animation).
import sys, os, math, wave
HERE = os.path.dirname(os.path.abspath(__file__)); W_ = open(os.path.join(HERE, "world.py"), encoding="utf-8").read()
ARG = sys.argv[sys.argv.index("--") + 1:]; WAV, FRAMES = ARG[5], [int(v) for v in ARG[6].split(",")]
SET, REST = W_.split("LENS = dict(")   # the set, then the lens and render lines
exec(compile(SET, "world.py", "exec"))
FPS = 12; T3 = Matrix.Translation
def gone(name):
    e = S.objects[name]
    for o in list(e.children) + [e]: bpy.data.objects.remove(o)
def ease(t, a, b): u = min(max((t - a) / (b - a), 0), 1); return u * u * (3 - 2 * u)
def pop(t, a, d=.45): u = max(t - a, 0) / d; return 0 if u <= 0 else 1 - math.exp(-5.2 * u) * math.cos(8.5 * u)   # arrives past the mark, then settles
def loud(path):   # how open the mouth is on each frame, from the voice itself
    with wave.open(path) as w: r = w.getframerate(); d = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float)[::w.getnchannels()] / 32768
    e = np.array([np.sqrt(np.mean(d[int(i * r / FPS):int((i + 1) * r / FPS)] ** 2)) for i in range(int(len(d) / r * FPS))]); return np.clip(e / np.percentile(e, 90), 0, 1.15)
class Rig:
    def __init__(s, e):
        s.e, s.at, s.sc, s.yaw = e, Vector(e.location), Vector(e.scale), e.rotation_euler.z; s.arm, s.eye, s.brow, s.mouth = {}, {}, {}, []
        for o in e.children:
            P = [v.co for v in o.data.vertices] if o.type == "MESH" else [Vector(q.co[:3]) for q in o.data.splines[0].points]; m = sum(P, Vector()) / len(P); k = 1 if m.x > 0 else -1
            if o.name.startswith("limb") and m.z > .4: s.arm[k] = o
            elif o.name.startswith("mouth") or (o.type == "MESH" and abs(m.x) < .02 and .6 < m.z < .72 and m.y < -.5 and o.name.startswith("e")): s.mouth.append(o)
            elif o.type == "MESH" and .2 < abs(m.x) < .45 and .9 < m.z < 1.1 and m.y < -.5: s.eye.setdefault(k, []).append(o)
            elif o.type == "CURVE" and 1.2 < m.z < 1.32 and abs(m.x) > .2: s.brow[k] = (o, m)
        for L in s.eye.values(): L.sort(key=lambda o: -max(o.dimensions)); [setattr(o, "hide_render", True) for o in L[2:]]   # the second glint slides off the eye and reads as a tear
        for o, _ in s.brow.values(): o.data.bevel_depth = 1.9
        assert len(s.arm) == 2 and len(s.brow) == 2 and len(s.mouth) == 2, (e.name, s.arm, s.brow, s.mouth)
    def pose(s, dz=0, dx=0, yaw=0, lean=0, nod=0, sq=0, arm=(0, 0), mouth=.3, look=0, blink=0, angry=0):
        s.e.location = s.at + Vector((dx, 0, dz)); s.e.rotation_euler = (nod, lean, s.yaw + yaw); s.e.scale = (s.sc.x * (1 - sq * .5), s.sc.y * (1 - sq * .5), s.sc.z * (1 + sq))
        for k, o in s.arm.items(): p = Vector((k * .96, -.22, .86)); a = arm[k > 0]; o.matrix_basis = T3(p) @ Matrix.Rotation(-k * a, 4, "Y") @ Matrix.Diagonal((1, 1, 1 + .22 * min(abs(a), 1), 1)) @ T3(-p)
        for k, L in s.eye.items():
            for o in L: p = Vector((k * .325, 0, 1.0)); o.matrix_basis = T3(p + Vector((look, 0, 0))) @ Matrix.Diagonal((1, 1, max(1 - blink, .08), 1)) @ T3(-p)
        for k, (o, m) in s.brow.items(): o.matrix_basis = T3(m + Vector((0, -.03 * angry, -.055 * angry))) @ Matrix.Rotation(-k * .55 * angry, 4, "Y") @ T3(-m)
        sad = angry > .5
        for o in s.mouth: o.hide_render = sad and o.name.startswith("e"); p = Vector((0, 0, .80)); o.matrix_basis = T3(p) @ (T3((0, -.012, -.125 * max(mouth, .16))) @ Matrix.Diagonal((.72 + .30 * mouth, 1, -max(mouth, .16) * .85, 1)) if sad else Matrix.Diagonal((.82 + .22 * mouth, 1, max(mouth, .10), 1))) @ T3(-p)
for n_ in ("zado", "felfool"): gone(n_)
for e_ in [e for e in S.objects if e.name.startswith("bf") and (e.location - Vector((-1.5, .4, 2.6))).length < .1]: gone(e_.name)   # it flew across the neighbour's face
F0 = on(-1.05, 2.3); hero = Rig(who("felfool", F0, .80, -.08, (0, 0), 0, "open")); neighbour = Rig(S.objects["maamoul"])
# the dates he is enjoying on the bench
PL = S.objects["maamoul"]; dt = mat("date", "#6B3216", .25, .6); [setattr(o, "parent", PL) for o in [lathe([[.001, 0], [.30, .01], [.44, .10], [.40, .10], [.28, .05]], (0, -1.18, .42), WHITE)] + [ell((.10 * math.sqrt(i) * math.cos(i * 2.4), -1.18 + .10 * math.sqrt(i) * math.sin(i * 2.4), .52 - .004 * i), (.055, .085, .05), dt, (0, 0, i)) for i in range(12)]]
HEDGE = SRC["periwinkle_plant"]; BUSH = [put(HEDGE[i % len(HEDGE)], F0[0] + x, F0[1] - y, 1.0, -.05, .05, cap=h_) for i, (x, y, h_) in enumerate(((-1.0, .95, .74), (-.62, 1.10, .66), (-.2, 1.18, .60), (.25, 1.16, .64), (.7, 1.05, .70), (1.1, .90, .78), (-.8, 1.75, .5), (-.25, 1.9, .42), (.35, 1.85, .46), (.85, 1.7, .5)))]; B0 = [Euler(b.rotation_euler) for b in BUSH]
V_ = loud(WAV); T0 = .12   # the voice starts one drawing after the picture
c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); C.objects.link(o); S.camera = o; c.sensor_fit = "VERTICAL"; c.sensor_height = 24; c.lens = 26; c.clip_end = 600; c.dof.use_dof = True; c.dof.aperture_fstop = 1.1
def at(i):
    t = i / FPS; j = i - round(T0 * FPS); v = float(V_[j]) if 0 <= j < len(V_) else 0; up = pop(t, .0); turn = ease(t, .25, .5) - ease(t, 1.0, 1.3); mad = ease(t, .7, 1.1)
    hero.pose(dz=-.80 * (1 - up), yaw=-.42 * turn, lean=-.07 * turn + .035 * math.sin(t * 9) * mad, nod=-.20 + .07 * mad, sq=.10 * (math.exp(-7 * t) * math.cos(16 * t)) + .045 * v, arm=(2.15 * turn + .5 * mad * v, .35 + .9 * mad * v), mouth=.12 + 1.15 * v, look=-.075 * turn, blink=1 if i in (11, 27) else 0, angry=.45 + .55 * mad)
    h = abs(math.sin(t * 13)); neighbour.pose(dz=.05 * h, lean=.05 * math.sin(t * 6.5), nod=-.05, sq=-.05 * (1 - h), arm=(.2 + .15 * h, .2 + .15 * h), mouth=.65 + .5 * h)
    for b, r, k in zip(BUSH, B0, range(99)): d = .16 * math.exp(-3.2 * t) * math.sin(t * 22 + k); b.rotation_euler = (r.x + d, r.y + d * .6, r.z)
    z = ease(t, 0, 3.4); p = Vector((-1.38 + .10 * z, -2.35 + .55 * z, 2.95 - .12 * z)); o.location = p; o.rotation_euler = (Vector((-1.18, 2.9, 1.28)) - p).to_track_quat("-Z", "Y").to_euler(); c.dof.focus_distance = (Vector(F0) + Vector((0, -.8, 1)) - p).length
    for q in HAZE: q.rotation_euler = o.rotation_euler
exec(compile("S.render.engine" + REST.split("S.render.engine", 1)[1].split("os.makedirs(")[0], "world.py", "exec"))
S.render.resolution_x, S.render.resolution_y = 1080, 1920; S.render.use_persistent_data = True; S.render.image_settings.file_format = "PNG"; os.makedirs(OUT, exist_ok=True)
for i in FRAMES:
    at(i); S.render.filepath = os.path.join(os.path.abspath(OUT), f"{VIEW}-{i:03d}.png"); bpy.ops.render.render(write_still=True); assert os.path.getsize(S.render.filepath) > 1000; print("FILM_DONE", VIEW, i, flush=True)

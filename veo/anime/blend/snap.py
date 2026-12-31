"""Zado breaks the chain, 3 seconds: blender -b -P snap.py -- OUT_DIR SCALE% SAMPLES FRAMES"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="72", HIT="33", B="0.66,4.9,1.56")
from world import *
from villain import *
K = B; smooth01 = lambda t: t * t * (3 - 2 * t)
def track(keys, q):   # eased mix of the two poses around q; a pose may name its own easing power as its last entry
    k = max(i for i, p in enumerate(keys) if p[0] <= q); a, b = keys[k], keys[min(k + 1, len(keys) - 1)]; t = (q - a[0]) / max(1, b[0] - a[0]); t = 0 if a is b else t ** 3 if b[0] == HIT else 1 - (1 - t) ** 3 if a[0] == HIT else smooth01(t)
    mix = lambda x, y: tuple(mix(i, j) for i, j in zip(x, y)) if isinstance(x, tuple) else x + (y - x) * t
    return a, b, t, mix

shoot([(1, (-.35, .7, .45), (.18, 6, 1.75), 60, 4.6), (28, (-.32, .95, .42), (.14, 6, 1.7), 57, 4.2), (HIT, (-.1, 1.5, .55), (.32, 6, 1.75), 58, 3.6), (HIT + 9, (.0, 1.1, .6), (.4, 6, 1.85), 65, 4.0), (END, (.06, .9, .62), (.42, 6, 1.85), 63, 4.1)], .13)

# Zado: frame, stands at, turn, lean, squash, near hand, far hand (his own space), fist size, face
ZK = [(1, (-.5, 5.0, 0), 34, 3, .03, (-.86, -.5, 1.05), (.88, -.42, 1.0), 1, "set"), (9, (-.52, 5.0, 0), 30, 6, .07, (-.9, -.42, .98), (.86, -.5, 1.02), 1, "grit"), (27, (-.72, 5.08, 0), 2, -7, .17, (-1.18, .42, .95), (.62, -.86, 1.12), 1.15, "grit"),
      (HIT, (-.2, 4.96, .34), 74, 13, -.17, None, (.86, .4, .8), 1.75, "shout"), (HIT + 8, (-.02, 4.95, .4), 80, 15, -.1, (-.2, -1.62, 1.16), (.95, .42, .8), 1.6, "shout"), (HIT + 22, (.02, 4.95, 0), 66, 11, .16, (-.3, -1.22, .98), (.9, .2, .8), 1.15, "grit"), (END, (.02, 4.95, 0), 58, 6, .03, (-.4, -1.1, 1.02), (.88, 0, .85), 1.05, "grit")]
def zado(q):
    a, b, t, mix = track(ZK, q); R = random.Random(q); sq = mix(a[4], b[4]) + .012 * math.sin(q * .5); sh = .012 * min(1, q / 26) if q < HIT else 0; p = mix(a[1], b[1])
    root.location = (p[0] + R.uniform(-sh, sh), p[1], p[2]); root.rotation_euler = (math.radians(mix(a[3], b[3])), 0, math.radians(mix(a[2], b[2]))); root.scale = (1 + sq * .6, 1 + sq * .6, 1 - sq)
    M = Matrix.LocRotScale(root.location, root.rotation_euler, root.scale); inv = M.inverted(); face = b[8] if t > .5 else a[8]; face = "blink" if q in (25, 27) else face; skinf.node_tree.nodes[skinf["face"]].image = FACE[face]
    for i, s in enumerate((-1, 1)):
        h = [Vector(x[5 + i]) if x[5 + i] else inv @ K for x in (a, b)]; h = h[0].lerp(h[1], t); w = Vector((s * .56, -.12, 1.0)); out = (h - w).normalized(); mid = (w + h) / 2 + Vector((s * .1, .05, -.12)) * max(0, 1.1 - (h - w).length)
        reshape(arm[i], sweep((w, mid, h), (.17, .125))[0]); o = hands["fist", i]; hands["open", i].hide_render = True; o.location = h; o.rotation_quaternion = out.to_track_quat("-Y", "Z"); z = mix(a[7], b[7]) if i == 0 else 1; o.scale = (z, z, z)
        air = min(1, p[2] / .3); fx = s * (.42 + sq * .4); fy = -.06 + s * -.2 + air * (.35 if s < 0 else -.1); fz = .13 - air * .12 + (.16 * air if s > 0 else 0); reshape(leg[i], sweep(((s * .3, 0, .52), (s * .39, fy / 2, .32), (fx, fy, fz)), (.25, .19))[0]); foot[i].location = (fx * 1.03, fy - .07, fz); foot[i].rotation_euler = (air * .7, 0, 0)
        u = q - HIT; wind = -.10 * math.sin(q * .45 + i) + (-.34 * math.exp(-u / 9) if u >= 0 else .12 * max(0, (q - 14) / 14)); reshape(leaves[i], leafverts(s, .95 + .1 * math.sin(q * .6 + i * 2), wind))
    return M

# the villain pulls, then flies back: frame, stands at, turn, lean back, holding hand, free hand, feet, head tilt
VK = [(1, (1.2, 7.0, 0), -36, 4, (.72, 6.1, 2.1), (.78, -.18, 1.75), ((-.42, -.32), (.46, .24)), 0), (27, (1.28, 7.1, 0), -30, 12, (.76, 6.2, 2.16), (.86, .02, 1.7), ((-.44, -.42), (.5, .26)), 6), (HIT, (1.28, 7.1, 0), -30, 14, (.72, 6.15, 2.14), (.86, .05, 1.7), ((-.44, -.42), (.5, .26)), 4),
      (HIT + 8, (1.62, 8.2, .16), -14, 34, (1.0, 7.9, 3.3), (1.05, -.2, 2.5), ((-.5, -.75), (.55, -.35)), 26), (HIT + 24, (1.72, 8.75, 0), -20, 16, (.95, 8.2, 2.0), (.95, -.3, 1.7), ((-.55, -.5), (.6, .1)), 10), (END, (1.74, 8.8, 0), -24, 8, (1.0, 8.2, 1.55), (.9, -.3, 1.45), ((-.5, -.42), (.56, .2)), -14)]
def foe(q):
    a, b, t, mix = track(VK, q); p = mix(a[1], b[1]); blow = 0 if q < HIT else math.exp(-(q - HIT) / 14)
    pose_villain(q, p, *(mix(a[i], b[i]) for i in (2, 3, 4, 5, 6, 7)), blow)

# the chain: links along a line that shivers under the pull; on the blow the middle bursts, the rest drops
A0 = Vector((.5, 1.5, .02)); NL = 27; links = [link(f"link{i}") for i in range(NL)]
def chainpos(i, q, end):
    t = (i + .5) / NL; T = min(1, q / 26); p = A0.lerp(end, t); sag = (.34 * (1 - T) + .03) * 4 * t * (1 - t); w = .02 * T * math.sin(math.pi * t) * (1 if q % 4 == 1 else -1); return p + Vector((w, 0, -sag + w))
def grip(q): a, b, t, mix = track(VK, q); return Vector(mix(a[4], b[4]))
for i, o in enumerate(links):
    for q in range(1, HIT + 1, 2):
        e = grip(q); p = chainpos(i, q, e); d = chainpos(i + .4, q, e) - chainpos(i - .4, q, e); key(o, "location", q, p); o.rotation_quaternion = d.to_track_quat("Z", "Y") @ Matrix.Rotation(math.pi / 2 * (i % 2) + .3, 3, "Z").to_quaternion(); o.keyframe_insert("rotation_quaternion", frame=q)
    step(o); d = o.location - K; near = math.exp(-d.length / .8); R = random.Random(i * 13)
    if i < NL - 4: loose(o, HIT, o.location.copy(), Vector((R.uniform(-1.6, 1.6) + .8 * near, d.y * 1.2 - 5.5 * near * R.random() + 1.5 * near * R.random(), 1.0 + 4.6 * near * R.uniform(.6, 1.2))), Vector(R.uniform(-9, 9) for _ in range(3)) * (.3 + near))
tail = links[-4:]
def held(q):   # the stump stays in his fist and whips
    if q < HIT: return
    e = fist_at(0); sw = 1.2 * math.exp(-(q - HIT) / 12)
    for k, o in enumerate(reversed(tail)):
        an = sw * math.sin((q - HIT) * .5 - k * .5) + 1.1 * math.exp(-(q - HIT) / 9); d = Vector((-math.sin(an) * .6, -math.sin(an) * .8, -math.cos(an))); e = e + d * .1; o.location = e; e = e + d * .1; o.rotation_quaternion = d.to_track_quat("Z", "Y") @ Matrix.Rotation(math.pi / 2 * (k % 2), 3, "Z").to_quaternion()
for o in tail: o.animation_data.action.fcurves and [fc.keyframe_points.remove(kp) for fc in o.animation_data.action.fcurves for kp in reversed(fc.keyframe_points[:]) if kp.co.x > HIT]

# the blow: a star at the fist, hot needles, a shock ring and a mint crescent behind the arm
burst = obj("bang", star(1, 1, 0), [(0, i + 1, (i + 1) % 36 + 1) for i in range(36)], starm); burst.location = K; c = burst.constraints.new("TRACK_TO"); c.target = cam; c.track_axis, c.up_axis = "TRACK_NEGATIVE_Y", "UP_Z"; show(burst, HIT, HIT + 14)
RS = random.Random(3); needles = [(Vector((RS.gauss(0, 1), RS.gauss(-.35, .9), RS.gauss(.25, .9))).normalized(), RS.uniform(.6, 3.4), RS.uniform(.004, .013), RS.uniform(5, 16)) for _ in range(130)]
def needleverts(q):
    v = []; u = max(0, q - HIT + 1)
    for d, far, w, life in needles:
        k = u / life; h = far * (1 - math.exp(-3 * k)); l = far * .4 * max(0, 1 - k); p = K + d * h + Vector((0, 0, -.9 * k * k)); s = d.cross(p - cam.matrix_world.translation).normalized() * w * (2.2 if k < 1 else 0); v += [p - d * l, p + s, p + d * l * .3, p - s]
    return v
hot = energy("hot", ((0, "#ffb03a"), (.45, "#ffe9a8"), (.6, "#fffdf0")), 1.5, (3, 3, 3)); sparks = obj("needles", needleverts(HIT), [(4 * i, 4 * i + 1, 4 * i + 2, 4 * i + 3) for i in range(130)], hot); show(sparks, HIT, HIT + 17)
wave = torus("wave", 1, .03, fire); wave.rotation_quaternion = Vector((.9, -.35, .15)).to_track_quat("Z", "Y"); show(wave, HIT, HIT + 14); wave.location = K
for f in range(HIT, HIT + 15, 2): s = .3 + 2.6 * (1 - math.exp(-(f - HIT) / 5)); key(wave, "scale", f, (s, s, s * .4))
step(wave)
mint = energy("mint", ((0, "#4fe3c6"), (.45, "#a6ffe9"), (.62, "#f4fffb")), 1.15, (2, 2, 2)); P0, P1, P2 = Vector((-1.5, 4.6, .75)), Vector((-.55, 3.5, 1.0)), K
def swoosh(q):
    lo, hi = max(0, (q - HIT) / 9), min(1, max(.02, (q - HIT + 6) / 6)); v = []
    for j in range(25):
        x = lo + (hi - lo) * j / 24; p = P0 * (1 - x) ** 2 + P1 * 2 * x * (1 - x) + P2 * x * x; w = .2 * math.sin(math.pi * min(1, (j / 24) ** .7)) * (1 - lo); v += [p + Vector((0, 0, w)), p - Vector((0, 0, w * .55))]
    return v
trail = obj("trail", swoosh(HIT), [(2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2) for j in range(24)], mint); trail.visible_shadow = False; show(trail, HIT - 4, HIT + 9)
aura = [torus(f"aura{i}", 1, .02, mint) for i in range(2)]   # power winds round the fist while he pulls it back
for o in aura: show(o, 13, HIT - 1)
for i in range(3):   # the push-off tears rings from the wet floor
    o = torus(f"step{i}", 1, .025, ringm); show(o, HIT - 5 + i * 2, HIT + 12 + i * 2); o.location = (-.6, 5.05, .05 + i * .03)
    for f in range(HIT - 5, HIT + 17, 2): s = .4 + (1.5 + i * .5) * (1 - math.exp(-max(0, f - HIT + 5 - i * 2) / 6)); key(o, "scale", f, (s, s, s * max(.05, 1 - (f - HIT + 5) / 20)))
    step(o)
dust = [cel("puffh", "#e8701c", "#ffb347", "#ffe08a", "#fff3c4", lit=0), cel("puffs", "#2a3038", "#48525e", "#75828f", "#a9bccb", lit=.03)]
for i in range(26):   # steam at the blow, spray where the villain's heels drag
    R = random.Random(i * 7); at = i < 11; d = Vector((R.uniform(-1, 1), R.uniform(-.6, 1), R.uniform(-.2, 1))).normalized() if at else Vector((R.uniform(-.7, .7), R.uniform(-.8, .1), R.uniform(.1, .7))); o = solid(f"puff{i}", 1, dust[0 if at and i % 3 == 0 else 1], .16, 3, .03); t0 = HIT + (i % 5) * 2 + (0 if at else 4); life = R.randrange(14, 26); show(o, t0, t0 + life); big = R.uniform(.05, .16) if at else R.uniform(.1, .24); bpy.ops.object.shade_smooth(); c = K if at else Vector((1.35 + .02 * i, 7.6 + .05 * i, .1))
    for f in range(t0, t0 + life + 1, 2): u = (f - t0) / life; z = max(.01, big * (1.15 * (1 - math.exp(-u * 5)) - 1.1 * u ** 2.2)); key(o, "location", f, c + d * (1 - math.exp(-u * 4)) * (.9 if at else 1.1) + Vector((0, 0, .5 * u))); key(o, "scale", f, (z, z, z * .86))
    step(o)

au = lamp("aura", "POINT", (-1.2, 4.4, 1.1), "#4dffd0", .25, [(1, 8), (14, 40), (28, 130), (HIT, 60), (HIT + 10, 25), (END, 15)])
lamp("burst", "POINT", K + Vector((-.1, -.5, .15)), "#ffb055", .3, [(1, 0), (HIT - 1, 0), (HIT, 900), (HIT + 5, 420), (HIT + 16, 60), (END, 0)])
lamp("rim", "AREA", (3.2, 9.4, 4.5), "#9fc4ff", 1, [(1, 260), (END, 260)]).rotation_euler = (math.radians(-60), 0, math.radians(-40) + math.pi)
lamp("bolt", "SUN", (0, 0, 9), "#cfe4ff", (.9, .35, .2), [(1, .25), (5, 4.5), (7, .6), (9, 3), (11, .25), (HIT + 15, 4), (HIT + 17, .4), (HIT + 19, 2.4), (HIT + 21, .25)])

def act(f):
    q = f - (f - 1) % 2; M = zado(q); foe(q); held(q); reshape(burst, star(q, 1.15 * math.exp(-max(0, q - HIT) / 6) + .12, 9)); reshape(sparks, needleverts(q)); reshape(trail, swoosh(q)); h = M @ hands["fist", 0].location; g = max(0, min(1, (q - 12) / 14))
    for i, o in enumerate(aura): o.location = h; o.rotation_quaternion = Vector((math.sin(q * .7 + i * 2), math.cos(q * .7 + i * 2), .5)).to_track_quat("Z", "Y"); o.scale = (.24 + .1 * g + .03 * math.sin(q + i),) * 3
render(act)

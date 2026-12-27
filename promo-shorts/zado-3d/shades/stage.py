"""Staging per shot: camera, pose, props. W is the worlds module."""
import math
from mathutils import Vector as V


def build(shot, W):
    c = dict(pose=lambda f, p: None, tick=lambda f: None, led=lambda f: 1.0, cam=None)
    globals()["s_" + shot](W, c)
    return c


def drift(W, f, k=.02):
    n = lambda i: W.noise.noise(V((f / 38, i * 9.1, 0))) * k
    return V((n(1), 0, n(2)))


def s_split(W, c):
    a = W.words("بدلة وحدة", .82, (0, .55, 3.98), W.text_mat(), .13, 1.5)
    b = W.words("أربع عوالم", .80, (0, -1.75, .42), W.text_mat(), .11, 1.45)

    def cam(f):   # wide, then a push for the second line, then out again
        t = W.ramp(f, 78, 84) * (1 - W.ramp(f, 104, 111)); w = W.ramp(f, 42, 78)
        d = W.mix(W.mix(9.6, 9.0, w), 6.6, t); zc = W.mix(2.45, 1.95, t)
        return V((W.mix(-.25, .25, W.ramp(f, 42, 124)), -d, 1.9)) + drift(W, f), (0, 0, zc), 38, 2.8, (0, -.85, 2.1), 0
    c["cam"] = cam

    def tick(f):
        for o in a:   # letters rise one by one, leave together
            k = o["k"]; t = W.back(f, 45 + k * 2.4, 53 + k * 2.4, 1.6); g = W.ramp(f, 77, 82); h = V(o["home"]); s = .82 * max(.001, t * (1 - g)); W.key(o, f, location=h + V((0, 0, -.9 * (1 - t) + 1.2 * g)), scale=(.82, max(.001, s), .82) if t > 0 else (0, 0, 0))
        for o in b:
            k = o["k"]; t = W.back(f, 81 + k * 1.6, 88 + k * 1.6, 1.8); h = V(o["home"]); W.key(o, f, location=h + V((0, 0, -.8 * (1 - t))), scale=(.8, .8 * max(.001, t), .8) if t > 0 else (0, 0, 0))
    c["tick"] = tick

    def pose(f, p):
        p["look"] = .10 * math.sin((f - 42) / 26); p["nod"] = .06 * W.bump(f, 82, 3); p["squash"] += W.spring(f, 82, .06)
    c["pose"] = pose
    c["led"] = lambda f: 0 if W.WORLD == "vault" else .12 if abs(f - 70) < 2 else 1

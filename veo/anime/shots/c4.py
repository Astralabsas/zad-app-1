"""The last drop, moved by code: the flask gives its last drop, time stops round it, the leaf takes it and the ground lights up.

usage: NN=models python3 shots/c4.py LAYERS OUT_DIR WIDTH [every] [part/parts]     (LAYERS comes from shots/c4_layers.py)
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import cv2, numpy as np
from rig import H, W, Cam, Layer, bloom, disc, finish, flow, look, moved, over, shoot, smear, step, tex

LONG = 5.8
LET_GO, LAND, DOWN = 1.2, 2.6, 3.35            # the drop leaves the lip, meets the leaf, and its light reaches the ground
LIP, LEAF = (211, 694), (209, 862)    # in the drawing's pixels
STEM = np.array([(209, 868), (182, 888), (160, 925), (148, 950), (137, 985), (132, 1080), (131, 1150), (133, 1203)], float)  # the way down
BASE, GREEN = (133, 1205), np.array([.30, 1., .52], np.float32)

L = sys.argv[1]
m = np.load(f"{L}/maps.npz")
load = lambda n: np.load(f"{L}/{n}.npy").astype(np.float32)
bg, reem, sprout = Layer(load("bg")), Layer(load("reem"), (146, 196, 740, 1216)), Layer(load("sprout"), (0, 780, 290, 1225))
shut, smile = Layer(load("shut"), (364, 378, 484, 458)), Layer(load("smile"), (392, 476, 452, 528))
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
soft = lambda a, r: cv2.GaussianBlur(a.astype(np.float32), (0, 0), r)

# ---- how far: 1 at Reem. The depth model gives 0-1, her knees stand on ground that reads .75
far = lambda d: .129 + (d - .10) / (.75 - .10) * .871
bg_q = soft(far(m["bg"]), 3)
who = m["who"]
dr = np.where(who > .8, m["near"], 0); dr = soft(dr, 24) / (soft(who > .8, 24) + 1e-3)  # her own relief, spread past her edge
relief = ((np.clip(dr, .6, .85) - .73) * 1.1).astype(np.float32)

# ---- where each part of her bends
hair = step(.85, 1.75, np.hypot((xx - 530) / 170, (yy - 330) / 140)) * ((xx > 548) & (yy < 575)) + step(300, 400, yy) * ((xx < 392) & (yy < 412)) * .55
hair = soft(hair, 9) * step(545, 565, np.maximum(xx, 900 * (xx < 400)))
head, trunk = 1 - step(520, 612, yy), 1 - step(700, 1010, yy)
hands = soft((np.hypot((xx - 250) / 150, (yy - 625) / 130) < 1) | ((xx < 330) & (yy > 480) & (yy < 760)), 26) * (1 - step(330, 430, xx))
hem = soft(((yy > 940) & (yy < 1115) & (xx > 600)) | ((yy > 960) & (yy < 1050) & (xx < 420)), 16)


def turn(w, px, py, deg):
    a = np.radians(deg); x, y = xx - px, yy - py
    return w * (x * np.cos(a) - y * np.sin(a) - x), w * (x * np.sin(a) + y * np.cos(a) - y)


def lid(top, low, roof, x0, x1, shut):
    """Slide the upper lid down over the eye (shut 0-1) or open it wider (below 0)."""
    w = step(x0 - 5, x0 + 4, xx) * (1 - step(x1 - 4, x1 + 5, xx))
    t = top + (low - 5 - top) * shut
    src = np.where(yy < t, roof + (yy - roof) * (top - roof) / (t - roof), low - (low - yy) * (low - top) / (low - t))
    return np.where((yy > roof) & (yy < low), yy - src, 0) * w


SMILE = LAND + 1.95


def eyelids(t):
    """0 open, 1 half, 2 shut: three drawings each way."""
    k = int(t * 12 + 1e-6); n = [round(b * 12) for b in (.42, SMILE)]
    return max((2 if k == b else 1 if k in (b - 1, b + 1) else 0) for b in n)


def pose(t):
    """How far each pixel of Reem has moved. Drawn on twos, like hand-drawn film."""
    t = int(t * 12 + 1e-6) / 12
    hit = t - LAND
    dx, dy = np.zeros_like(xx), np.zeros_like(xx)
    def add(d):
        nonlocal dx, dy
        dx, dy = dx + d[0], dy + d[1]
    add((0, -2.2 * np.sin(t * 2.1) * trunk))
    add(turn(trunk, 560, 1020, flow(t, (0, 0), (.9, -1.1), (LAND, -1.7), (DOWN, -1), (DOWN + .3, 2.2), (DOWN + 1.0, .8), (LONG, .2))))
    add(turn(head, 535, 560, flow(t, (0, 1.2), (.8, -1.5), (LAND, -2.6), (DOWN, -3), (DOWN + .4, 3.5), (DOWN + 1.1, 1.6), (LONG, 2.6))))
    add(turn(hands, 345, 660, flow(t, (0, 5), (.55, 1), (1.0, -5), (1.3, -2), (LAND, -1), (DOWN, 0), (DOWN + .4, 5), (DOWN + 1.1, 3), (LONG, 4))))
    gust = flow(t, (0, 3.2), (1.2, 2.4), (1.6, .7), (DOWN, 1), (DOWN + .3, 17), (DOWN + 1.1, 9), (LONG, 5))
    ph = np.hypot(xx - 530, yy - 330) / 62
    add((hair * (gust * .55 * (t > DOWN) + gust * np.sin(t * 7.5 - ph)), -hair * gust * (.25 * (t > DOWN) + .35 * np.cos(t * 7.5 - ph * 1.2))))
    add((hem * gust * .4 * np.sin(t * 6.3 - xx / 45), -hem * gust * .15))
    blink = .5 * (eyelids(t) == 1)
    wide = -.16 * step(0, .2, t - DOWN)
    dy += lid(399, 440, 378, 424, 470, blink + wide) + lid(408, 447, 392, 373, 395, blink + wide)
    gasp = step(0, .2, t - DOWN) * .45 * (t < SMILE)
    k = np.exp(-(((xx - 420) / 15) ** 2 + ((yy - 498) / 11) ** 2) ** 2)
    dy += k * (yy - 496) * (1 - 1 / (1 + gasp))
    return tex(np.stack([dx, dy], -1))


def after(hit):
    """Time since the drop landed, seen slowly for the first moment."""
    return hit * .5 if hit < .42 else .21 + (hit - .42) * 1.25


def sway(t):
    """The sprout: breeze, then the right leaf dips under the drop and springs back, and the plant swells."""
    h = after(t - LAND) if t > LAND else -1
    bend = (np.clip(BASE[1] - yy, 0, None) / 400) ** 1.6
    dx, dy = bend * (3.2 * np.sin(t * 2.3) if h < 0 else 1.6 * np.sin(t * 2.3) + 9 * np.exp(-3 * h) * np.sin(h * 11)), 0 * xx
    a = 0 if h < 0 else 17 * np.exp(-3.4 * h) * np.sin(h * 13 + .25)
    d = turn(step(156, 186, xx) * (yy < 938), 160, 925, a); dx, dy = dx + d[0], dy + d[1]
    a = 0 if h < .08 else -9 * np.exp(-3 * (h - .08)) * np.sin((h - .08) * 12)
    d = turn((1 - step(104, 130, xx)) * (yy < 903), 122, 898, a); dx, dy = dx + d[0], dy + d[1]
    s = 1 + .09 * step(.15, .75, h)
    return tex(np.stack([dx + (xx - BASE[0]) * (1 - 1 / s), dy + (yy - BASE[1]) * (1 - 1 / s)], -1))


# ---- light: cracks in the ground, and the side of Reem that faces the plant
gray = m["im"].mean(-1)
crack = np.clip((soft(gray, 16) - gray - .045) / .12, 0, 1) * step(985, 1030, yy) * ~m["hole"]
crack = crack * step(0, 1, soft(crack, 5) * 6)
way = np.hypot(xx - BASE[0], (yy - BASE[1]) * 2.3)                      # the ground is seen at a slant
z = soft(np.where(who > .5, m["near"], .4), 5); gx, gy = cv2.Sobel(z, cv2.CV_32F, 1, 0, ksize=5) * 60, cv2.Sobel(z, cv2.CV_32F, 0, 1, ksize=5) * 60
n = np.stack([-gx, -gy, np.ones_like(gx)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
to = np.stack([175 - xx, 900 - yy, np.full_like(xx, 130)], -1); dist = np.linalg.norm(to, axis=-1); lit = (n * to / dist[..., None]).sum(-1)
lit = (step(.36, .46, soft(lit, 2)) * .55 + step(.66, .74, soft(lit, 2)) * .45) * np.exp(-dist / 620)
edge = np.clip(who - cv2.warpAffine(who, np.float32([[1, 0, 5], [0, 1, -4]]), (W, H)), 0, 1)  # the rim that faces down-left
lit = soft(np.clip(lit * .85 + edge * .9 * np.exp(-dist / 700), 0, 1.4), 1.2)
eyes = sum(np.exp(-(((xx - x) / 3.4) ** 2 + ((yy - y) / 4.2) ** 2)) for x, y in ((441, 431), (388, 436)))

# ---- the drop is real glass: each pixel bends the light and sees the world behind it upside down
world = m["im"].astype(np.float32)
world = cv2.GaussianBlur(world, (0, 0), 1.2)


def drop(img, x, y, r, tail=0., squash=1., glow=0., spin=0.):
    """x, y, r in screen pixels; tail 0-1 pulls the top into a neck."""
    if r < 1.5: return
    rx, ry = r * squash ** -.5, r * squash; top = ry * (1 + tail * 1.9)
    a, b, c, d = int(max(0, x - rx - 4)), int(min(img.shape[1], x + rx + 4)), int(max(0, y - top - 4)), int(min(img.shape[0], y + ry + 4))
    if b - a < 3 or d - c < 3: return
    v, u = np.mgrid[c:d, a:b].astype(np.float32); u, v = (u + .5 - x) / rx, (v + .5 - y) / ry
    s = np.clip(-v / (1 + tail * 1.9), 0, 1)
    half2 = np.where(v > 0, 1 - v ** 2, ((1 - tail) * np.sqrt(1 - s ** 2) + tail * (1 - s) ** 1.5 * (1 + 1.5 * s)) ** 2)  # its width at this height, squared
    rho = np.sqrt(np.clip(1 - half2 + u ** 2, 1e-6, None)); gy, gx = np.gradient(rho); g = np.hypot(gx, gy) + 1e-6
    far_in = (1 - rho) / g                                   # pixels from the edge
    cov = np.clip(far_in / 1.2 + .5, 0, 1); q = np.clip(rho, 0, .999); dx, dy = gx / g, gy / g
    bend = np.tan(np.minimum(2 * (np.arcsin(q) - np.arcsin(q / 1.33)), 1.25))
    col = np.stack([cv2.remap(world[..., i], (432 + 75 * spin - dx * bend * D).astype(np.float32), (455 - dy * bend * D).astype(np.float32), cv2.INTER_LINEAR,
                              borderMode=cv2.BORDER_REFLECT) for i, D in enumerate((455, 440, 424))], -1)  # red, green and blue bend a little differently
    col = col * (1.12 - .55 * step(.72, 1, q))[..., None] + .05
    col = col + (q ** 7 * .55 * (.45 + .55 * step(-.2, .9, dx * .5 + dy * .7)))[..., None] * np.array([1., .93, .8])
    arc = np.exp(-((q - .80) / .055) ** 2) * step(.45, .95, dx * .62 + dy * .78); col = col + arc[..., None] * np.array([1, .88, .62]) * .9
    wide = max(1.2, r * .016); line = (1 - step(wide, wide * 1.8, far_in)) * .8; col = col * (1 - line[..., None]) + np.array([.05, .09, .2]) * line[..., None]
    ca, sa = np.cos(-.62), np.sin(-.62); hx = .47 - .16 * spin; hu, hv = (u + hx) * ca + (v + .50) * sa, (v + .50) * ca - (u + hx) * sa; e = 3 / r
    hi = np.maximum(1 - step(1 - e / .13, 1 + e / .13, np.hypot(hu / .21, hv / .095)), .8 * (1 - step(1 - e / .055, 1 + e / .055, np.hypot(u + .69 - .1 * spin, v + .12) / .05)))
    col = col + (1 - col) * hi[..., None] * .96 + GREEN * glow * .8
    k = cov[..., None]; img[c:d, a:b] = img[c:d, a:b] * (1 - k) + col.astype(np.float32) * k


rnd = np.random.default_rng(4)
MOTE = np.stack([rnd.uniform(-80, 840, 150), rnd.uniform(0, 1344, 150), rnd.uniform(.45, 1.28, 150), rnd.uniform(0, 6.28, 150), rnd.uniform(.5, 1.5, 150)], 1)
SPLASH = np.stack([np.arange(48) / 48 * 6.283 + rnd.uniform(-.1, .1, 48), rnd.uniform(.6, 1, 48), rnd.uniform(.6, 1.15, 48), rnd.uniform(.5, 1.3, 48)], 1)


reach = lambda hit: 1000 * (1 - np.exp(-1.6 * max(0, hit - .05)))      # how far the green light has run along the cracks
ys, xs = np.nonzero(crack > .45); pick = rnd.choice(len(ys), 90); EMBER = np.stack([xs[pick], ys[pick], rnd.uniform(0, .5, 90), rnd.uniform(.6, 1.4, 90), rnd.uniform(0, 6.28, 90)], 1)


def slow(t):
    """World time: it almost stops while the drop hangs in the air."""
    ts = np.linspace(0, t, 60); v = 1 - .9 * step(1.25, 1.6, ts) * (1 - step(LAND - .05, LAND + .1, ts))
    return float(np.trapezoid(v, ts))


def runs(t):
    """How far down the stem the light is (0-1), and where."""
    k = float(np.clip((t - LAND - .26) / (DOWN - LAND - .26), 0, 1)) ** 1.5
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(STEM, axis=0).T))] / np.hypot(*np.diff(STEM, axis=0).T).sum()
    return k, lambda q: (np.interp(q, d, STEM[:, 0]), np.interp(q, d, STEM[:, 1]))


def camera(t, w):
    f, ln = flow, np.log; k, at = runs(t)
    zoom = np.exp(f(t, (0, ln(1.06)), (.95, ln(1.4)), (1.52, ln(6.6)), (2.3, ln(7.3)), (LAND + .1, ln(6.8)), (LAND + .34, ln(5.2)), (DOWN, ln(3.3)), (DOWN + .12, ln(2.9)), (DOWN + .66, ln(1.1)), (DOWN + 1.0, ln(1.12)), (LONG, ln(1.52))))
    x, y = f(t, (0, 384), (.95, 318), (DOWN + .1, 320), (DOWN + .66, 378), (LONG, 352)), f(t, (0, 672), (.95, 690), (DOWN + .1, 760), (DOWN + .66, 690), (DOWN + 1.0, 684), (LONG, 626))
    px, py = at(k); tx, ty = (LIP[0] + 3, fall(t) + 4) if t < LAND else (px + 30 * k + 2, py - 70 * k - 20)
    if t > LAND: q = step(0, .2, t - LAND); tx, ty = (LIP[0] + 3) * (1 - q) + tx * q, (LEAF[1] - 21) * (1 - q) + ty * q
    hold = f(t, (.9, 0), (1.5, 1), (DOWN + .06, 1), (DOWN + .6, 0)); x, y = x + (tx - x) * hold, y + (ty - y) * hold
    for t0, size, rate in ((LAND, 11, 5.5), (DOWN, 30, 4.2)):
        if t > t0: j = size * np.exp(-(t - t0) * rate) / zoom; x += j * .7 * np.sin((t - t0) * 71); y += j * np.sin((t - t0) * 83 + 1)
    return Cam(w, x, y, zoom, roll=f(t, (0, 0), (.95, .6), (1.5, -5), (LAND + .2, 5), (DOWN, -4), (DOWN + .66, -1), (LONG, 0)),
               ox=f(t, (0, -6), (1.0, 0), (1.5, -62), (LAND + .2, 70), (DOWN, 0), (DOWN + .66, 14), (LONG, -18)), oy=f(t, (1, 0), (1.6, 20), (LAND, -14), (DOWN + .5, 0), (LONG, 0)))


fall = lambda t: flow(t, (0, 712), (.5, 738), (LET_GO - .05, 764), (1.55, 777), (2.3, 803), (LAND, LEAF[1] - 25))  # hangs, lets go, drifts in slow time, then falls


def frame(t, w):
    f, hit, deep = flow, t - LAND, t - DOWN; cam = camera(t, w); S = w / 1080; T = slow(t)
    dim = f(t, (1.05, 0), (1.6, 1), (DOWN, 1), (DOWN + .8, .62), (LONG, .38)); amb = 1 - dim * np.array([.56, .58, .42], np.float32)
    lamp = .45 * step(0, .3, hit) + step(0, .22, deep) * (.72 + .2 * np.sin(deep * 6.5)) * (1 + .25 * np.exp(-max(deep, 0) * 3))  # the plant as a light
    macro = f(t, (.98, 0), (1.5, 1), (LAND + .35, 1), (DOWN, .45), (DOWN + .5, 0))

    p = cam.land(bg_q); img = bg.at(p, .2 + 5.5 * macro) * amb
    if deep > 0:
        front = reach(deep); wave = step(-60, 0, front - way) * (.6 + .4 * np.sin(way / 38 - deep * 9)) + np.exp(-((front - way) / 40) ** 2) * 1.5
        g = crack * wave; halo = soft(g, 9) * 1.5 + soft(g, 30) * 2.2
        pool = np.exp(-(way / (120 + 260 * step(0, .8, deep))) ** 2) * step(960, 1060, yy) * lamp * .5 + np.exp(-((way - front * 1.05) / 34) ** 2) * np.exp(-deep * 2.2) * .8 * step(900, 1010, yy)
        base = img / np.maximum(amb, .2); base = .55 * base + .45 * base.mean(-1, keepdims=True)
        img = img + look(g.astype(np.float32), p)[..., None] * np.array([.75, 1.25, .85]) + (look(halo.astype(np.float32), p)[..., None] * (.35 + .65 * base) + look(pool.astype(np.float32), p)[..., None] * base * 1.25) * GREEN
    # sun shafts from the upper left
    v, u = np.mgrid[0:cam.h:4, 0:cam.w:4] / w; ang = np.arctan2(v + .35, u + .5)
    ray = (np.sin(ang * 31 + T * .5) + np.sin(ang * 57 - T * .8 + 1) + np.sin(ang * 17 + 2)) / 3; ray = step(.05, .95, ray) * np.exp(-np.hypot(u + .5, v + .35) * .62)
    img = img + cv2.resize(ray.astype(np.float32), (cam.w, cam.h))[..., None] * np.array([1, .78, .46], np.float32) * (1 - .45 * dim) * .42

    # Reem
    q = moved(cam.land((1 + relief * (1 - step(1.35, 2.1, 1 / (1 - cam.cz)))).astype(np.float32)), pose(t)); body = reem.at(q, 3. * macro)
    for patch in [shut] * (eyelids(t) == 2) + [smile] * (t >= SMILE):
        a = patch.at(q, 3. * macro); body = body * (1 - a[..., 3:]) + a * body[..., 3:]
    glow = look(lit, q)[..., None] * lamp; spark = look(eyes.astype(np.float32), q)[..., None] * step(.1, .4, deep) * (eyelids(t) == 0)
    img = over(img, body, amb + glow * np.array([.92, 1.16, .92])) + body[..., 3:] * (glow * .10 * GREEN + spark * np.array([.5, 1, .7]))

    # the sprout, and the light that runs down it
    focus = f(t, (1.0, 0), (1.5, 1.3), (2.1, 1.0), (LAND - .1, .1), (LONG, 0))
    q = moved(cam.land(1.03), sway(t)); plant = sprout.at(q, focus); fire = lamp * (.75 + .5 * np.exp(-max(hit, 0) * 2))
    img = over(img, plant, amb * 1.06 + fire * np.array([.34, .58, .36])) + plant[..., 3:] * GREEN * fire * .12
    far_down, at = runs(t)
    if 0 < far_down < 1 or 0 <= deep < .25:
        for j in range(48):
            s = far_down - j * .0075
            if s > 0:
                x, y, k = cam.put(*at(s), 1.03); e = (1 - j / 48) ** 1.5 * (1 if deep < 0 else 1 - deep / .25)
                disc(img, x, y, 14 * k, GREEN * .07 * e); disc(img, x, y, 4.4 * k, np.array([.85, 1.2, .9]) * .3 * e)

    # the drop
    if hit < .04:
        x, y, k = cam.put(LIP[0] - step(1.6, LAND, t), fall(t), 1.03); R = f(t, (0, 9), (.5, 15), (LET_GO, 19), (1.7, 27), (LAND, 27)) * k
        tail = f(t, (0, .35), (.6, .55), (LET_GO - .12, 1), (LET_GO + .05, .85), (1.65, .2), (1.95, 0), (LAND, .0)); wob = 0 if t < LET_GO else .13 * np.exp(-1.7 * (t - LET_GO)) * np.sin((t - LET_GO) * 15)
        if t < LET_GO:  # a thread of water still ties it to the flask
            x1, y1, _ = cam.put(LIP[0] + 1, LIP[1] - 6, 1.03); wd = max(1.5, R * .30 * (1 - t / LET_GO) + 2 * S)
            cv2.line(img, (int(x1), int(y1)), (int(x), int(y - R * 1.6)), (.86, .93, .98), int(wd), cv2.LINE_AA)
        else:
            for i in range(4):  # the small ones left behind
                sx, sy, sk = cam.put(LIP[0] + (-1, 2, -2, 1)[i], LIP[1] + 20 + (0, 13, 25, 40)[i] + (fall(t) - 764) * (.25 + .17 * i), 1.03); drop(img, sx, sy, (2.2, 3.4, 2.6, 4.2)[i] * sk)
        disc(img, x, y, R * 2.1, np.array([1, .86, .6]) * .22 * macro)
        flat = 1 + wob if hit < 0 else .62; drop(img, x, y + R * (1 - flat), R, tail, flat, spin=f(t, (1.4, -1), (LAND, 1)))
        star = np.exp(-((t - 2.02) / .09) ** 2)                # one glint as the sun passes behind it
        if star > .02:
            gx, gy = x + R * .62, y + R * .66; v, u = np.mgrid[0:cam.h, 0:cam.w].astype(np.float32); c, n = np.cos(.3), np.sin(.3); a, b = (u - gx) * c + (v - gy) * n, (v - gy) * c - (u - gx) * n
            img += ((np.exp(-np.abs(a) / (R * .30) - (b / (R * .016)) ** 2) + np.exp(-np.abs(b) / (R * .30) - (a / (R * .016)) ** 2)) * star * 1.3)[..., None] * np.array([1, .95, .8], np.float32)
            disc(img, gx, gy, R * .34, np.array([1, .9, .66]) * .8 * star)

    # where it lands: glass beads thrown up in slow time, sparks, and one ring of light
    if 0 < hit < 1.3:
        h = after(hit); x, y, k = cam.put(LEAF[0], LEAF[1] + 2, 1.03); e = np.exp(-hit * 2.6)
        disc(img, x, y, (26 + 70 * hit) * k, GREEN * .5 * e); disc(img, x, y, (9 + 16 * hit) * k, np.array([1, 1.1, 1.]) * 1.0 * np.exp(-hit * 8))
        R = (9 + 150 * h) * k; a, b, c, d = (int(np.clip(v, 0, n)) for v, n in ((x - R - 16 * k, cam.w), (x + R + 16 * k, cam.w), (y - R * .36 - 16 * k, cam.h), (y + R * .36 + 16 * k, cam.h)))
        if b > a and d > c and h < .6:
            v, u = np.mgrid[c:d, a:b]; o = np.abs(np.hypot((u - x) / R, (v - y) / (R * .36)) - 1) * R
            img[c:d, a:b] += ((np.exp(-(o / (1.1 * k)) ** 2) * .8 + np.exp(-(o / (5 * k)) ** 2) * .4)[..., None] * (GREEN * .8 + .2) * np.exp(-h * 7)).astype(np.float32)
        for i in np.argsort(np.sin(SPLASH[:, 0])):  # the far side of the crown first
            a, v0, up, size = SPLASH[i]; rr = 11 + 125 * v0 * h; hh = 215 * up * h - 420 * h * h
            if hh < -24: continue
            X, Y = x + np.cos(a) * rr * k, y + np.sin(a) * rr * .36 * k - hh * k
            if i % 4 == 0 and hit < .9:
                disc(img, X, Y, 7 * k * size, GREEN * .2 * e); drop(img, X, Y, 3.4 * k * size * step(0, .05, hit) * (1 - step(.25, .55, h)), squash=1 + .5 * np.exp(-h * 9), glow=.1)
            else:
                fade = (1 - step(.25, .7, h)) * size; disc(img, X, Y, 4.2 * k * size, GREEN * .5 * fade); disc(img, X, Y, 1.3 * k * size, np.array([.9, 1.2, .95]) * 1.4 * fade)
    # the light meets the ground: sand jumps, and sparks rise out of every crack it reaches
    if 0 < deep < 1.1:
        for a, v0, up, size in np.concatenate([SPLASH, SPLASH * [1, 1.6, .7, .7] + [.07, 0, 0, 0]]):
            hh = 330 * up * deep - 520 * deep * deep
            if hh > -6:
                X, Y, k = cam.put(BASE[0] + np.cos(a) * 190 * v0 * deep, BASE[1] + np.sin(a) * 60 * v0 * deep - hh, 1.03)
                cv2.circle(img, (int(X * 8), int(Y * 8)), int(2.3 * size * k * 8), tuple(float(c) for c in np.array([.62, .5, .24]) * (.5 + .5 * lamp)), -1, cv2.LINE_AA, 3)
        x, y, k = cam.put(*BASE, 1.03); disc(img, x, y, (40 + 260 * deep) * k, GREEN * .42 * np.exp(-deep * 5)); disc(img, x, y, 20 * k, np.array([1, 1.15, 1]) * .8 * np.exp(-deep * 8))
    for x0, y0, late, sz, ph in EMBER if deep > 0 else ():
        age = deep - .05 + np.log(max(1e-3, 1 - np.hypot(x0 - BASE[0], (y0 - BASE[1]) * 2.3) / 1000)) / 1.6 - late
        if 0 < age < 2.4:
            X, Y, k = cam.put(x0 + 12 * np.sin(age * 2.2 + ph), y0 - 95 * sz * age, .6 + .4 * (y0 - 985) / 215); up = step(0, .2, age) * (1 - step(1.2, 2.4, age))
            disc(img, X, Y, 6.5 * sz * k, GREEN * .5 * up); disc(img, X, Y, 1.9 * sz * k, np.array([.85, 1.2, .9]) * 1.5 * up)

    # dust in the light: points far away, glass circles when they are near the lens
    for x0, y0, near, ph, sz in MOTE:
        a, b = x0 + 26 * np.sin(T * .5 + ph) + T * 14, (y0 - T * 9 * sz + 9 * np.sin(T * .9 + ph * 2)) % 1344
        if cam.cz * near > .93: continue
        X, Y, k = cam.put(a, b, near); blur = macro * abs(near - 1.03) * 15 + .0
        R = (1.5 * sz + blur) * min(k, 4.5 * S * 1.43); up = .55 + .45 * np.sin(T * 1.7 * sz + ph * 3)
        tint = np.array([1, .84, .52]) * (1 - .35 * dim) + GREEN * lamp * .5
        if R > 7 * S: disc(img, X, Y, min(R, 74 * S), tint * .17 * up, ring=.9)
        else: disc(img, X, Y, max(R * 1.6, 2.2 * S), tint * .75 * up)

    img = bloom(img, .86, .55 + .45 * (np.exp(-hit * 4) if hit > 0 else 0) + .2 * (np.exp(-deep * 4) if deep > 0 else 0))
    for t0, k in ((hit, .42), (deep, .5)):
        if 0 <= t0 < .5: img = img + (np.array([.75, 1, .85]) * k * np.exp(-t0 * 13)).astype(np.float32)
    return finish(smear(img, cam, camera(t + .5 / 24, w)), .30 + .28 * macro)


if __name__ == "__main__":
    shoot(frame, LONG, *sys.argv[2:])

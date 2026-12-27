"""Turns render passes into looks: ink (comic noir), neon (cyber) and the grades of the photoreal worlds. numpy + opencv."""
import cv2, json, numpy as np, os, sys
ACC, PAPER, INKC = (np.array(c, "f4") / 255 for c in ((58, 226, 154), (243, 238, 226), (11, 10, 14)))   # Zado's mint, paper, ink
sst = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def load(p):
    a = cv2.imread(p, cv2.IMREAD_COLOR)
    if a is None: raise FileNotFoundError(p)
    return a[..., ::-1].astype("f4") / 255
def save(a, p): cv2.imwrite(p, (np.clip(a, 0, 1) * 255 + .5).astype("u1")[..., ::-1])
def blur(a, s):
    if s < .3: return a
    q = int(s / 4)
    if q < 2: return cv2.GaussianBlur(a, (0, 0), s)
    h, w = a.shape[:2]; b = cv2.resize(a, (max(1, w // q), max(1, h // q)), interpolation=cv2.INTER_AREA); return cv2.resize(cv2.GaussianBlur(b, (0, 0), s / q), (w, h), interpolation=cv2.INTER_LINEAR)
def noise(h, w, ch, cw, seed):   # smooth random field, one value per ch x cw pixels, 0..1
    g = np.random.default_rng(int(seed)).random((int(h / ch) + 3, int(w / cw) + 3), dtype="f4"); return cv2.resize(g, (max(w, int(g.shape[1] * cw)), max(h, int(g.shape[0] * ch))), interpolation=cv2.INTER_LINEAR)[:h, :w]
def disk(r): n = max(1, int(round(r))); return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * n + 1, 2 * n + 1))
def xy(h, w): return np.meshgrid(np.arange(w, dtype="f4"), np.arange(h, dtype="f4"))


def edges(nrm, paint, k):   # creases from normals, outlines from paint
    e = np.zeros(nrm.shape[:2], "f4")
    for ax in (0, 1):
        d = np.abs(np.roll(nrm, -1, ax) - np.roll(nrm, 1, ax)).sum(-1); q = np.abs(np.roll(paint, -1, ax) - np.roll(paint, 1, ax)).max(-1); e = np.maximum(e, np.maximum(sst(d, .34, .64), sst(q, .68, .95)))
    e[:2] = e[-2:] = 0; e[:, :2] = e[:, -2:] = 0      # np.roll wraps round
    return cv2.dilate(e.astype("f4"), disk(k)) if k >= .8 else e.astype("f4")


def dots(tone, cell, ang=.785):   # tone 0..1 -> round screen, returns coverage
    x, y = xy(*tone.shape); c, s = np.cos(ang), np.sin(ang); u, v = (x * c + y * s) / cell, (-x * s + y * c) / cell; d = np.hypot(u - np.round(u), v - np.round(v)); r = np.sqrt(np.clip(tone, 0, 1)) * .74
    return np.where(tone > .93, 1, np.where(tone < .015, 0, np.clip((r - d) * cell * .9 + .5, 0, 1))).astype("f4")


def teeth(h, k, seed):   # how far the brush runs into the dark, row by row
    g = np.random.default_rng(int(seed)); s, y, Y = np.zeros(h, "f4"), 0., np.arange(h)
    while y < h: w = k * (5 + 11 * g.random()); s = np.maximum(s, (.15 + .85 * g.random() ** 1.4) * np.clip(1 - np.abs(Y - y) / w, 0, 1)); y += w * (1.1 + 1.6 * g.random())
    return s[:, None].astype("f4")


def ink(base, f, rain=1.0):
    p, l, n, x = (load(base + s + ".png") for s in ("paint", "lit", "nrm", "aux")); h, w = p.shape[:2]; k = h / 1920; X, Y = xy(h, w); q = int(f // 3)          # the drawing is redrawn every third frame
    mx, my = X + (noise(h, w, 30 * k, 30 * k, q) - .5) * 5 * k, Y + (noise(h, w, 30 * k, 30 * k, q + 900) - .5) * 5 * k; p, l, n, x = (cv2.remap(a, mx, my, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE) for a in (p, l, n, x))
    act, shd = x[..., 0] > .75, x[..., 1] > .4; txt = cv2.morphologyEx(((x[..., 0] > .38) & ~act).astype("u1"), cv2.MORPH_OPEN, disk(3 * k)) > 0
    shine, white, acc = (p[..., 0] > .5) & (p[..., 1] < .5), (p[..., 0] > .5) & (p[..., 1] >= .5), (p[..., 1] > .5) & (p[..., 0] <= .5)
    L, T = blur(l[..., 0], 2 * k), l[..., 1]; L = np.where(act, np.maximum(L, cv2.remap(L, X - teeth(h, k, q // 3 + 70) * w * .085, Y, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)), L); br = noise(h, w, 9 * k, 190 * k, q + 11) * .65 + noise(h, w, 3.5 * k, 70 * k, q + 12) * .35 - .5          # bristles: long and flat
    hard = sst(L + br * (.62 * act + .30 * ~act), .235, .262); grey = dots(sst(L, .05, .27) * .50, 10.5 * k); paper = dots(sst(T + br * .16, .0, .95) * 1.02, 13 * k)
    cover = np.where(acc, np.maximum(hard, grey), np.where(white, np.where(T > .004, paper, np.maximum(hard, grey * .9)), 0)); cover = np.where(shine | (txt & (shine | acc)) | (white & shd), 1, cover)      # the glints on the lenses never go out
    out = INKC + (np.where(acc[..., None], ACC, PAPER) - INKC) * cover[..., None]; hi = dots(sst(L + br * .03, .835, .925) * .55, 11.5 * k) * acc * act; out += (PAPER - out) * hi[..., None]     # paper dots where the light is strongest
    if txt.any():   # sides of the letters are hatched, the faces are a little worn
        side = txt & acc; hat = (np.sin((X * .35 + Y) / (4.2 * k)) + (noise(h, w, 30 * k, 12 * k, 3) - .5) * 1.6 > .55) & side; crack = (np.abs(noise(h, w, 46 * k, 90 * k, 21) - .5) < .0065) & txt & ~acc; out[hat | crack] = INKC
    near = cv2.dilate((act | txt).astype("u1"), disk(3 * k)) > 0; dark = blur(out.mean(-1), 8 * k); e = np.where(near, edges(n, p, 2.4 * k), edges(n, p, .9 * k) * .85); out += (np.where((dark < .40)[..., None], PAPER, INKC) - out) * e[..., None]
    fl = (n[..., 2] > .765) & (np.abs(n[..., 0] - .72) < .03) & (np.abs(n[..., 1] - .72) < .03) & ~act & ~txt & ~shine; rows = np.flatnonzero(fl.mean(1) > .12)      # facing up, as the scene's view transform stores it
    if len(rows):   # wet street: whatever is above lies in it, cut into strokes
        feet = np.flatnonzero(act.mean(1) > .01); y0 = min(float(feet[-1]) if len(feet) else rows[0], h - 2.); yh = float(rows[0]); v = np.clip((Y - yh) / h, 0, 1); rip = noise(h, w, 1, 1, 0) * 0
        lane = np.log1p(v * 46) * 150; S = noise(700, 700, 2.4, 60, q // 2 + 40); S = cv2.remap(S, (X / k * .42) % 690, np.clip(lane, 0, 690), cv2.INTER_LINEAR)
        src = 2 * y0 - Y + (S - .5) * 34 * k; R = cv2.remap(out, X + (S - .5) * 60 * k * (v * 2 + .15), np.clip(src, 0, h - 1), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE); t = np.clip((Y - y0) / (h * .42), 0, 1)
        lay = (S < .60 - .34 * t) & (Y > y0 - 2 * k) & (src > 0); G = S > .815 - .06 * sst(blur(R.mean(-1), 40 * k), .1, .6); drawn = white & fl & (T > .004)
        wet = INKC + (R - INKC) * lay[..., None]; wet[G] = PAPER; out = np.where((fl & ~drawn)[..., None], wet, out); cut = drawn & (S > .72) ; out[cut] = INKC
    d = cv2.distanceTransform((~act).astype("u1"), cv2.DIST_L2, 3) / k
    if act.any():   # a sticker line round him: light on dark, dark on light
        bg_ = (~act).astype("f4"); loc = blur(out.mean(-1) * bg_, 11 * k) / (blur(bg_, 11 * k) + 1e-3); wd = 7.4 + 5 * (noise(h, w, 120 * k, 120 * k, 5) - .5); rg = np.clip((wd - d) * k + .5, 0, 1) * (d > 0) * ~txt; out += (np.where((loc > .5)[..., None], INKC, PAPER) - out) * rg[..., None]
    if shd.any():   # the shades are the hero: a clean white line round them, always
        ds = cv2.distanceTransform((~shd).astype("u1"), cv2.DIST_L2, 3) / k; fr = 1 if not act.any() else np.clip((act.sum() / shd.sum() - 2) / 3, .6, 1); rg = np.clip((5.4 * fr + 2.4 * (noise(h, w, 90 * k, 90 * k, 8) - .5) - ds) * k + .5, 0, 1) * (ds > 0) * ~txt; out += (PAPER - out) * rg[..., None]
    if txt.any(): dt = cv2.distanceTransform((~txt).astype("u1"), cv2.DIST_L2, 3) / k; rg = np.clip((8 - dt) * k + .5, 0, 1) * (dt > 0); out += (INKC - out) * rg[..., None]
    if rain: r = rainfall(h, w, f, k) * rain; out += (np.where((out.mean(-1) > .62)[..., None], INKC, PAPER) - out) * (r * np.where(act | txt, .75, 1))[..., None]
    return out + (np.random.default_rng(int(f // 2)).standard_normal((h, w, 1), dtype="f4") * .012)


def rainfall(h, w, f, k):
    im = np.zeros((h, w), "u1"); g = np.random.default_rng(9)
    for i in range(120):
        x, y0, L, sp = g.random() * w * 1.35, g.random() * h * 1.35, (60 + 250 * g.random() ** 2) * k, (80 + 60 * g.random()) * k; y = (y0 + f * sp) % (h * 1.35) - L
        cv2.line(im, (int((x - y * .20) * 8), int(y * 8)), (int((x - (y + L) * .20) * 8), int((y + L) * 8)), 255, max(1, int(round((1.1 + 2.2 * g.random() ** 2) * k))), cv2.LINE_AA, 3)
    return im.astype("f4") / 255


def neon(base, f):
    a, p, n, x = (load(base + s + ".png") for s in ("rgb", "paint", "nrm", "aux")); h, w = a.shape[:2]; k = h / 1920; A = x[..., 0]; act, line = sst(A, .08, .16), sst(cv2.dilate(A, disk(1.5 * k)), .25, .45)
    a = a * act[..., None] + blur(a, 3.2 * k) * (1 - act)[..., None] * 1.15                               # the room is soft and dim, he is sharp
    e = edges(n, p, 1.0 * k) * line; g = cv2.dilate((p[..., 1] > .5) * (p[..., 0] < .5) * np.float32(1), disk(3 * k)) * (A > .7); col = np.where(g[..., None] > .5, np.array((.42, 1, .58), "f4"), np.array((.50, .92, 1), "f4"))
    m = (A > .75).astype("u1"); d = cv2.distanceTransform(1 - m, cv2.DIST_L2, 3) / k; gd = cv2.dilate(((p[..., 1] > .5) & (p[..., 0] < .5) & (A > .75)).astype("f4"), disk(9 * k)); rc = np.where(gd[..., None] > .5, np.array((.60, 1, .62), "f4"), np.array((.62, .95, 1), "f4")); rg = np.clip((3.4 - d) * k + .5, 0, 1) * (d > 0) * m.any()
    lum = np.maximum(a - .55, 0) * act[..., None] + (e * .70)[..., None] * col + rg[..., None] * rc * 1.5; out = a + (e * .95)[..., None] * col + rg[..., None] * rc * 1.2 + blur(lum, 4 * k) * .9 + blur(lum, 17 * k) * 1.0 + blur(lum, 60 * k) * .75
    out *= .95 + .05 * np.sin(np.arange(h, dtype="f4")[:, None, None] / k * 1.05 + f * .6); s = int(round(1.6 * k))
    if s: out[..., 0], out[..., 2] = np.roll(out[..., 0], s, 1), np.roll(out[..., 2], -s, 1)
    return 1 - np.exp(-out * 1.3)


GRADE = {"noir": (.020, 1.08, 1.10, (1, .30, .20)), "vault": (.018, 1.04, 1.06, (1, .62, .34)), "gold": (.018, 1.05, 1.08, (1, .55, .22)), "home": (.016, 1.04, 1.08, (.55, 1, .70))}   # black point, gamma, saturation, halation colour
def photo(base, w):
    a = load(base + "rgb.png"); k = a.shape[0] / 1920; bp, g, s, hc = GRADE[w]; a = np.clip((a - bp) / (1 - bp), 0, 1) ** g; y = a @ np.array((.2126, .7152, .0722), "f4"); a = y[..., None] + (a - y[..., None]) * s
    hot = np.maximum(a.max(-1) - .72, 0); return np.clip(a, 0, 1) + (blur(hot, 9 * k) * .55 + blur(hot, 38 * k) * .50)[..., None] * np.array(hc, "f4")


def world(d, shot, w, f, **k):
    b = f"{d}/{shot}_{w}_{f:04d}_"; return ink(b, f, **k) if w == "ink" else neon(b, f) if w == "cyber" else photo(b, w)
def aux(d, shot, w, f): return load(f"{d}/{shot}_{w}_{f:04d}_aux.png")
def marks(d, shot, w, f, W, H): return {k: np.array((x * W, y * H)) for k, (x, y) in json.load(open(f"{d}/{shot}_{w}_{f:04d}.json")).items()}


if __name__ == "__main__":   # post.py DIR OUT : style every frame found, for review
    from multiprocessing import get_context
    d, o = sys.argv[1:3]; os.makedirs(o, exist_ok=True); cv2.setNumThreads(1)
    def one(n): s, w, f, _ = n.rsplit("_", 3); save(world(d, s, w, int(f)), f"{o}/{s}_{w}_{f}.png")
    with get_context("fork").Pool(os.cpu_count()) as p: p.map(one, sorted(x for x in os.listdir(d) if x.endswith("_rgb.png")), 2)

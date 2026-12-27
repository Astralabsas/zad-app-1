"""The cut: styled worlds in, finished frames out. edit.py PASSES OUT [--frames a-b] [--jobs n]"""
import json, os, sys, numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from post import world, load, save, blur, sst, PAPER, INKC
from shots import SHOTS
D = ORDER = None
W5 = ["ink", "vault", "noir", "gold", "cyber"]; LINE = {"ink": (1, 1, 1), "vault": (.80, .88, 1), "noir": (1, .85, .8), "gold": (1, .76, .28), "cyber": (.35, .92, 1)}
sm = lambda x, a, b: float(sst(np.float32(x), a, b))
mixv = lambda a, b, t: a + (b - a) * t
_c = {}
def memo(k, fn):
    if k not in _c: _c[k] = fn()
    return _c[k]
def still(w): return memo(("still", w), lambda: world(D, "still", w, 764))
def fit(a, h, w): return a if a.shape[:2] == (h, w) else np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).resize((w, h), Image.LANCZOS), "f4") / 255
def zoom(a, k, dx=0, dy=0, rot=0):   # about the centre, k > 1 is closer
    if abs(k - 1) < 1e-4 and not dx and not dy and not rot: return a
    h, w = a.shape[:2]; c, s = np.cos(rot) / k, np.sin(rot) / k; cx, cy = w / 2 + dx, h / 2 + dy
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).transform((w, h), Image.AFFINE, (c, s, w / 2 - c * cx - s * cy, -s, c, h / 2 + s * cx - c * cy), Image.BICUBIC); return np.asarray(im, "f4") / 255
def grid(h, w): return memo(("g", h, w), lambda: np.mgrid[0:h, 0:w].astype("f4"))
def keys(f, tab):
    for (a, p), (b, q) in zip(tab, tab[1:]):
        if f <= b: t = sm(f, a, b); return [mixv(x, y, t) for x, y in zip(p, q)]
    return list(tab[-1][1])


# ---- four worlds on one body
SPLIT = [(42, (0, 0, 1, 1)), (50, (0, 0, 1, 1)), (59, (.38, .38, 1, 1)), (69, (.30, .44, .72, 1)), (80, (.27, .50, .52, .77)), (92, (.25, .49, .49, .75)), (99, (.70, .84, .84, .97)), (106, (.03, .10, .10, .22)), (113, (.25, .49, .49, .75)), (119, (.49, .50, .50, .51)), (124, (0, 0, 1, 1))]
def split(f):
    b = keys(f, SPLIT); need = [n for n, a, z in zip(W5, [0, *b], [*b, 1]) if z - a > .004]; im = {n: world(D, "split", n, f) for n in need}; h, w = im[need[0]].shape[:2]; y, x = grid(h, w); k = h / 1920
    out = np.zeros((h, w, 3), "f4"); glow = np.zeros_like(out); edge = [0] + [None] * 4 + [1]; X = [np.full(h, -9., "f4")]
    for i, v in enumerate(b): amp = (.020 + .05 * (sm(f, 94, 99) - sm(f, 107, 113))) * w * min(1, 8 * v * (1 - v)); yy = y[:, 0] / h; X.append(v * w + amp * np.sin(5.2 * yy + f * .33 + i * 1.7) + amp * .7 * (yy - .5) * (-1) ** i)
    X.append(np.full(h, w + 9., "f4"))
    for i, n in enumerate(W5):
        if n in im: m = np.clip(x - X[i][:, None] + .5, 0, 1) * np.clip(X[i + 1][:, None] - x + .5, 0, 1); out += im[n] * m[..., None]
    seen = set()
    for i, v in enumerate(b):
        if not .004 < v < .996 or round(v, 2) in seen and f < 116: continue
        seen.add(round(v, 2)); d = np.abs(x - X[i + 1][:, None]) / k; c = np.array(LINE[W5[i + 1] if W5[i + 1] != "noir" else W5[i]], "f4"); q = 1 + 2.5 * np.exp(-((f - 119) / 3) ** 2)
        glow += (np.exp(-(d / 2.4) ** 2) * 1.5 + np.exp(-d / 9) * .75 + np.exp(-d / 46) * .30)[..., None] * c * q
    out = 1 - (1 - np.clip(out, 0, 1)) * np.exp(-glow * 1.4); img = Image.fromarray((np.clip(out, 0, 1) * 255).astype("u1")); d = ImageDraw.Draw(img); r = 34 * k
    for i, v in enumerate(b):   # the handle that drags each world in
        if .03 < v < .97 and f < 117 and W5[i + 1 if i > 1 else i] != "noir":
            yy = (.60, .16, .30, .22)[i] * h + 14 * k * np.sin(f / 5 + i); xx = X[i + 1][int(yy)]; n = W5[i + 1] if i > 1 else W5[i]; c = tuple(int(255 * q) for q in LINE[n]); pulse = r * (1.5 + .5 * ((f * .12 + i * .3) % 1))
            d.ellipse((xx - pulse, yy - pulse, xx + pulse, yy + pulse), outline=c, width=max(1, int(2 * k))); d.ellipse((xx - r, yy - r, xx + r, yy + r), fill=(12, 14, 18), outline=c, width=max(2, int(5 * k)))
            for s in (-1, 1): d.rounded_rectangle((xx + s * .47 * r - .36 * r, yy - .22 * r, xx + s * .47 * r + .36 * r, yy + .24 * r), .1 * r, fill=c)
            d.line((xx - .2 * r, yy - .1 * r, xx + .2 * r, yy - .1 * r), fill=c, width=max(1, int(4 * k)))
            p = [(0, 0), (0, 40), (10, 31), (18, 47), (26, 43), (18, 28), (31, 27)]; d.polygon([(xx + r * .5 + a * k, yy + r * .5 + z * k) for a, z in p], fill="white", outline=(10, 10, 10))
    return np.asarray(img, "f4") / 255


def halftone(a, cell, hold=.0):   # the picture falls apart into its own dots, one dot stays in the centre
    h, w = a.shape[:2]; y, x = grid(h, w); cy, cx = h / 2, w / 2; u, v = (x - cx) / cell, (y - cy) / cell; iu, iv = np.round(u), np.round(v)
    yy, xx = np.clip(iv * cell + cy, 0, h - 1).astype(int), np.clip(iu * cell + cx, 0, w - 1).astype(int); c = blur(a, cell * .28)[yy, xx]; lum = c.mean(-1); r = np.sqrt(np.clip(1.08 - lum, .03, 1)) * .68
    d = np.hypot(u - iu, v - iv); m = np.clip((r - d) * cell + .5, 0, 1)[..., None]; dk = np.where((c[..., 1] - c[..., 0] > .18)[..., None], c, INKC); return PAPER + (dk - PAPER) * m


def tiles(a, b, t, nx=4, ny=7):   # a wall of cards turns over
    h, w = a.shape[:2]; out = np.zeros_like(a) + np.array((.02, .06, .04), "f4")
    for j in range(ny):
        for i in range(nx):
            x0, x1, y0, y1 = i * w // nx, (i + 1) * w // nx, j * h // ny, (j + 1) * h // ny; q = np.clip(t * 1.9 - (abs(i - (nx - 1) / 2) / nx + abs(j - (ny - 1) / 2) / ny) * .9, 0, 1); c = np.cos(np.pi * q); src = a if c > 0 else b; c = max(abs(c), .02); cw = x1 - x0; xs = ((np.arange(cw) - cw / 2) / c + cw / 2); ok = (xs >= 0) & (xs < cw)
            tile = src[y0:y1, x0:x1][:, np.clip(xs, 0, cw - 1).astype(int)] * (.35 + .65 * c); out[y0:y1, x0:x1][:, ok] = tile[:, ok]
            if 0 < q < 1: g = max(1, h // 480); out[y0:y0 + g, x0:x1][:, ok] = (.95, .85, .6); out[y1 - g:y1, x0:x1][:, ok] = (.95, .85, .6)
    return out


ATLAS = None
def ascii_(a, k):   # the same picture, typed
    global ATLAS
    if ATLAS is None: t = np.asarray(Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "code.png")).convert("L"), "f4") / 255; ATLAS = np.stack([t[j * 40:j * 40 + 40, i * 32:i * 32 + 32] for j in range(24) for i in range(64)])
    h, w = a.shape[:2]; cw, ch = max(4, int(18 * k)), max(5, int(24 * k)); y, x = grid(h, w); y, x = y.astype(int), x.astype(int); cy, cx = y // ch, x // cw; s = nd.uniform_filter(a, (ch, cw, 0)); c = s[np.clip(cy * ch + ch // 2, 0, h - 1), np.clip(cx * cw + cw // 2, 0, w - 1)]
    g = ATLAS[(cy * 7919 + cx * 104729) % len(ATLAS), (y % ch) * 40 // ch, (x % cw) * 32 // cw]; return np.clip(c * 2.3, 0, 1.2) * g[..., None] + c * .10


def warp(src, quad, h, w):   # src onto a quad (tl, tr, br, bl) in pixels
    sh, sw = src.shape[:2]; A, B = [], []
    for (X, Y), (u, v) in zip(quad, ((0, 0), (sw, 0), (sw, sh), (0, sh))): A += [[X, Y, 1, 0, 0, 0, -u * X, -u * Y], [0, 0, 0, X, Y, 1, -v * X, -v * Y]]; B += [u, v]
    co = np.linalg.solve(np.array(A, float), np.array(B, float)); m = Image.fromarray(np.full((sh, sw), 255, "u1"))
    f = lambda i: np.asarray(i.transform((w, h), Image.PERSPECTIVE, tuple(co), Image.BICUBIC), "f4") / 255; return f(Image.fromarray((np.clip(src, 0, 1) * 255).astype("u1"))), f(m)


def proj(f):
    a = world(D, "proj", "noir", f); h, w = a.shape[:2]; k = h / 1920; j = json.load(open(f"{D}/proj_{f:04d}.json")); q = [(x * w, (1 - y) * h) for x, y in j["screen"]]; eyes = [(x * w, (1 - y) * h) for x, y in j["eyes"]]
    i = 0 if f < 641 else 1 if f < 659 else 2; t0 = (623, 641, 659)[i]; n = ("ink", "vault", "gold")[i]; pic = still(n)
    if f - t0 < 5 and i: pic = np.roll(np.concatenate([pic, still(("ink", "vault", "gold")[i - 1])]), int(-(1 - sm(f, t0, t0 + 5)) * pic.shape[0]) * -1, 0)[:pic.shape[0]] * 1.0
    im, m = warp(pic, q, h, w); on = min(1, (f - 622) / 4) * (.93 + .07 * np.sin(f * 2.1)) * (1 - sm(f, 673, 677)); y, x = grid(h, w)
    beam = Image.new("L", (w, h)); d = ImageDraw.Draw(beam)
    ex, ey = np.mean(eyes, 0); d.polygon([(ex, ey - 14 * k), q[0], q[1], q[2], q[3], (ex, ey + 14 * k)], fill=255); far = np.hypot(x - ex, y - ey); B = blur(np.asarray(beam, "f4") / 255, 5 * k); ang = np.arctan2(y - ey, x - ex); ray = .72 + .28 * np.sin(ang * 46 + .5 * np.sin(f * .4)) * np.sin(ang * 17 + 1)
    tint = nd.uniform_filter(pic, (pic.shape[0] // 3, pic.shape[1] // 3, 0)).mean((0, 1)); tint = tint / max(tint.max(), .05); B = (B * ray * np.exp(-far / (780 * k)))[..., None] * (.45 + .55 * tint)
    out = a + im * m[..., None] * on * .95 + blur(im * m[..., None], 40 * k) * on * .30 + B * on * .75; y0 = int(max(q[2][1], q[3][1]))
    if y0 < h - 4: r = im[max(0, 2 * y0 - h):y0][::-1]; r = blur(r, 9 * k); out[y0:y0 + len(r)] += r * on * .30 * np.linspace(1, .2, len(r))[:, None, None]
    return out


STOP = (770, 775, 781, 786, 792)
def slots(f):   # five reels, one world each
    pics = [still(n) for n in W5]; h, w = pics[0].shape[:2]; out = np.zeros((h, w, 3), "f4"); k = h / 1920; cw = w / 5
    for i in range(5):
        x0, x1 = int(i * cw), int((i + 1) * cw); s = STOP[i]; left = max(0, s - f); fast = left > 0
        if not fast:
            t = (f - s) / 30; off = 34 * k * np.exp(-9 * t) * np.cos(26 * t); out[:, x0:x1] = np.roll(pics[i], int(off), 0)[:, x0:x1]; continue
        ch = int(h / 2.6); pos = (left ** 1.25) * 150 * k; col = []
        for r in range(5):   # full body, small, one per cell
            p = pics[(i + r) % 5]; q = memo(("sl", (i + r) % 5, x1 - x0), lambda p=p: np.asarray(Image.fromarray((np.clip(p, 0, 1) * 255).astype("u1")).crop((int(w * .17), int(h * .22), int(w * .83), int(h * .80))).resize((x1 - x0, ch)), "f4") / 255); col.append(q)
        col = np.concatenate(col); sh = np.roll(col, int(pos) % len(col), 0)[:h]; v = min(60, 1.25 * left ** .25 * 150 * .5) * k; out[:, x0:x1] = nd.uniform_filter1d(sh, max(1, int(v)), axis=0)
    y, x = grid(h, w)
    for i in range(1, 5): lit = 1 if f < STOP[i] else max(0, 1 - (f - STOP[i]) / 5); d = np.abs(x - i * cw) / k; out += (np.exp(-(d / 2) ** 2) + .35 * np.exp(-d / 14))[..., None] * np.array((1, .82, .45)) * lit
    out *= (1 - .55 * np.abs(y / h - .5) ** 1.5 * (f < 792))[..., None]; return out


def mosaic(f):
    a = np.zeros_like(still("noir")); h, w = a.shape[:2]; k = h / 1920; y, x = grid(h, w)
    for i, n in enumerate(W5): a[:, i * w // 5:(i + 1) * w // 5] = still(n)[:, i * w // 5:(i + 1) * w // 5]
    g = np.exp(-(((x + y * .35) / w - mixv(-.3, 1.9, (f - 796) / 12)) / .07) ** 2); return zoom(a + g[..., None] * .55, 1 + .10 * sm(f, 796, 814))


HIT = {28: 1, 82: .8, 140: 1.2, 161: 1.2, 180: 1.2, 238: .8, 305: .7, 327: .5, 403: 1.4, 454: .5, 523: .8, 528: .8, 534: 1.2, 717: .8, 738: 1.8, 770: .4, 775: .4, 781: .4, 786: .4, 792: .7}
FLASH = {28: (.7, (1, .5, .4)), 140: (1, (1, 1, 1)), 238: (.8, (1, 1, 1)), 403: (1, (1, .8, .45)), 623: (.6, (1, .95, .85)), 641: (.45, (1, 1, 1)), 659: (.45, (1, 1, 1)), 738: (1.1, (1, .62, .25)), 796: (.7, (1, .95, .8))}
def frame(f):
    s = next((k for k, v in SHOTS.items() if v["range"][0] <= f <= v["range"][1] and k != "still"), None)
    if s == "split": a = split(f)
    elif s == "proj": a = proj(f)
    elif s: a = world(D, s, SHOTS[s]["worlds"][0], f, **({"rain": 0} if s in ("istrip",) else {}))
    else: a = slots(f) if f < 796 else mosaic(f)
    h, w = a.shape[:2]; k = h / 1920; y, x = grid(h, w)
    if s == "shard" and f > 131:   # light tears out of the corner of the shades
        g = np.random.default_rng(4)
        for i in range(7): an = -2.5 + 5 * g.random(); d = np.abs((x - w * .5) * np.sin(an) - (y - h * .43) * np.cos(an)) / k; side = ((x - w * .5) * np.cos(an) + (y - h * .43) * np.sin(an)) > 0; a = a + ((np.exp(-(d / (2 + (f - 131) * 1.6)) ** 2)) * side)[..., None] * np.array((LINE["ink"], LINE["gold"], LINE["cyber"])[i % 3]) * sm(f, 131, 139)
    if s == "iface" and f < 146: t = (f - 139) / 7; m = np.clip((x / w + .25 * y / h - t * 1.5) * 30, 0, 1)[..., None]; a = a * (1 - m) + np.where(a.mean(-1, keepdims=True) > .8, a, INKC) * m
    if s == "izoom" and f >= 263: a = halftone(a, max(10, 14 * k * 1.36 ** (f - 263)))
    if s == "dial" and f < 280: t = sm(f, 275, 280); r = np.hypot(x - w / 2, y - h / 2) / h; m = np.clip((mixv(.18, .7, t) - r) * h / (4 * k) , 0, 1)[..., None]; a = PAPER + (a - PAPER) * m
    if s == "ghero" and f < 412: a = tiles(memo("burst", lambda: world(D, "burst", "vault", 402)), a, (f - 402) / 10)
    if s == "cfront" and f < 574:
        g = memo("allin", lambda: world(D, "allin", "gold", 555)); n = memo("noise", lambda: nd.zoom(np.random.default_rng(1).random((h // max(5, int(24 * k)) + 2, w // max(4, int(18 * k)) + 2)), (max(5, int(24 * k)), max(4, int(18 * k))), order=0)[:h, :w])
        t1, t2 = sm(f, 555, 562), sm(f, 562, 574); base = np.where((n < t1)[..., None], ascii_(mixv(g, a, sm(f, 558, 566)), k), g); a = np.where((n < t2)[..., None], a, base)
    if s == "cscreen" and f > 612:
        t = ((f - 612) / 10) ** 1.7; p = still("ink"); hh, ww = int(h * mixv(.10, 1.02, t)), int(w * mixv(.22, 1.02, t)); im = np.zeros_like(a); q = fit(p[int(h * .1):int(h * .9)], hh, ww); y0, x0 = (h - hh) // 2, (w - ww) // 2; ys, xs = slice(max(0, y0), min(h, y0 + hh)), slice(max(0, x0), min(w, x0 + ww)); im[ys, xs] = q[max(0, -y0):max(0, -y0) + ys.stop - ys.start, max(0, -x0):max(0, -x0) + xs.stop - xs.start]
        d = (np.abs((x - w / 2) / (ww / 2)) ** 4 + np.abs((y - h / 2) / (hh / 2)) ** 4); m = np.clip((1 - d) * 12, 0, 1)[..., None] * min(1, (f - 612) / 3); a = a * (1 - m) + im * m
    if s == "burst": a = a + np.exp(-np.hypot(x - w / 2, y - h * .5) / (260 * k + 900 * k * sm(f, 396, 402)))[..., None] * np.array((1, .62, .22)) * 1.6 * sm(f, 394, 402)
    if s == "boss": a = a + np.exp(-np.hypot((x - w / 2) * .7, y - h * .62) / (560 * k))[..., None] * np.array((1, .42, .10)) * (1.5 * np.exp(-(f - 738) / 6) + .22)
    sh = sum(p * np.exp(-(f - q) / 3.2) for q, p in HIT.items() if 0 <= f - q < 14)      # every hit moves the camera
    if sh > .02: a = zoom(a, 1 + .035 * sh, 16 * k * sh * np.sin(f * 2.7), 20 * k * sh * np.cos(f * 3.9), .006 * sh * np.sin(f * 1.9))
    for q, (p, c) in FLASH.items():
        if 0 <= f - q < 6: a = a + np.array(c, "f4") * p * .85 * np.exp(-(f - q) / 1.5)
    ink = s and SHOTS[s]["worlds"] == ["ink"]
    if not ink: a = a * (1 - .34 * np.clip(np.hypot((x / w - .5) * 1.15, y / h - .5) - .28, 0, 1) ** 1.4 * 2)[..., None]
    if f > 893: a = a * (1 - .55 * sm(f, 893, 900))
    return np.clip(a, 0, 1) + np.random.default_rng(f).standard_normal((h, w, 1)) * (.012 if not ink else .008)


def run(f): save(frame(f), f"{OUT}/f_{f:04d}.png"); return f
if __name__ == "__main__":
    D, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True); o = lambda k, d: sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d
    sp = o("--frames", "1-900"); fs = list(range(*(lambda a, b: (int(a), int(b) + 1))(*sp.split("-")))) if "-" in sp else [int(v) for v in sp.split(",")]
    from multiprocessing import get_context
    with get_context("fork").Pool(int(o("--jobs", os.cpu_count()))) as p:
        for f in p.imap(run, fs, 4): pass
    print("EDIT_DONE", len(fs))

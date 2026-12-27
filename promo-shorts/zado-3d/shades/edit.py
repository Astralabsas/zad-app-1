"""The cut: styled worlds in, finished frames out. The shades never leave the screen, everything else breaks and rebuilds round them.
edit.py PASSES OUT [--frames a-b] [--jobs n]"""
import cv2, os, sys, numpy as np
from PIL import Image, ImageDraw, ImageFont
from post import world, aux, marks, load, save, blur, noise, dots, sst, xy, disk, ACC, PAPER, INKC
from shots import SHOTS, W5, borders, END
D = None; HERE = os.path.dirname(os.path.abspath(__file__)); FONT = HERE + "/../fonts/lalezar.ttf"
LINE = {"ink": (1, 1, 1), "vault": (.80, .88, 1), "noir": (1, .85, .8), "gold": (1, .76, .28), "cyber": (.35, .92, 1)}
sm = lambda x, a, b: float(sst(np.float32(x), a, b)); mixv = lambda a, b, t: a + (b - a) * t; out3 = lambda t: 1 - (1 - min(max(t, 0), 1)) ** 3
_c = {}
def memo(k, fn):
    if k not in _c: _c[k] = fn()
    return _c[k]
def W(s, w, f): return world(D, s, w, f)
def still(w): return memo(("still", w), lambda: W("still", w, 764))
def warpA(a, M, h, w, border=cv2.BORDER_REFLECT_101): return cv2.warpAffine(a, np.float32(M), (w, h), flags=cv2.INTER_LINEAR, borderMode=border)
def zoom(a, k, dx=0, dy=0, rot=0, c=None):   # about c, k > 1 is closer
    h, w = a.shape[:2]; cx, cy = c or (w / 2, h / 2); M = cv2.getRotationMatrix2D((cx, cy), -rot * 57.2958, k); M[:, 2] += (dx, dy); return warpA(a, M, h, w)
def zoomblur(a, amt, c=None, n=14, rot=0): return sum(zoom(a, 1 + amt * i / (n - 1), rot=rot * i / (n - 1), c=c) for i in range(n)) / n
def streak(a, px, py=0): return cv2.blur(a, (max(1, int(px)), max(1, int(py))))
def rgbsplit(a, d): h, w = a.shape[:2]; return np.dstack([warpA(a[..., i], ((1, 0, s * d), (0, 1, s * d * .4)), h, w) for i, s in enumerate((1, 0, -1))]) if abs(d) >= .5 else a
def glow(h, w, x, y, r, c, p=2.0): X, Y = xy(h, w); return np.exp(-(np.hypot(X - x, Y - y) / r) ** p)[..., None] * np.array(c, "f4")


# ---- breaking and building
def pieces(src, mask, nx=13, frame=None, jit=.25, seed=3):   # cut whatever the mask covers into little cards
    h, w = src.shape[:2]; c = w / nx; g = np.random.default_rng(seed); ys, xs = np.where(mask > .5); P = []
    if not len(ys): return P
    for j in range(int(ys.min() / c), int(ys.max() / c) + 1):
        for i in range(int(xs.min() / c), int(xs.max() / c) + 1):
            x0, y0 = int(i * c), int(j * c); m = mask[y0:y0 + int(c), x0:x0 + int(c)]
            if m.size == 0 or m.mean() < .30: continue
            t = np.dstack([src[y0:y0 + int(c), x0:x0 + int(c)], np.clip(m * 1.4, 0, 1)]).astype("f4")
            if frame is not None: b = max(1, int(round(c * .06))); t[:b] = t[-b:] = (*frame, 1); t[:, :b] = t[:, -b:] = (*frame, 1)
            P.append((x0 + c / 2, y0 + c / 2, t, g.random(6)))
    return P
def fly(a, P, t, c, reach=.75, spin=5, grow=.7, up=0, subs=3, shutter=.05, swirl=0):   # t 0 = whole, 1 = gone. Averages a few instants, so fast pieces smear
    if t <= 0 and not P: return a
    h, w = a.shape[:2]; acc = np.zeros((h, w, 4), "f4")
    for s in range(subs):
        q = max(0, t - s * shutter / max(1, subs)); e = q ** .75; L = np.zeros((h, w, 4), "f4")
        for x, y, tile, r in P:
            dx, dy = x - c[0], y - c[1]; n = np.hypot(dx, dy) + 1e-3; an = np.arctan2(dy, dx) + (r[0] - .5) * .9 + swirl * e; R = n + reach * h * (.35 + .9 * r[1]) * e; k = 1 + grow * r[2] * e; ph = spin * (r[3] - .5) * 2 * e; fx = np.cos(6.3 * r[4] * e)
            px, py = c[0] + R * np.cos(an), c[1] + R * np.sin(an) - up * h * e; th, tw = tile.shape[:2]; hs = int(max(th, tw) * k * .75) + 2; X0, Y0 = int(px) - hs, int(py) - hs
            if X0 >= w or Y0 >= h or X0 + 2 * hs <= 0 or Y0 + 2 * hs <= 0: continue
            co, si = np.cos(ph) * k, np.sin(ph) * k; fx = fx if abs(fx) > .08 else .08; M = np.float32([[co * fx, -si, hs + px - int(px) - co * fx * tw / 2 + si * th / 2], [si * fx, co, hs + py - int(py) - si * fx * tw / 2 - co * th / 2]]); pc = cv2.warpAffine(tile * np.float32((1, 1, 1, 1)), M, (2 * hs, 2 * hs), flags=cv2.INTER_LINEAR)
            sh = .62 + .38 * abs(fx); ax, ay, bx, by = max(0, X0), max(0, Y0), min(w, X0 + 2 * hs), min(h, Y0 + 2 * hs); pc = pc[ay - Y0:by - Y0, ax - X0:bx - X0]; al = pc[..., 3:]; D_ = L[ay:by, ax:bx]; D_[..., :3] = D_[..., :3] * (1 - al) + pc[..., :3] * sh * al; D_[..., 3:] = D_[..., 3:] * (1 - al) + al
        acc += L / subs
    return a * (1 - acc[..., 3:]) + acc[..., :3]
def body(s, w, f): x = aux(D, s, w, f); sh = np.clip((x[..., 1] - .4) * 5, 0, 1); return np.clip((x[..., 0] - .745) * 24, 0, 1) * (1 - sh), sh    # him without the shades, the shades
def centre(s, w, f, H, Wd): m = marks(D, s, w, f, Wd, H); return tuple((m["l"] + m["r"]) / 2)
def empty(a, m):   # the room without him: what is round him runs in
    h, w = a.shape[:2]; q = max(1, round(w / 135)); S = lambda v: cv2.resize(v, (w // q, h // q), interpolation=cv2.INTER_AREA); M = (cv2.dilate(S(m), disk(3)) > .05).astype("u1"); b = cv2.inpaint((np.clip(S(a), 0, 1) * 255).astype("u1"), M, 4, cv2.INPAINT_TELEA).astype("f4") / 255; return cv2.resize(cv2.GaussianBlur(b, (0, 0), 1.5), (w, h), interpolation=cv2.INTER_CUBIC)
def build(a, s, w, f, t, nx=13, frame=None, **k):   # t 1 = scattered, 0 = there. The shades are already in place
    if t <= 0: return a
    h, wd = a.shape[:2]; m, sh = body(s, w, f); soft = cv2.dilate(m, disk(4 * h / 1920)); q = (soft * (1 - sh))[..., None]; base = a * (1 - q) + np.clip(empty(a, soft), 0, 1) * q
    o = fly(base, pieces(a, m, nx, frame), t, centre(s, w, f, h, wd), **k); return o * (1 - sh[..., None]) + a * sh[..., None]


# ---- four worlds on one body
def icon(d, n, x, y, r, c, wd):
    if n == "ink": d.rounded_rectangle((x - .34 * r, y - .42 * r, x + .34 * r, y + .18 * r), .10 * r, fill=c); d.rectangle((x - .34 * r, y - .02 * r, x + .34 * r, y + .07 * r), fill=(12, 14, 18)); d.rounded_rectangle((x - .62 * r, y + .16 * r, x + .62 * r, y + .32 * r), .08 * r, fill=c)
    elif n == "vault":
        for i in range(8): a = i * np.pi / 4; d.line((x + .30 * r * np.cos(a), y + .30 * r * np.sin(a), x + .58 * r * np.cos(a), y + .58 * r * np.sin(a)), fill=c, width=max(2, int(.16 * r)))
        d.ellipse((x - .40 * r, y - .40 * r, x + .40 * r, y + .40 * r), outline=c, width=max(2, int(.15 * r)))
    elif n == "gold": d.ellipse((x - .20 * r, y + .02 * r, x + .02 * r, y + .24 * r), fill=c); [d.polygon([(x, y + .22 * r), (x + s * .52 * r, y - .36 * r), (x + s * .10 * r, y - .28 * r)], fill=c) for s in (-1, 1)]; d.line((x, y + .48 * r, x, y - .1 * r), fill=c, width=max(2, int(.13 * r)))
    else: d.line((x - .46 * r, y - .34 * r, x - .08 * r, y, x - .46 * r, y + .34 * r), fill=c, width=max(2, int(.16 * r)), joint="curve"); d.line((x + .05 * r, y + .36 * r, x + .50 * r, y + .36 * r), fill=c, width=max(2, int(.16 * r)))
def split(f):
    b, lag = borders(f), borders(max(42, f - 4)); need = [n for n, a, z, c, e in zip(W5, [0, *b], [*b, 1], [0, *lag], [*lag, 1]) if max(z - a, e - c) > .004]; im = {n: W("split", n, f) for n in need}; h, w = im[need[0]].shape[:2]; x, y = xy(h, w); k = h / 1920; yy = y[:, 0] / h; HY = (.60, .17, .32, .23)
    out = np.zeros((h, w, 3), "f4"); G = np.zeros_like(out); X = [np.full(h, -9., "f4")]
    for i, v in enumerate(b):   # a string plucked by its handle: the ends come late
        tri = np.abs(yy - HY[i]) / max(HY[i], 1 - HY[i]); buzz = (noise(h, 1, 26 * k, 1, f * 7 + i)[:, 0] - .5) * 7 * k; X.append(np.maximum(X[-1], (v + (lag[i] - v) * tri + .034 * (-1) ** i * (1 - 1.7 * tri) * min(1, 9 * v * (1 - v)) * sm(f, 50, 60)) * w + buzz).astype("f4"))
    X.append(np.full(h, w + 9., "f4"))
    for i, n in enumerate(W5):
        if n in im: m = np.clip(x - X[i][:, None] + .5, 0, 1) * np.clip(X[i + 1][:, None] - x + .5, 0, 1); out += im[n] * m[..., None]
    seen, live = set(), [i for i, v in enumerate(b) if .004 < v < .996]
    for i in live:
        if round(b[i], 2) in seen and f < 116: continue
        seen.add(round(b[i], 2)); d = np.abs(x - X[i + 1][:, None]) / k; c = np.array(LINE[W5[i + 1] if W5[i + 1] != "noir" else W5[i]], "f4"); q = (1 + 2.5 * np.exp(-((f - 119) / 3) ** 2) + 1.3 * abs(b[i] - lag[i]) * 6)
        G += (np.exp(-(d / 2.4) ** 2) * 2.4 + np.exp(-d / 7) * .75 + np.exp(-d / 30) * .20)[..., None] * c * q; g = np.random.default_rng(i * 97)
        for j in range(26):   # sparks jump where the light cuts the letters
            t = ((f + g.random() * 14) % 14) / 14; ys = (g.normal(.235 if f < 80 else .665, .035) + .10 * t * t) * h; xs = X[i + 1][int(np.clip(ys, 0, h - 1))] + (g.random() - .5) * 230 * k * t; r = (1 - t) * 4.5 * k * g.random() + .6; x0, y0 = int(xs), int(ys); R = int(9 * k) + 2
            if R < x0 < w - R and R < y0 < h - R: sx, sy = np.meshgrid(np.arange(-R, R + 1), np.arange(-R, R + 1)); G[y0 - R:y0 + R + 1, x0 - R:x0 + R + 1] += np.exp(-(sx * sx + sy * sy) / (r * r + .5))[..., None] * c * 1.6
    out = 1 - (1 - np.clip(out, 0, 1)) * np.exp(-G * 1.4); img = Image.fromarray((np.clip(out, 0, 1) * 255).astype("u1")); d = ImageDraw.Draw(img); r = 36 * k
    for i in live:   # the handle that drags each world in
        if .03 < b[i] < .97 and f < 117 and W5[i + 1 if i > 1 else i] != "noir":
            Y = HY[i] * h; xx = float(X[i + 1][int(Y)]); n = W5[i + 1] if i > 1 else W5[i]; c = tuple(int(255 * q) for q in LINE[n]); pu = (f * .06 + i * .3) % 1
            for q, a in ((1.35 + .75 * pu, 1 - pu), (1.35, .8)): d.ellipse((xx - r * q, Y - r * q, xx + r * q, Y + r * q), outline=tuple(int(v * a) for v in c), width=max(1, int(2.4 * k)))
            d.ellipse((xx - r, Y - r, xx + r, Y + r), fill=(12, 14, 18), outline=c, width=max(2, int(4.5 * k))); icon(d, n, xx, Y, r, c, k); cursor(d, xx + r * .45, Y + r * .55, k * 1.15)
    return np.asarray(img, "f4") / 255
def cursor(d, x, y, k): d.polygon([(x + a * k, y + z * k) for a, z in ((0, 0), (0, 40), (10, 31), (18, 47), (26, 43), (18, 28), (31, 27))], fill="white", outline=(10, 10, 10), width=max(1, int(2 * k)))


# ---- comic tricks
def poly(m, pts, v=1.0): cv2.fillPoly(m, [np.int32(np.array(pts) * 16)], v, cv2.LINE_AA, 4)
def wedges(h, w, c, seed, n, r0, r1, th=.030, arc=(0, 6.2832)):
    m = np.zeros((h, w), "u1"); g = np.random.default_rng(seed)
    for i in range(n): a = arc[0] + (arc[1] - arc[0]) * (i + g.random() * .7) / n; q = th * (.35 + g.random()); s = r0 * (1 + .35 * g.random()); e = r1 * (.62 + .5 * g.random()); u = np.array((np.cos(a), np.sin(a))); v = np.array((-u[1], u[0])); poly(m, [c + u * s, c + u * e + v * e * q, c + u * e - v * e * q], 255)
    return m.astype("f4") / 255
def drops(h, w, c, seed, n, r, size, squash=.62):   # ink thrown from the middle
    m = np.zeros((h, w), "u1"); g = np.random.default_rng(seed)
    for i in range(n):
        a = 6.2832 * (i + g.random()) / n; R = r * (.55 + .9 * g.random()); s = size * (.35 + g.random()); u = np.array((np.cos(a), np.sin(a))); v = np.array((-u[1], u[0])); p = np.array(c) + u * R * (1, squash) * 1.0; L = s * (2.2 + 2.4 * g.random())
        poly(m, [p - u * L, *[p + (u * np.cos(q) + v * np.sin(q)) * s * .62 for q in np.linspace(-1.75, 1.75, 11)]], 255)
    return m.astype("f4") / 255
def crown(h, w, c, t, s, seed=4):   # the puddle jumps: ragged sheets of water with ink in the folds, drops, rings
    m, l = np.zeros((h, w), "u1"), np.zeros((h, w), "u1"); g = np.random.default_rng(seed); e = np.sin(np.pi * min(1, t * 1.08)) ** .7; R = s * (.80 + .75 * t); P = lambda p: np.int32(np.array(p) * 16); lw = max(1, int(s * .022)); n = 15
    for q, z in ((1.55, .8), (1.15, 1)): cv2.ellipse(m, tuple(np.int32((c[0] * 16, c[1] * 16))), tuple(np.int32((R * q * 16, R * q * .20 * 16))), 0, 0, 360, 255, max(1, int(s * .035 * z * (1.2 - t))), cv2.LINE_AA, 4)
    for back in (1, 0):   # far side first
        for i in range(n):
            a = np.pi * (i + .5 + .5 * (g.random() - .5)) / n; x = np.cos(a); base = np.array((c[0] + x * R, c[1] + (-1 if back else 1) * np.sin(a) * R * .17)); H = s * e * (.30 + .75 * g.random()) * (.62 if back else 1) * (.55 + .6 * np.sin(a)); out = np.array((x * (.55 + .5 * t) * H * .8, -H)); wd = R * (1.9 / n) * (.7 + .6 * g.random()); tip = base + out; bend = base + out * .55 + np.array((-x * wd * .25, 0))
            blade = [base + (-wd, 0), bend + (-wd * .42, 0), tip + (-wd * .07, 0), tip + (wd * .07, 0), bend + (wd * .46, 0), base + (wd, 0)]; cv2.fillPoly(m, [P(blade)], 255, cv2.LINE_AA, 4); cv2.fillPoly(l, [P(blade)], 0, cv2.LINE_AA, 4); cv2.polylines(l, [P(blade[:3])], False, 255, lw, cv2.LINE_AA, 4); cv2.polylines(l, [P(blade[3:])], False, 255, lw, cv2.LINE_AA, 4)
            for o in (-.30, .12): cv2.polylines(l, [P([base + (wd * o, 0), bend + (wd * o * .5, H * .06), base + out * (.72 + .12 * g.random())])], False, 255, max(1, lw // 2), cv2.LINE_AA, 4)
    for i in range(22):
        a = np.pi * (.06 + .88 * g.random()); v = .7 + 1.5 * g.random(); p = np.array((c[0] + np.cos(a) * s * (.6 + v * t), c[1] - np.sin(a) * s * v * 1.25 * t + s * 1.5 * t * t)); u = np.array((np.cos(a) * v, -np.sin(a) * v * 1.25 + 3 * t)); u /= np.hypot(*u) + 1e-3; z = s * .030 * (.4 + g.random()); k = np.array((-u[1], u[0])); cv2.fillPoly(m, [P([p + u * z * 2.4, p + k * z, p - u * z * 1.2, p - k * z])], 255, cv2.LINE_AA, 4)
    return m.astype("f4") / 255, l.astype("f4") / 255
def paint(a, m, c): return a + (np.array(c, "f4") - a) * m[..., None]
def splat(f, a):   # 140..150: colour, black, then the drawing tears open. The shades sit still
    h, w = a.shape[:2]; k = h / 1920; x = aux(D, "iface", "ink", f); sh = cv2.dilate(np.clip((x[..., 1] - .35) * 4, 0, 1), disk(5 * k)); c = centre("iface", "ink", f, h, w); X, Y = xy(h, w); t = (f - 139) / 4
    if f <= 142: o = np.zeros_like(a) + ACC * .97; o *= (1 - .05 * noise(h, w, 6 * k, 6 * k, f))[..., None]; o = paint(o, drops(h, w, c, 7, 46, h * (.13 + .24 * out3(t)), 26 * k), INKC); o = paint(o, wedges(h, w, c, 11, 40, h * (.36 + .1 * t), h * .75, .006), INKC)
    else:
        o = np.zeros_like(a) + INKC; o = paint(o, drops(h, w, c, 7, 46, h * (.30 + .10 * (f - 142)), 24 * k), PAPER)
        if f > 145: q = (f - 145) / 5; jag = (noise(h, w, 20 * k, 400 * k, 5) + noise(h, w, 70 * k, 400 * k, 6) - 1) * .20; e = np.abs(X / w - .5) + jag - (.62 - .72 * q); m = np.clip(e * w / (2 * k), 0, 1); o = o * (1 - m[..., None]) + a * m[..., None]; o = paint(o, np.clip(1 - np.abs(e * w) / (9 * k), 0, 1) * 1.5 * (q < 1), PAPER) if q < 1 else o
    ring = np.clip(cv2.dilate(sh, disk(7 * k)) - sh, 0, 1); o = paint(o, ring, INKC if f <= 142 else PAPER); return o * (1 - sh[..., None]) + a * sh[..., None]
def halftone(a, cell, shrink=1):   # the picture falls apart into its own dots, one dot stays in the centre
    h, w = a.shape[:2]; x, y = xy(h, w); cy, cx = h / 2, w / 2; u, v = (x - cx) / cell, (y - cy) / cell; iu, iv = np.round(u), np.round(v); yy, xx = np.clip(iv * cell + cy, 0, h - 1).astype(int), np.clip(iu * cell + cx, 0, w - 1).astype(int); c = blur(a, cell * .28)[yy, xx]; lum = c.mean(-1)
    mint = c[..., 1] - c[..., 0] > .18; r = np.where(mint, .80, np.sqrt(np.clip(1.08 - lum, .03, 1)) * .68) * shrink; m = np.clip((r - np.hypot(u - iu, v - iv)) * cell + .5, 0, 1)[..., None]; return PAPER + (np.where(mint[..., None], c, INKC) - PAPER) * m
def sun(a, f):   # his pupil turns into the spotlight of the next shot
    h, w = a.shape[:2]; k = h / 1920; m = marks(D, "istrip", "ink", f, w, h); c = m["lens"]; u = abs(m["lensr"][0] - c[0]); t = (f - 228) / 9; r = u * (.40 + .45 * t); o = paint(a, np.clip(cv2.GaussianBlur((wedges(h, w, c, 5, 26, r * 1.5, r * (2.3 + 1.0 * t), .075) > .5).astype("f4"), (0, 0), max(.6, .8 * k)), 0, 1), PAPER)
    for q, col in ((1.28, INKC), (1.12, PAPER), (.94, INKC), (.86, PAPER)): z = np.zeros((h, w), "u1"); cv2.circle(z, tuple(np.int32(c * 16)), int(r * q * 16), 255, -1, cv2.LINE_AA, 4); o = paint(o, z.astype("f4") / 255, col)
    return o


# ---- cards, code, screens
def poster():   # him as a printed poster on a wall of cards
    a = W("ghero", "gold", 403); x = aux(D, "ghero", "gold", 403); h, w = a.shape[:2]; k = h / 1920; X, Y = xy(h, w); m = cv2.GaussianBlur((x[..., 0] > .6).astype("f4"), (0, 0), 2 * k) > .5; sh = cv2.GaussianBlur((x[..., 1] > .5).astype("f4"), (0, 0), 1.5 * k) > .5; s = cv2.medianBlur((np.clip(a, 0, 1) * 255).astype("u1"), max(3, int(11 * k) | 1)).astype("f4") / 255
    c = centre("ghero", "gold", 403, h, w); an = np.floor(np.arctan2(Y - c[1] - .06 * h, X - c[0]) / 6.2832 * 42).astype(int) % 4; o = np.array(((.045, .05, .045), (.95, .68, .24), (.03, .27, .18), (.85, .44, .16)), "f4")[an]
    skin = (s[..., 1] - s[..., 0] > .07) & (s[..., 1] > .20); white = (s.min(-1) > .40) & (s.max(-1) - s.min(-1) < .17); line = (s.max(-1) > .16) & (s[..., 0] > s[..., 1]); d = cv2.distanceTransform((~m).astype("u1"), cv2.DIST_L2, 3) / k; o[(d > 0) & (d < 9)] = PAPER
    e = marks(D, "ghero", "gold", 403, w, h); neck = e["l"][1] + .76 * abs(e["r"][0] - e["l"][0]); head = m & (Y < neck); o[m] = INKC; o[m & line] = (.80, .58, .22); o[(m & skin) | head] = ACC; o[m & white & ~head] = PAPER; o[sh] = INKC; gl = ((X - c[0]) * 1.0 + (Y - c[1]) * .5) % (w * .25) / (w * .25); core = cv2.erode(sh.astype("u1"), disk(12 * k)) > 0; o[core & ((gl > .30) & (gl < .42) | (gl > .47) & (gl < .50))] = PAPER; return cards(o)
NX, NY = 4, 5
def cards(o):   # white rims, round corners, a sprout in two corners
    h, w = o.shape[:2]; k = h / 1920; x, y = xy(h, w); cw, ch = w / NX, h / NY; u, v = np.abs((x % cw) - cw / 2), np.abs((y % ch) - ch / 2); r = 26 * k; q = np.hypot(np.maximum(u - cw / 2 + r + 5 * k, 0), np.maximum(v - ch / 2 + r + 5 * k, 0)) - r; o = np.where((q > 0)[..., None], np.float32((.02, .05, .035)), np.where((q > -9 * k)[..., None], PAPER, o)); img = Image.fromarray((np.clip(o, 0, 1) * 255).astype("u1")); d = ImageDraw.Draw(img); t = 15 * k
    for i in range(NX):
        for j in range(NY):
            for sx, sy in ((1, 1), (-1, -1)): cx, cy = (i + .5) * cw - sx * (cw / 2 - 36 * k), (j + .5) * ch - sy * (ch / 2 - 40 * k); d.ellipse((cx - t * 1.25, cy - t * 1.25, cx + t * 1.25, cy + t * 1.25), fill=(243, 238, 226)); [d.polygon([(cx, cy + t * .6 * sy), (cx + e * t, cy - t * .5 * sy), (cx + e * t * .2, cy - t * .45 * sy)], fill=(20, 120, 80)) for e in (-1, 1)]
    return np.asarray(img, "f4") / 255
def flips(a, b, t):   # the wall of cards turns over, from the middle out
    h, w = a.shape[:2]; out = np.zeros_like(a) + np.float32((.02, .05, .035)); k = h / 1920
    for j in range(NY):
        for i in range(NX):
            x0, x1, y0, y1 = i * w // NX, (i + 1) * w // NX, j * h // NY, (j + 1) * h // NY; q = np.clip(t * 1.9 - (abs(i - (NX - 1) / 2) / NX + abs(j - (NY - 1) / 2) / NY) * 1.0, 0, 1); c = np.cos(np.pi * q); src = a if c > 0 else b; s = np.sin(np.pi * q); c = max(abs(c), .03); cw, ch = x1 - x0, y1 - y0; g = .16 * s
            M = cv2.getPerspectiveTransform(np.float32(((0, 0), (cw, 0), (cw, ch), (0, ch))), np.float32(((x0 + cw * (1 - c) / 2, y0 - ch * g), (x0 + cw * (1 + c) / 2, y0 + ch * g), (x0 + cw * (1 + c) / 2, y1 - ch * g), (x0 + cw * (1 - c) / 2, y1 + ch * g)))); tile = np.dstack([src[y0:y1, x0:x1] * (.40 + .60 * c), np.ones((ch, cw), "f4")]).astype("f4")
            if 0 < q < 1: e = max(1, int(6 * k)); tile[:e, :, :3] = tile[-e:, :, :3] = tile[:, :e, :3] = tile[:, -e:, :3] = PAPER
            z = cv2.warpPerspective(tile, M, (w, h), flags=cv2.INTER_LINEAR); out = out * (1 - z[..., 3:]) + z[..., :3]
    return out
ATLAS = None
def ascii_(a, k):   # the same picture, typed
    global ATLAS
    if ATLAS is None: t = cv2.imread(HERE + "/code.png", 0).astype("f4") / 255; ATLAS = np.stack([t[j * 40:j * 40 + 40, i * 32:i * 32 + 32] for j in range(24) for i in range(64)])
    h, w = a.shape[:2]; cw, ch = max(4, int(17 * k)), max(5, int(23 * k)); x, y = xy(h, w); y, x = y.astype(int), x.astype(int); cy, cx = y // ch, x // cw; s = cv2.blur(a, (cw, ch)); c = s[np.clip(cy * ch + ch // 2, 0, h - 1), np.clip(cx * cw + cw // 2, 0, w - 1)]; g = ATLAS[(cy * 7919 + cx * 104729) % len(ATLAS), (y % ch) * 40 // ch, (x % cw) * 32 // cw]; c = np.clip(c, 0, 1) ** .62; y_ = c.mean(-1, keepdims=True); c = np.clip(y_ + (c - y_) * 1.6, 0, 1); o = c * 1.5 * np.clip(g * 1.8, 0, 1)[..., None] + c * .16 * (c.max(-1, keepdims=True) > .2); return o + blur(np.maximum(o - .35, 0), 6 * k) * .9
def born(f, a):   # 556..583: gold turns into type, type turns into a man
    h, w = a.shape[:2]; k = h / 1920; x, y = xy(h, w); m = np.clip(aux(D, "cfront", "cyber", f)[..., 0] * 1.5, 0, 1); r = np.hypot((x / w - .5) * .72, y / h - .5) + (noise(h, w, 23 * k, 17 * k, 3) - .5) * .13; txt = ascii_(np.maximum(a, m[..., None] * .06), k)
    if f < 572:
        g = memo("allin", lambda: W("allin", "gold", 555)); t1, t2 = sm(f, 554, 564) * .78, sm(f, 560, 570); gx = ascii_(g, k) * np.float32((.45, .9, 1.1)) * (1 - t2) * (1 - m[..., None]) + txt * (m[..., None] * sm(f, 557, 562) + (1 - m[..., None]) * 0); o = np.where((r < t1)[..., None], gx, g); fr = np.exp(-((r - t1) / .020) ** 2) * (1 - t2); return o + ascii_(np.ones_like(a) * .5, k) * fr[..., None] * np.float32((.4, .9, 1.1)) * 1.3
    ys = mixv(.10, .95, sm(f, 574, 583)) * h; line = np.exp(-np.abs(y - ys) / (3 * k)) * 1.2 + np.exp(-np.abs(y - ys) / (30 * k)) * .4; return np.where((y < ys)[..., None], a, txt) + (line * (574 <= f < 583) * np.exp(-((x / w - .5) / .42) ** 4))[..., None] * np.float32((.6, .95, 1))
def quad(src, q, h, w): sh, sw = src.shape[:2]; M = cv2.getPerspectiveTransform(np.float32(((0, 0), (sw, 0), (sw, sh), (0, sh))), np.float32(q)); return cv2.warpPerspective(src.astype("f4"), M, (w, h), flags=cv2.INTER_AREA), cv2.warpPerspective(np.ones((sh, sw), "f4"), M, (w, h), flags=cv2.INTER_LINEAR)
def lensview(f, a):   # 611..622: another world sits in the lens, we fall into it
    h, w = a.shape[:2]; k = h / 1920; m = marks(D, "cscreen", "cyber", f, w, h); t = ((f - 611) / 11) ** 1.6; gap = np.hypot(*(m["r"] - m["l"])); L = gap * .70; H = L * .74; c = m["l"]; p = still("ink"); x, y = xy(h, w); t2 = sm(f, 618, 622); hw, hh = mixv(L / 2, w * .54, t2), mixv(H / 2, h * .54, t2); c = c + (np.array((w / 2, h / 2)) - c) * t2; s = max(2 * hw / w, 2 * hh / (h * mixv(.62, 1, t2))); im = warpA(p, ((s, 0, c[0] - s * w / 2), (0, s, c[1] - s * h * mixv(.42, .5, t2))), h, w, cv2.BORDER_CONSTANT)
    d = np.abs((x - c[0]) / hw) ** 5 + np.abs((y - c[1]) / hh) ** 5; mk = np.clip((1 - d) * 10, 0, 1)[..., None] * min(1, (f - 610) / 3); a = a * (1 - mk) + im * mk; return zoomblur(a, .16 * sm(f, 615, 621), tuple(c)) if f > 615 else a
def pic(n): p = still(n); h = p.shape[0]; return p[int(h * .17):int(h * .85)]
def proj(f):
    a = W("proj", "noir", f); h, w = a.shape[:2]; k = h / 1920; m = marks(D, "proj", "noir", f, w, h); q = [m[n] for n in ("tl", "tr", "br", "bl")]; x, y = xy(h, w); i = 0 if f < 641 else 1 if f < 659 else 2; t0 = (623, 641, 659)[i]; n = ("ink", "vault", "gold")[i]; p = pic(n)
    if i and f - t0 < 5: s = out3((f - t0) / 5); p = np.roll(np.concatenate([p, pic(("ink", "vault", "gold")[i - 1])]), -int((1 - s) * p.shape[0]), 0)[:p.shape[0]]; p = streak(p, 1, 60 * k * (1 - s) + 1)
    back = out3((f - 622) / 6); full = [np.array(v, float) for v in ((0, -.02 * h), (w, -.02 * h), (w, 1.02 * h), (0, 1.02 * h))]; Q = [mixv(b, c_, back) for b, c_ in zip(full, q)]; p2 = still("ink")[int(h * .17 * back):int(h * mixv(1, .85, back))] if f < 629 else p; im, mk = quad(p2, Q, h, w); mk = mk[..., None]
    if i: im = im * (1 + 1.1 * np.exp(-(f - t0) / 1.6))      # the lamp flares when the slide changes
    on = (.94 + .06 * np.sin(f * 2.1)) * (1 - sm(f, 674, 678)) * (.25 if f in (640, 658) else 1); eyes = (m["l"] + m["r"]) / 2; beam = np.zeros((h, w), "f4"); e = max(10 * k, abs(m["r"][0] - m["l"][0]) * .5); hull = cv2.convexHull(np.float32([eyes + (-e * .4, -14 * k), eyes + (e * .4, 14 * k), *q])); cv2.fillConvexPoly(beam, np.int32(hull * 16), 1.0, cv2.LINE_AA, 4); far = np.hypot(x - eyes[0], y - eyes[1]); ang = np.arctan2(y - eyes[1], x - eyes[0]); ray = .62 + .38 * np.sin(ang * 60 + .5 * np.sin(f * .3)) * np.sin(ang * 23 + 1)
    tint = p.mean((0, 1)); tint = tint / max(tint.max(), .05); B = (blur(beam, 6 * k) * ray * np.exp(-far / (900 * k)) * back)[..., None] * (.35 + .65 * tint); a = a * mixv(.0, 1, back); im = im * mixv(1, .86, back); o = a * (1 - mk * .9) + im * mk * on + blur(im * mk, 42 * k) * on * .28 + B * on * .75
    y0 = int(max(m["br"][1], m["bl"][1])); fl = y0 + int(.02 * h)
    if fl < h - 4: r = cv2.flip(im * mk, 0); r = warpA(r, ((1, 0, 0), (0, 1, 2 * fl - h)), h, w, cv2.BORDER_CONSTANT); r = streak(blur(r, 8 * k), 1, 40 * k); o += r * on * (np.clip(1 - (y - fl) / (h * .30), 0, 1) * (y > fl))[..., None] * .22 * back
    for s in ("l", "r"): o += glow(h, w, *m[s], 62 * k, (1, .93, .78), 1.2) * on * .75 * back
    return zoomblur(o, .20 * (1 - back) + .02 * (f < 630), tuple(eyes)) if f < 629 else o
def flap(f, a):   # the machine looks for his name
    h, w = a.shape[:2]; k = h / 1920; m = marks(D, "who", "cyber", f, w, h); q = [m[n] for n in ("tl", "tr", "br", "bl")]; H, N, cw = 230, 7, 150; im = Image.new("RGB", (N * cw, H), (3, 20, 26)); d = ImageDraw.Draw(im); ft = memo("ft", lambda: ImageFont.truetype(FONT, 168)); g = np.random.default_rng(f // 2)
    for i in range(N):
        x0 = i * cw; d.rounded_rectangle((x0 + 5, 6, x0 + cw - 5, H - 6), 12, fill=(5, 34, 44), outline=(34, 112, 132), width=3); off = 729 + (6 - i) * .8
        if f >= off + 1: continue
        ch = Image.new("L", (cw, H), 0); ImageDraw.Draw(ch).text((cw / 2, H / 2), g.choice(list("٣٧؟#ن٥$٩م٠ق&٤ز")), font=ft, fill=255, anchor="mm"); s = abs(np.cos((f * .8 + i * 1.3))) if f < off else .12; hh = max(8, int(H * (.35 + .65 * s))); ch = ch.resize((cw, hh)); im.paste((214, 252, 255), (x0, (H - hh) // 2), ch); d.line((x0 + 5, H // 2, x0 + cw - 5, H // 2), fill=(3, 18, 24), width=5)
    p, mk = quad(np.asarray(im, "f4") / 255, q, h, w); mk = mk[..., None]; o = a * (1 - mk) + p * mk; hot = np.maximum(p - .55, 0) * mk; return o + blur(hot, 7 * k) * 1.1 + blur(hot, 26 * k) * .8
def dark(f, a):   # 733..737: the lights go out, two eyes stay
    h, w = a.shape[:2]; k = h / 1920; sh = body("who", "cyber", f)[1]; e = np.clip((a.min(-1) - .40) * 5, 0, 1) * sh; m = marks(D, "who", "cyber", f, w, h); t = sm(f, 732, 735); sq = .40 if f < 736 else .16; x, y = xy(h, w); cy = (m["l"][1] + m["r"][1]) / 2; gap = m["r"][0] - m["l"][0]; e = e * (np.abs(y - cy) < gap * .24 * sq) * (np.minimum(np.abs(x - m["l"][0]), np.abs(x - m["r"][0])) < gap * .16); g = e[..., None] * np.float32((.45, .92, 1)); return a * (1 - t) ** 2 * (.9 if f % 2 else .5) + (g * 1.2 + blur(g, 14 * k) * 1.5 + blur(g, 60 * k) * 1.4) * t


# ---- slots, mosaic, the drop
STOP = (770, 775, 781, 786, 792); GOLD = np.float32((1, .82, .45))
def rails(h, w, amt, f=0):
    x, y = xy(h, w); k = h / 1920; o = np.zeros((h, w, 3), "f4")
    for i in range(1, 5): d = np.abs(x - i * w / 5) / k; o += (np.exp(-(d / 3) ** 2) * 1.2 + .40 * np.exp(-d / 16))[..., None] * GOLD * amt[i - 1]
    return o
def slots(f):   # five reels, one world each
    pics = [still(n) for n in W5]; h, w = pics[0].shape[:2]; out = np.zeros((h, w, 3), "f4"); k = h / 1920; ch = int(h / 3.2); x, y = xy(h, w)
    for i in range(5):
        x0, x1 = i * w // 5, (i + 1) * w // 5; s = STOP[i]
        if f >= s: t = (f - s) / 30; out[:, x0:x1] = np.roll(pics[i], int(46 * k * np.exp(-9 * t) * np.cos(26 * t)), 0)[:, x0:x1]; continue
        cell = lambda j: memo(("sl", j, x1 - x0), lambda: cv2.resize(np.clip(pics[j], 0, 1)[int(h * .14):int(h * .90), int(w * .255):int(w * .745)], (x1 - x0, ch), interpolation=cv2.INTER_AREA)); col = np.concatenate([cell((i + r) % 5) for r in range(5)]); left = s - f; v = 190 * k * min(1, left / 7) + 30 * k; sh = np.roll(col, int(left ** 1.15 * 150 * k), 0)[:h]; sh = cv2.blur(sh, (1, max(1, int(v * .55)))); e = np.arange(h) % 1
        for r in range(4): yy = (int(left ** 1.15 * 150 * k) % ch) + r * ch; sh[max(0, yy - int(3 * k)):yy + int(3 * k)] = GOLD * .9
        out[:, x0:x1] = sh
    out *= (1 - .72 * (np.abs(y / h - .5) * 2) ** 2.4 * (f < 793))[..., None]; out += rails(h, w, [1 if f < STOP[i + 1] else max(0, 1 - (f - STOP[i + 1]) / 6) for i in range(4)])
    for i in range(5): out[:, i * w // 5:(i + 1) * w // 5] += .55 * np.exp(-(f - STOP[i]) / 1.6) * GOLD if f >= STOP[i] else 0
    if f < 792:
        for s in (0, 1): z = np.zeros((h, w), "u1"); poly(z, [((w if s else 0), h * .5 - 34 * k), ((w - 44 * k if s else 44 * k), h * .5), ((w if s else 0), h * .5 + 34 * k)], 255); z = z.astype("f4") / 255; out = paint(out, z, (1, .93, .70)) + blur(z, 16 * k)[..., None] * GOLD * .8
    return zoomblur(out, .30 * (1 - (f - 766) / 4)) if f < 770 else out
def mosaic(f):
    h, w = still("noir").shape[:2]; a = np.zeros((h, w, 3), "f4"); x, y = xy(h, w); k = h / 1920
    for i, n in enumerate(W5): a[:, i * w // 5:(i + 1) * w // 5] = still(n)[:, i * w // 5:(i + 1) * w // 5]
    g = np.exp(-(((x + y * .35) / w - mixv(-.3, 1.9, (f - 796) / 11)) / .07) ** 2) + .8 * np.exp(-(((x + y * .35) / w - mixv(-.3, 1.9, (f - 806) / 8)) / .03) ** 2); return zoom(a + g[..., None] * .5, 1 + .05 * sm(f, 796, 814))
def drop(f):   # 815..822: five worlds fall away, the shades stay up
    a = W("lift", "noir", f); h, w = a.shape[:2]; k = h / 1920; t = (f - 814) / 6; m = zoom(mosaic(814), 1); s = t * t * 1.35 * h; x, y = xy(h, w); M = warpA(m, ((1, 0, 0), (0, 1, s)), h, w, cv2.BORDER_CONSTANT); M = streak(M, 1, 260 * k * t + 1); keep = np.clip((y - s) / (60 * k * (1 + 4 * t)), 0, 1)[..., None]; sh = np.clip((aux(D, "lift", "noir", f)[..., 1] - .35) * 4, 0, 1)[..., None]; return (a * (1 - keep) + M * keep) * (1 - sh) + a * sh


def shafts(h, w, c, seed, f, r):   # light torn by dust
    x, y = xy(h, w); an = np.arctan2(y - c[1], x - c[0]) / 6.2832 + .5; g = np.random.default_rng(seed); n = 160; v = cv2.GaussianBlur(np.tile(g.random((1, n), dtype="f4"), (1, 3)), (0, 0), .9)[0]; v = (v - v.min()) / (v.max() - v.min()); i = (an * n + f * .10) % n; a = v[n:][np.int32(i)] * (1 - i % 1) + v[n:][np.int32(i) + 1] * (i % 1); return np.clip(a * 1.9 - .75, 0, 1) * np.exp(-np.hypot(x - c[0], y - c[1]) / r)
def embers(a, f, f0, seed, n, x0, x1, y0, col, up=.55, life=34, size=5):
    h, w = a.shape[:2]; k = h / 1920; g = np.random.default_rng(seed); L = np.zeros_like(a)
    for i in range(n):
        b = f0 + g.random() * life; r = g.random(6)
        if f < b: continue
        t = ((f - b) % life) / life; px = (x0 + (x1 - x0) * r[0] + .05 * np.sin(6 * t + 9 * r[1])) * w; py = (y0 - up * (.4 + .8 * r[2]) * t) * h; s = size * k * (.35 + r[3]) * (1 - t) ** .6; cv2.line(L, (int(px * 8), int(py * 8)), (int((px - (r[4] - .5) * 10 * k) * 8), int((py + 14 * k * (1 - t)) * 8)), tuple(float(v) for v in np.array(col) * (1.5 * (1 - t) * (.6 + .4 * np.sin(f * 1.7 + i)))), max(1, int(s)), cv2.LINE_AA, 3)
    return a + L + blur(L, 7 * k) * 1.4 + blur(L, 24 * k) * .9


HIT = {28: 1, 82: .9, 140: 1.2, 161: 1.3, 180: 1.3, 238: .9, 305: .8, 327: .5, 403: 1.4, 454: .5, 523: .8, 528: .8, 534: 1.2, 717: .8, 738: 1.9, 770: .4, 775: .4, 781: .4, 786: .4, 792: .7, 981: .30}
FLASH = {28: (.38, (1, .45, .35)), 140: (.30, (1, 1, 1)), 238: (.35, (1, 1, 1)), 360: (.7, (1, .8, .45)), 403: (.55, (1, .8, .45)), 469: (.5, (1, .85, .6)), 623: (.5, (1, 1, 1)), 738: (1.2, (1, .60, .24)), 796: (.7, (1, .95, .8)), 901: (.45, (.45, 1, .72)), 981: (.18, (.7, 1, .85))}
SPLITS = {28: 7, 82: 9, 140: 8, 161: 16, 180: 16, 403: 14, 534: 8, 738: 22, 754: 5, 766: 8}
def shot_of(f): return next((k for k, v in SHOTS.items() if v["range"][0] <= f <= v["range"][1] and k != "still" and not (k == "dive" and f == 360) and not (k == "cfly" and f == 600)), None)
def frame(f):
    s = shot_of(f); wd = SHOTS[s]["worlds"][0] if s else None
    a = split(f) if s == "split" else proj(f) if s == "proj" else drop(f) if s == "lift" else W(s, wd, f) if s else slots(f) if f < 796 else mosaic(f); h, w = a.shape[:2]; k = h / 1920; x, y = xy(h, w)
    if s == "open" and f < 12: a = a * (.55 + .45 * sm(f, 1, 9)) + (np.clip(y / h - .55, 0, 1) ** 1.5 * sm(f, 1, 5) * (1 - sm(f, 6, 12)))[..., None] * np.float32((.42, .06, .03))
    if s == "shard" and f > 128:   # the strings of the split get caught on the hinge of the shades and snap
        m = marks(D, s, wd, f, w, h); u = m["r"] - m["l"]; c = m["l"] - u * .52; g = np.random.default_rng(4); t = out3((f - 128) / 4); off = sm(f, 136, 139.5); L = np.zeros((h, w, 3), "f4")
        for i in range(15):
            col = np.array(LINE[("ink", "gold", "cyber", "vault", "ink")[i % 5]], "f4") * (.5 + .7 * g.random()); xt, xb = w * (.02 + .60 * g.random()), w * (.10 + 1.05 * g.random()); wob = 3 * k * np.sin(f * 2.6 + i)
            for e in (np.array((mixv(w * .5, xt, t), -10.)), np.array((mixv(w * .5, xb, t), h + 10.))):
                q = c + (g.random(2) - .5) * 7 * k + wob; z = q + (e - q) * (1 - off * (.55 + .5 * g.random())); cv2.line(L, tuple(np.int32(q * 8)), tuple(np.int32(z * 8)), tuple(float(v) for v in col), max(1, int((1 + 2.4 * g.random() ** 2) * k)), cv2.LINE_AA, 3)
        L *= sm(f, 128, 130); a = 1 - (1 - np.clip(a, 0, 1)) * np.exp(-(L * 1.3 + blur(L, 5 * k) * 1.1 + blur(L, 20 * k) * 1.0)); a = a + glow(h, w, *c, 46 * k * (.4 + t), (1, .95, .88), 1.1) * (1 - off) * 1.2
    if s == "iface" and f < 151: a = splat(f, a)
    for f0, name, c, r0 in ((161, "istep", (.50, .74), .16), (180, "iwide", (.66, .72), .10)):   # sound made visible
        if s == name and f0 <= f < f0 + 8:
            t = (f - f0) / 8; X = aux(D, s, "ink", f)[..., 0]; free = 1 - np.clip(cv2.dilate(X, disk(7 * k)) * 3, 0, 1); C = np.array((c[0] * w, c[1] * h)); a = paint(a, wedges(h, w, C, f // 2, 34, h * (r0 + .16 * t), h * (.62 + .2 * t), .026 * (1 - t)) * free * (t < .8), PAPER); m, l = crown(h, w, (marks(D, s, "ink", f, w, h)["feet"] + np.array((0, 10 * k))), t, (.30 if name == "istep" else .17) * w); a = paint(paint(a, m * (t < .95), PAPER), l * (t < .95), INKC)
    if s == "istrip":
        if f < 209: m, _ = memo("iwm", lambda: body("iwide", "ink", 199)); P = memo("iwp", lambda: pieces(memo("iw", lambda: W("iwide", "ink", 199)), m, 24, PAPER)); a = fly(a, P, (f - 199) / 10, memo("iwc", lambda: centre("iwide", "ink", 199, h, w)), reach=.55, spin=4, grow=.45, swirl=1.2, subs=1)
        if f > 228: a = sun(a, f)
        if f > 233: a = zoomblur(a, .10 * (f - 233))
    if s == "izoom" and f >= 263: a = halftone(a, 14 * k * 62 ** ((f - 263) / 12), mixv(1, .58, sm(f, 269, 275)))
    if s == "dial" and f < 281: t = sm(f, 275, 281); r = np.hypot(x - w / 2, y - h / 2) / h; m = np.clip((mixv(.18, .7, t) - r) * h / (4 * k), 0, 1)[..., None]; a = PAPER + (a - PAPER) * m
    if s == "explode" and f > 347: a = zoomblur(a, .06 * (f - 347))
    if s == "dive": a = zoomblur(a, .05 + .10 * (f < 353) + .16 * sm(f, 356, 359), rot=.10 * sm(f, 355, 359)); t = sm(f, 356.5, 360); a = a * (1 - t) + zoomblur(memo("bars", lambda: W("bars", "vault", 360)), .5 * (1 - t), rot=.2 * (1 - t)) * t
    if s == "glow": a = a * (.35 + .65 * sm(f, 377, 380))
    if s == "burst":
        t = sm(f, 392, 402); c = marks(D, s, wd, f, w, h); c = (c["l"] + c["r"]) / 2; c = (c[0], c[1] + (marks(D, s, wd, f, w, h)["feet"][1] - c[1]) * .52); a = a + (shafts(h, w, c, 3, f, h * (.12 + .42 * t))[..., None] * np.float32((1, .60, .22)) * 1.5 + glow(h, w, *c, h * (.05 + .10 * t), (1, .72, .34), 1.1) * .9) * t
    if s == "ghero" and f < 419:
        p = memo("poster", poster)
        if f < 411: t = (f - 402) / 8; a = zoom(p, 1 + .22 * (1 - out3(t * 1.6))); a = fly(a, memo("bp", lambda: pieces(W("burst", "vault", 402), np.maximum(*body("burst", "vault", 402)), 9, PAPER)), t * .9, (w / 2, h * .52), reach=.95, spin=5, grow=1.6) if f < 409 else a
        else: a = flips(p, a, (f - 410) / 9)
    if s == "spin" and f < 477: P = memo("fp", lambda: pieces(W("bill", "gold", 468), body("bill", "gold", 468)[0], 8, None)); a = fly(a, P, (f - 468) / 8, memo("fc", lambda: centre("bill", "gold", 468, h, w)), reach=1.0, spin=3, grow=1.4, up=.05)
    if s == "spin" and f > 515: a = zoomblur(a, .035 * (f - 515))
    if s == "allin" and f < 529: a = build(a, s, wd, f, 1 - sm(f, 520, 528), 9, PAPER, reach=.7, spin=4, grow=1.0)
    if s == "cfront": a = born(f, a)
    if s == "cscreen" and f < 608: a = build(a, s, wd, f, 1 - sm(f, 598, 607), 12, (.35, .9, 1), reach=.45, spin=0, grow=.1)
    if s == "cscreen" and f > 610: a = lensview(f, a)
    if s == "who" and f >= 720: a = flap(f, a) if f < 734 else a
    if s == "who" and f >= 733: a = dark(f, a)
    if s == "boss":
        t = f - 738; fire = np.exp(-t / 7); X = aux(D, s, wd, f)[..., 0]; far = 1 - sst(X, .08, .16); a = a * (1 + far[..., None] * (np.float32((1.9, .75, .30)) - 1) * (.45 + .55 * fire)); a = a + (glow(h, w, w / 2, h * .68, h * .30, (1, .36, .07), 1.3) * (1.15 * fire + .20) + (shafts(h, w, (w / 2, h * .68), 5, f, h * .34) * fire)[..., None] * np.float32((1, .45, .12))) * (1 - .82 * np.clip(X * 2.2, 0, 1)[..., None])
        if f > 762: a = zoomblur(a, .10 * (f - 762))
    if s == "temple":
        if 826 <= f < 852: c = marks(D, s, wd, f, w, h)["pen"]; fl = .55 + .45 * np.sin(f * 2.9); a = a + (glow(h, w, *c, 34 * k, (1, .92, .7), 1.2) * 1.5 + glow(h, w, *c, 190 * k, (1, .55, .18), 1.2) * .5) * fl
        if f > 868: a = streak(a, (f - 868) * 90 * k)
    if s == "end":
        if f < 874: a = streak(a, (874 - f) * 80 * k)
        a = embers(a + (np.clip(y / h - .62, 0, 1) ** 1.4 * sm(f, 886, 897))[..., None] * np.float32((1.1, .30, .06)), f, 885, 3, 60, 0, 1, 1.02, (1, .62, .25), .5)
    if s == "card" and f > 980: c = marks(D, s, wd, f, w, h)["btn"]; t = (f - 980) / 10; a = a + glow(h, w, *c, 330 * k, (.10, .55, .36), 1.6) * np.exp(-(f - 981) / 9) * .7; a = embers(a, f, 981, 8, 46, .12, .88, .80, (.75, 1, .80), .62, 40, 4)
    sh = sum(p * np.exp(-(f - q) / 3.2) for q, p in HIT.items() if 0 <= f - q < 14)      # every hit moves the camera
    if sh > .02: a = zoom(a, 1 + .035 * sh, 16 * k * sh * np.sin(f * 2.7), 20 * k * sh * np.cos(f * 3.9), .006 * sh * np.sin(f * 1.9))
    sp = sum(p * np.exp(-(f - q) / 1.8) for q, p in SPLITS.items() if 0 <= f - q < 7); a = rgbsplit(a, sp * k) if sp > .8 else a
    for q, (p, c) in FLASH.items():
        if 0 <= f - q < 6: a = a + np.float32(c) * p * .85 * np.exp(-(f - q) / 1.5)
    ink = wd == "ink"
    if not ink: a = a * (1 - .62 * np.clip(np.hypot((x / w - .5) * 1.05, (y / h - .5) * .95) - .30, 0, 1) ** 1.35 * 2)[..., None]
    if f > 1010: a = a * (1 - .9 * sm(f, 1010, END))
    return np.clip(a, 0, 1) + np.random.default_rng(f).standard_normal((h, w, 1), dtype="f4") * (.011 if not ink else .007)


def run(f):
    cv2.setNumThreads(1)
    try: save(frame(f), f"{OUT}/f_{f:04d}.png")
    except (FileNotFoundError, KeyError) as e:
        if not SKIP: raise
        return f"{f}: {e}"
if __name__ == "__main__":
    D, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True); o = lambda k, d: sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d; SKIP = "--skip" in sys.argv   # --skip: previews have holes
    sp = o("--frames", f"1-{END}"); fs = list(range(*(lambda a, b: (int(a), int(b) + 1))(*sp.split("-")))) if "-" in sp else [int(v) for v in sp.split(",")]
    from multiprocessing import get_context
    with get_context("fork").Pool(int(o("--jobs", os.cpu_count()))) as p: bad = [r for r in p.imap(run, fs, 4) if r]
    print("EDIT_DONE", len(fs) - len(bad), *bad[:40], sep="\n")

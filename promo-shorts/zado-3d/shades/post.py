"""Turns render passes into looks: ink (comic noir) and neon (cyber). Then slices, slots and joins worlds. numpy, scipy, pillow."""
import numpy as np, os, sys
from PIL import Image
from scipy import ndimage as nd
ACC, PAPER, INKC = (np.array(c, "f4") / 255 for c in ((72, 226, 160), (240, 235, 222), (13, 12, 16)))   # Zado's mint, paper, ink


def load(p): return np.asarray(Image.open(p).convert("RGB"), "f4") / 255
def save(a, p): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype("u1")).save(p)
def blur(a, s): return nd.gaussian_filter(a, (s, s, 0) if a.ndim == 3 else s)
sst = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def edges(nrm, paint, k):   # creases from normals, outlines from paint
    e = 0
    for ax in (0, 1):
        d = np.abs(np.roll(nrm, -1, ax) - np.roll(nrm, 1, ax)).sum(-1); q = np.abs(np.roll(paint, -1, ax) - np.roll(paint, 1, ax)).max(-1)
        e = np.maximum(e, np.maximum(sst(d, .32, .62), sst(q, .68, .95)))
    n = max(1, int(round(k))); y, x = np.ogrid[-n:n + 1, -n:n + 1]
    return nd.grey_dilation(e, footprint=x * x + y * y <= n * n + .5)


def dots(tone, cell, ang=.785):   # tone 0..1 -> round screen, returns coverage
    h, w = tone.shape; y, x = np.mgrid[0:h, 0:w].astype("f4"); c, s = np.cos(ang), np.sin(ang)
    u, v = (x * c + y * s) / cell, (-x * s + y * c) / cell; d = np.hypot(u - np.round(u), v - np.round(v)); r = np.sqrt(np.clip(tone, 0, 1)) * .74
    return np.clip((r - d) * cell * .9 + .5, 0, 1)


def wobble(a, f, amp, scale):   # the drawing is redrawn every third frame
    h, w = a.shape[:2]; g = np.random.default_rng(int(f // 3)); y, x = np.mgrid[0:h, 0:w].astype("f4")
    o = [nd.zoom(g.standard_normal((int(h / scale) + 3, int(w / scale) + 3)), scale, order=1)[:h, :w] * amp for _ in (0, 1)]
    return np.stack([nd.map_coordinates(a[..., i], (y + o[0], x + o[1]), order=1, mode="nearest") for i in range(a.shape[-1])], -1)


def ink(base, f, rain=1.0, line=1.0):
    p, l, n = load(base + "paint.png"), load(base + "lit.png"), load(base + "nrm.png"); h, w = l.shape[:2]; k = h / 1920
    al = wobble(np.concatenate([p, l[..., :1], n], -1), f, 1.6 * k, max(6, 34 * k)); p, l, n = al[..., :3], al[..., 3], al[..., 4:]
    shine = (p[..., 0] > .5) & (p[..., 1] < .5); white = ((p[..., 0] > .5) & (p[..., 1] >= .5)); acc = (p[..., 1] > .5) & (p[..., 0] <= .5)
    L = blur(l, 2.2 * k); y, x = np.mgrid[0:h, 0:w].astype("f4")
    g = np.random.default_rng(5); brush = nd.zoom(g.random((int(h / (7 * k)) + 2, int(w / (120 * k)) + 2)), (7 * k, 120 * k), order=1); brush = np.pad(brush, ((0, max(0, h - brush.shape[0])), (0, max(0, w - brush.shape[1]))), "edge")[:h, :w]
    Lb = L + (brush - .5) * .13                                   # dry-brush edge on the shadow
    tone = sst(Lb, .16, .46); cov = np.where(tone > .97, 1, dots(tone, 13 * k)); hard = sst(Lb, .20, .23)
    cover = np.where(acc, np.maximum(dots(sst(Lb, .12, .30), 12 * k), hard), np.where(white, cov, 0)); cover = np.where(shine, 1, cover)
    col = np.where(acc[..., None], ACC, PAPER); out = INKC + (col - INKC) * cover[..., None]
    hi = dots(sst(L, .62, .95) * .55, 12 * k) * acc; out = out + (PAPER - out) * hi[..., None]                       # paper dots on the lit side
    e = edges(n, p, 2.6 * k * line); dark = blur(out.mean(-1), 9 * k); lc = np.where((dark < .40)[..., None], PAPER, INKC); out = out + (lc - out) * e[..., None]
    if rain: out = np.maximum(out, rainfall(h, w, f, k)[..., None] * PAPER * rain)
    return out + (np.random.default_rng(f // 2).standard_normal((h, w, 1)) * .012)


def rainfall(h, w, f, k):
    from PIL import ImageDraw
    im = Image.new("L", (w, h)); d = ImageDraw.Draw(im); g = np.random.default_rng(9)
    for i in range(64):
        x, y0, L, sp = g.random() * w * 1.3, g.random() * h * 1.3, (70 + 230 * g.random()) * k, (75 + 50 * g.random()) * k; y = (y0 + f * sp) % (h * 1.35) - L
        d.line((x - y * .22, y, x - (y + L) * .22, y + L), fill=255, width=max(1, int(round((1.5 + 2 * g.random()) * k))))
    return np.asarray(im, "f4") / 255


def neon(base, f):
    a, p, n = load(base + "rgb.png"), load(base + "paint.png"), load(base + "nrm.png"); h, w = a.shape[:2]; k = h / 1920
    e = edges(n, p, 1.2 * k); acc = nd.grey_dilation((p[..., 1] > .5) * (p[..., 0] < .5) * 1., size=(5, 5)); e *= (np.abs(n - .5).sum(-1) > .02) | (e > .5)
    col = np.where(acc[..., None] > .5, np.array((.30, 1, .62), "f4"), np.array((.55, .95, 1), "f4")); glow = e[..., None] * col
    lum = np.maximum(a - .55, 0) + glow * .8; y = np.arange(h)[:, None, None]
    out = a + glow * .85 + blur(lum, 5 * k) * .9 + blur(lum, 22 * k) * .9 + blur(lum, 70 * k) * .5
    out *= .93 + .07 * np.sin(y / k * 1.05 + f * .6); d = int(round(2 * k))
    if d: out[..., 0], out[..., 2] = np.roll(out[..., 0], d, 1), np.roll(out[..., 2], -d, 1)
    return 1 - np.exp(-out * 1.25)


def world(d, shot, w, f, **k):
    b = f"{d}/{shot}_{w}_{f:04d}_"
    return ink(b, f, **k) if w == "ink" else neon(b, f) if w == "cyber" else load(b + "rgb.png")


if __name__ == "__main__":   # post.py DIR OUT : style every frame found, for review
    d, o = sys.argv[1:3]; os.makedirs(o, exist_ok=True)
    for n in sorted(x for x in os.listdir(d) if x.endswith("_rgb.png")):
        s, w, f, _ = n.rsplit("_", 3); save(world(d, s, w, int(f)), f"{o}/{s}_{w}_{f}.png")

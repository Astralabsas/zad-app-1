"""Zado's drawn face, one picture per expression, projected on the 3D body: python3 face.py -> art/face_*.png"""
from PIL import Image, ImageDraw, ImageChops
import os
N, K = 1024, 2; S = N * K; HERE = os.path.dirname(os.path.abspath(__file__)); INK = (18, 52, 48, 255)
P = lambda *q: [(x * K, y * K) for x, y in q]
def line(d, pts, w, c=INK):   # tapered brush stroke through a quadratic curve
    (a, b), (p, q), (e, f) = pts
    for i in range(241):
        t = i / 240; x = (1 - t) ** 2 * a + 2 * t * (1 - t) * p + t * t * e; y = (1 - t) ** 2 * b + 2 * t * (1 - t) * q + t * t * f; r = w * K * (.3 + .7 * (4 * t * (1 - t)) ** .5) / 2; d.ellipse((x * K - r, y * K - r, x * K + r, y * K + r), fill=c)
def eye(im, s, lid, look=0, tiny=1.0):
    """s -1 left / +1 right as seen; lid: how far the angry lid cuts in"""
    cx, cy, rx, ry = 512 + s * 178, 400, 70, 88; m = Image.new("L", (S, S), 0); d = ImageDraw.Draw(m); d.ellipse([v * K for v in (cx - rx, cy - ry, cx + rx, cy + ry)], fill=255)
    inner, outer = (cx - s * 100, cy - ry + lid + 44), (cx + s * 100, cy - ry + lid - 34); d.polygon(P(inner, outer, (outer[0], 200), (inner[0], 200)), fill=0)
    e = Image.new("RGBA", (S, S), (250, 255, 253, 255)); d = ImageDraw.Draw(e); ix, iy = cx - s * 10 + look, cy + 8
    C = lambda x, y, a, b, c: d.ellipse([v * K for v in (x - a, y - b, x + a, y + b)], fill=c)
    d.polygon(P(inner, outer, (outer[0], outer[1] + 24), (inner[0], inner[1] + 24)), fill=(178, 214, 208, 255))
    a, b = 47 * tiny, 62 * tiny; C(ix, iy, a, b, INK); C(ix, iy, a * .86, b * .88, (16, 92, 74, 255)); C(ix, iy + b * .34, a * .68, b * .48, (52, 178, 136, 255)); C(ix, iy + b * .55, a * .42, b * .24, (142, 240, 200, 255)); C(ix, iy - 2, a * .42, b * .46, (8, 34, 32, 255)); C(ix - 17 * tiny, iy - 20 * tiny, 14 * tiny, 17 * tiny, (255,) * 4); C(ix + 17 * tiny, iy + 24 * tiny, 7 * tiny, 8 * tiny, (255,) * 4)
    im.paste(e, (0, 0), m); d = ImageDraw.Draw(im)
    ex = lambda p, q, t: (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t); line(d, (ex(inner, outer, .1), (cx, cy - ry + lid - 2), ex(inner, outer, .98)), 20); line(d, ((cx - s * 48, cy + ry * .78), (cx, cy + ry * 1.1), (cx + s * 54, cy + ry * .66)), 7)
def brow(im, s, drop=0): line(ImageDraw.Draw(im), ((512 + s * 58, 342 + drop), (512 + s * 150, 306 + drop), (512 + s * 262, 226 + drop)), 25)
def shut(im, s):
    d = ImageDraw.Draw(im); line(d, ((512 + s * 96, 440), (512 + s * 180, 402), (512 + s * 262, 372)), 20); line(d, ((512 + s * 112, 452), (512 + s * 190, 446), (512 + s * 250, 420)), 9)
def cheeks(im):
    lay = Image.new("RGBA", im.size); d = ImageDraw.Draw(lay)
    for s in (-1, 1):
        x = 512 + s * 300; d.ellipse([v * K for v in (x - 58, 502, x + 58, 556)], fill=(255, 150, 140, 205))
        for i in range(3): d.line(P((x - 24 + i * 24, 516), (x - 36 + i * 24, 542)), fill=(236, 96, 92, 255), width=6 * K)
    im.alpha_composite(lay)
def mouth(im, kind):
    d = ImageDraw.Draw(im); box = lambda q: d.polygon(P(*q), fill=INK)
    if kind == "grit":
        a = [(414, 578), (470, 560), (556, 552), (612, 560), (606, 606), (548, 622), (470, 628), (424, 618)]; box([(512 + (x - 512) * 1.1, 590 + (y - 590) * 1.28) for x, y in a]); d.polygon(P(*a), fill=(252, 255, 254, 255)); d.line(P((418, 598), (512, 592), (609, 582)), fill=INK, width=5 * K)
        for x in (452, 492, 532, 572): d.line(P((x, 556), (x - 2, 624)), fill=INK, width=4 * K)
    if kind == "shout":
        m = Image.new("L", (S, S), 0); q = ImageDraw.Draw(m); shape = P((408, 556), (460, 540), (566, 540), (618, 556), (606, 660), (560, 724), (512, 738), (464, 724), (418, 660)); q.polygon(shape, fill=255); e = Image.new("RGBA", (S, S), (92, 22, 34, 255)); q = ImageDraw.Draw(e); q.ellipse([v * K for v in (440, 668, 584, 790)], fill=(238, 112, 112, 255)); q.polygon(P((400, 530), (626, 530), (610, 576), (512, 584), (414, 576)), fill=(252, 255, 254, 255)); im.paste(e, (0, 0), m); d.line(shape + shape[:2], fill=INK, width=13 * K, joint="curve")
    if kind == "smile":
        m = Image.new("L", (S, S), 0); q = ImageDraw.Draw(m); q.chord([v * K for v in (412, 452, 612, 676)], 8, 172, fill=255); e = Image.new("RGBA", (S, S), (92, 22, 34, 255)); q = ImageDraw.Draw(e); q.ellipse([v * K for v in (446, 620, 578, 730)], fill=(238, 112, 112, 255)); im.paste(e, (0, 0), m); d.arc([v * K for v in (412, 452, 612, 676)], 8, 172, fill=INK, width=12 * K); line(d, ((408, 580), (512, 584), (616, 580)), 14)
    if kind == "set": line(d, ((440, 602), (512, 578), (588, 594)), 15)
def happy(im, s):   # a closed smiling eye
    line(ImageDraw.Draw(im), ((512 + s * 178 - 74, 428), (512 + s * 178, 318), (512 + s * 178 + 74, 428)), 24)
FACES = {"grit": (34, 1, "grit", 0), "set": (30, 1, "set", 0), "shout": (22, .92, "shout", -8), "blink": (None, 1, "grit", 18), "smile": ("happy", 1, "smile", 0)}
if __name__ == "__main__":
    for n, (lid, tiny, m, drop) in FACES.items():
        im = Image.new("RGBA", (S, S), (150, 228, 200, 0)); cheeks(im)
        for s in (-1, 1):
            if lid == "happy": happy(im, s); line(ImageDraw.Draw(im), ((512 + s * 110, 268), (512 + s * 180, 236), (512 + s * 246, 262)), 16); continue
            shut(im, s) if lid is None else eye(im, s, lid, 6, tiny); brow(im, s, drop)
        mouth(im, m); im.resize((N, N), Image.LANCZOS).save(f"{HERE}/art/face_{n}.png")
    im = Image.new("RGBA", (360, 512), (238, 240, 232, 255)); d = ImageDraw.Draw(im); g = (92, 104, 118, 255); d.rectangle((30, 30, 190, 62), fill=g); d.rectangle((250, 30, 330, 100), outline=g, width=8)   # a household bill
    for i in range(7): d.rectangle((30, 130 + i * 34, 210 - i % 3 * 28, 140 + i * 34), fill=(150, 160, 170, 255)); d.rectangle((270, 130 + i * 34, 330, 140 + i * 34), fill=(150, 160, 170, 255))
    d.rectangle((30, 384, 330, 426), fill=(214, 74, 58, 255))
    for i, w in enumerate((6, 3, 9, 4, 3, 8, 5, 3, 7, 4, 9, 3, 5)): d.rectangle((34 + i * 23, 446, 34 + i * 23 + w, 490), fill=g)
    im.save(f"{HERE}/art/bill.png")

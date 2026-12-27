"""Run once on a laptop: Arabic outlines -> glyphs.json, code grid and HUD wall -> png. Needs uharfbuzz, fonttools, skia-pathops, pillow."""
import json, os, random, math
import uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.varLib.instancer import instantiateVariableFont, OverlapMode
from PIL import Image, ImageDraw, ImageFont
H = os.path.dirname(os.path.abspath(__file__)); FONT = H + "/../fonts/cairo.ttf"
TEXTS = ["بدلة وحدة", "أربع عوالم", "تِك", "تاك", "كل", "شي", "محسوب", "من أنا؟", "مدبّر", "البيت", "النظارة ما تنشال", "زاد", "فاتورة", "مدفوعة"] + ["".join("٠١٢٣٤٥٦٧٨٩"[int(c)] for c in str(n)) for n in range(1, 31)]
W = 900
tt = instantiateVariableFont(TTFont(FONT), {"wght": W, "slnt": 0}, overlap=OverlapMode.REMOVE); gs = tt.getGlyphSet(); order = tt.getGlyphOrder(); U = tt["head"].unitsPerEm
face = hb.Face(open(FONT, "rb").read())


def contours(g, dx, dy):
    pen = DecomposingRecordingPen(gs); gs[g].draw(pen); out, cur, p = [], [], None
    for op, a in pen.value:
        if op == "moveTo": cur = [a[0]]; p = a[0]
        elif op == "lineTo": cur.append(a[0]); p = a[0]
        elif op == "qCurveTo":
            pts = list(a)
            for i in range(len(pts) - 1):
                c = pts[i]; e = pts[i + 1] if i == len(pts) - 2 else ((c[0] + pts[i + 1][0]) / 2, (c[1] + pts[i + 1][1]) / 2)
                for t in (.2, .4, .6, .8, 1): cur.append(tuple((1 - t) ** 2 * p[k] + 2 * t * (1 - t) * c[k] + t * t * e[k] for k in (0, 1)))
                p = e
        elif op in ("closePath", "endPath"):
            if len(cur) > 1 and math.dist(cur[0], cur[-1]) < 1: cur.pop()
            out.append([[round((x + dx) / U, 4), round((y + dy) / U, 4)] for x, y in cur])
    return out


res = {}
for t in TEXTS:
    f = hb.Font(face); f.set_variations({"wght": W}); b = hb.Buffer(); b.add_str(t); b.guess_segment_properties(); hb.shape(f, b)
    x, gl = 0, []
    for i, p in zip(b.glyph_infos, b.glyph_positions):
        c = contours(order[i.codepoint], x + p.x_offset, p.y_offset)
        if c: gl.append({"cl": i.cluster, "c": c})
        x += p.x_advance
    res[t] = {"w": x / U, "g": gl}
json.dump(res, open(H + "/glyphs.json", "w"), ensure_ascii=False, separators=(",", ":"))

random.seed(4)
mono = lambda s: ImageFont.truetype(next(p for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf",) if os.path.exists(p)), s) if os.path.exists("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf") else ImageFont.load_default(s)
im = Image.new("L", (2048, 1024), 0); d = ImageDraw.Draw(im); n = 64
for j in range(1024 // 40):
    for i in range(n): d.text((i * 32 + 5, j * 40 + 1), random.choice("0123456789ABCDEFKMQTVXYZ{}[]<>/$#%&*+="), font=mono(32), fill=random.choice((130, 190, 255)))
im.save(H + "/code.png")
im = Image.new("RGB", (2048, 2048), (2, 8, 11)); d = ImageDraw.Draw(im); C = (70, 200, 225); D = (24, 84, 100)
for j in range(8):
    for i in range(6):
        x, y, w, h = i * 341 + 10, j * 256 + 10, 321, 236
        d.rectangle((x, y, x + w, y + h), fill=(4, 18, 24), outline=D, width=3); k = random.choice("rbgmct")
        if k == "r":
            for r in (95, 70, 45, 16): d.ellipse((x + 160 - r, y + 118 - r, x + 160 + r, y + 118 + r), outline=C if r in (95, 16) else D, width=3)
            a = random.uniform(0, 6.28); d.line((x + 160, y + 118, x + 160 + 95 * math.cos(a), y + 118 + 95 * math.sin(a)), fill=C, width=4)
        elif k == "b":
            for q in range(14): v = random.randint(15, 170); d.rectangle((x + 20 + q * 21, y + 215 - v, x + 34 + q * 21, y + 215), fill=C if q % 4 else (255, 160, 60))
        elif k == "g":
            pts = [(x + 15 + q * 12, y + 118 + 60 * math.sin(q * .5) * random.uniform(.3, 1)) for q in range(25)]; d.line(pts, fill=C, width=4)
        elif k == "m":
            for q in range(1, 8): d.line((x + q * 40, y, x + q * 40 - 30, y + h), fill=D, width=2); d.line((x, y + q * 29, x + w, y + q * 29 + 12), fill=D, width=2)
            d.ellipse((x + 190, y + 90, x + 214, y + 114), fill=(255, 160, 60))
        else:
            for q in range(8): d.text((x + 16, y + 14 + q * 26), "".join(random.choice("0123456789ABCDEF ./") for _ in range(17)), font=mono(24), fill=C if q % 3 else (90, 230, 170))
im.save(H + "/hud.png")
print({k: (round(v["w"], 2), len(v["g"])) for k, v in list(res.items())[:14]})

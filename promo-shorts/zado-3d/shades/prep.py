"""Run once on a laptop: Arabic outlines (Lalezar, SIL OFL) -> glyphs.json, code grid -> png. Needs uharfbuzz, fonttools, skia-pathops, pillow. art.py draws the other textures."""
import json, os, random, math
import uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib.removeOverlaps import removeOverlaps
from PIL import Image, ImageDraw, ImageFont
H = os.path.dirname(os.path.abspath(__file__)); FONT = H + "/../fonts/lalezar.ttf"
TEXTS = ["بدلة وحدة", "أربع عوالم", "تِك", "تاك", "كل", "شي", "محسوب", "من أنا؟", "مدبّر", "البيت", "النظارة ما تنشال", "زاد", "البيت الذكي", "أول وكيل ذكي لبيتك", "حمّل تطبيق زاد"] + ["".join("٠١٢٣٤٥٦٧٨٩"[int(c)] for c in str(n)) for n in range(1, 31)]
tt = TTFont(FONT); removeOverlaps(tt); gs = tt.getGlyphSet(); order = tt.getGlyphOrder(); U = tt["head"].unitsPerEm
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
    f = hb.Font(face); b = hb.Buffer(); b.add_str(t); b.guess_segment_properties(); b.direction = "ltr" if t[0] in "٠١٢٣٤٥٦٧٨٩" else "rtl"; hb.shape(f, b)   # digits read left to right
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
print({k: (round(v["w"], 2), len(v["g"])) for k, v in list(res.items())[:14]})

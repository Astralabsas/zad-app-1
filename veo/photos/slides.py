"""Info carousels: python slides.py NAME PHOTO_DIR OUT_DIR. Photo of Zado full frame, words on cut paper. 1080x1350."""
import json, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps
here = os.path.dirname(os.path.abspath(__file__))
FONT = here + "/../ep4/project/public/f/alex.ttf"
W, H = 1080, 1350
C = {"lime": "#d9e58a", "red": "#c62f22", "cream": "#f7f1e1", "green": "#0f5c3a", "ink": "#12352a", "white": "#ffffff"}

def font(size, weight=800):
    f = ImageFont.truetype(FONT, size, layout_engine=ImageFont.Layout.RAQM)
    f.set_variation_by_axes([weight])
    return f

def wrap(text, f, width):
    out = []
    for part in text.split("\n"):
        line = ""
        for w in part.split():
            t = (line + " " + w).strip()
            if f.getlength(t, direction="rtl") > width and line:
                out.append(line); line = w
            else:
                line = t
        out.append(line)
    return out

def card(img, text, y, size, bg="cream", fg="ink", rot=0, weight=800, maxw=900, seed=1):
    """Paper card whose bottom edge sits on y; returns its top. The big line shrinks to stay on one row."""
    f = font(size, weight)
    while size >= 64 and f.getlength(text, direction="rtl") > maxw - 90:
        size -= 2; f = font(size, weight)
    rows = wrap(text, f, maxw - 90)
    lh = int(size * 1.32)
    w = int(max(f.getlength(r, direction="rtl") for r in rows)) + 100
    h = lh * len(rows) + 44
    assert w <= W - 60, (text, w)
    pad = 60
    im = Image.new("RGBA", (w + 2 * pad, h + 2 * pad))
    rnd = random.Random(seed)
    j = lambda: rnd.randint(-7, 7)
    d = ImageDraw.Draw(im)
    d.polygon([(pad + j(), pad + j()), (pad + w // 2, pad + j()), (pad + w + j(), pad + j()),
               (pad + w + j(), pad + h + j()), (pad + w // 2, pad + h + j()), (pad + j(), pad + h + j())], fill=C[bg])
    for i, r in enumerate(rows):
        d.text((pad + w / 2, pad + 22 + lh * (i + .5)), r, font=f, fill=C[fg], anchor="mm", direction="rtl")
    im = im.rotate(rot, Image.BICUBIC, expand=True)
    x0, y0 = (W - im.width) // 2, int(y + pad - im.height)
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0)); sh.putalpha(im.getchannel("A").filter(ImageFilter.GaussianBlur(12)).point(lambda a: int(a * .45)))
    img.alpha_composite(sh, (max(0, x0 + 4), max(0, y0 + 14)))
    img.alpha_composite(im, (max(0, x0), max(0, y0)))
    return y - h

def slide(s, photos, i, n):
    if s.get("tall"):  # 9:16 for TikTok: words sit in the empty space above the head, clear of the app's buttons
        im = ImageOps.fit(Image.open(f"{photos}/{s['photo']}.jpg").convert("RGB"), (W, 1920), Image.LANCZOS).convert("RGBA")
        hs = []
        for k, c in enumerate(s["cards"]):
            probe = Image.new("RGBA", (W, 1920)); hs.append(900 - card(probe, c[0], 900, *c[1:4]))
        y = s.get("top", 190)
        for k, c in enumerate(s["cards"]):
            y += hs[k] - 6
            card(im, c[0], y, *c[1:4], rot=(1.6, -1.4, 1.1)[(i + k) % 3], seed=i * 7 + k)
        return im.convert("RGB")
    im = Image.open(f"{photos}/{s['photo']}.png").convert("RGB")
    im = ImageOps.fit(im, (W, H), Image.LANCZOS, centering=tuple(s.get("at", (.5, .5)))).convert("RGBA")
    y = s.get("y", 1255)
    for k, c in reversed(list(enumerate(s["cards"]))):
        y = 6 + card(im, c[0], y, *c[1:4], rot=(1.6, -1.4, 1.1)[(i + k) % 3], seed=i * 7 + k)
    if n > 2 and i:
        d = ImageDraw.Draw(im); d.ellipse((W - 150, 50, W - 60, 140), fill=C["red"])
        d.text((W - 105, 95), str(i), font=font(52), fill="white", anchor="mm")
    return im.convert("RGB")

if __name__ == "__main__":
    name, photos, out = sys.argv[1:4]
    S = json.load(open(here + "/slides.json"))[name]
    os.makedirs(out, exist_ok=True)
    for i, s in enumerate(S):
        slide(s, photos, i, len(S)).save(f"{out}/{i + 1}.jpg", quality=93)
    print(name, len(S))

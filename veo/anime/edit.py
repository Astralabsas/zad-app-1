"""Cuts the anime short: python3 edit.py ART_DIR SOUND.wav OUT.mp4 [--sheet]. ART_DIR holds ID.mp4 (moving) or ID.png (still)."""
import json, os, subprocess, sys
from multiprocessing import get_context
import cv2, numpy as np, imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont, features
assert features.check("raqm"), "Arabic shaping needs raqm"
here = os.path.dirname(os.path.abspath(__file__)); tl = json.load(open(here + "/" + os.environ.get("TL", "timeline.json")))
W, H, FPS = 1080, 1920, tl["fps"]; ART = sys.argv[1]; FF = imageio_ffmpeg.get_ffmpeg_exe(); cv2.setNumThreads(1)
MINT, INK, GOLD = (166, 245, 217), (12, 16, 28), (255, 214, 120)
# camera per shot: zoom from, to, focus x, y, drift in degrees, shake
CAM = {"clash": (1.04, 1.16, .5, .6, 0, 9), "home": (1.12, 1.03, .5, .5, .8, 3), "chains": (1.03, 1.16, .5, .3, -1, 5), "leap": (1.02, 1.3, .5, .45, 2, 8),
       "slam": (1.2, 1.04, .5, .5, -1.5, 26), "orb": (1.03, 1.2, .5, .45, 1, 3), "down": (1.18, 1.04, .5, .65, 0, 16), "girl": (1.03, 1.13, .5, .4, 0, 0),
       "rise": (1.04, 1.24, .5, .42, 0, 2), "ring": (1.24, 1.03, .5, .5, 0, 9), "blast": (1.05, 1.2, .5, .5, -2, 24), "fall": (1.22, 1.04, .5, .45, 2, 20), "dawn": (1.1, 1.02, .5, .55, 0, 0)}
CAM |= {k: tuple(v) for k, v in tl.get("cam", {}).items()}
IMPACT = {"slam": "invert", "down": "mono", "ring": "mint", "blast": "invert", "fall": "mono"}
LINES = {"leap": (.5, .45), "blast": (.5, .5), "rise": (.5, .42), "slam": (.5, .5)}
RAIN = {"clash", "chains", "leap", "slam", "orb", "down", "rise"}


def font(size, wght=900):
    f = ImageFont.truetype(here + "/cairo.ttf", size, layout_engine=ImageFont.Layout.RAQM); f.set_variation_by_axes([wght] if len(f.get_variation_axes()) == 1 else [wght, 0]); return f


def text(rows):
    """rows of (text, size, colour) -> premultiplied RGBA picture, thick ink outline and soft shadow"""
    im = Image.new("RGBA", (W, sum(int(s * 1.45) for _, s, _ in rows) + 80), (0, 0, 0, 0)); d = ImageDraw.Draw(im); y = 40
    for t, s, c in rows:
        f = font(s)
        while d.textlength(t, font=f, direction="rtl") > W - 170: s -= 3; f = font(s)
        d.text((W / 2, y), t, font=f, fill=c, anchor="ma", direction="rtl", language="ar", stroke_width=max(s // 11, 4), stroke_fill=INK); y += int(s * 1.45)
    a = np.asarray(im).astype(np.float32) / 255; sh = cv2.GaussianBlur(a[..., 3], (0, 0), 9)[..., None] * .55
    al = a[..., 3:] + sh * (1 - a[..., 3:]); return np.dstack([a[..., :3] * a[..., 3:] + np.array(INK) / 255 * sh * (1 - a[..., 3:]), al]).astype(np.float32)


def put(f, t, cy, k=1.0, op=1.0):
    if k != 1.0: t = cv2.warpAffine(t, np.float32([[k, 0, W * (1 - k) / 2], [0, k, t.shape[0] * (1 - k) / 2]]), (W, t.shape[0]))
    y = int(cy - t.shape[0] / 2); s = f[y:y + t.shape[0]]; s[:] = s * (1 - t[..., 3:] * op) + t[..., :3] * op


def frames_of(n):
    p = f"{ART}/{n}.mp4"
    if os.path.exists(p):
        c = cv2.VideoCapture(p); o = []
        while True:
            ok, f = c.read()
            if not ok: break
            o.append(cv2.cvtColor(f, cv2.COLOR_BGR2RGB))
        assert len(o) > 8, p; return o
    f = cv2.imread(f"{ART}/{n}.png"); assert f is not None, f"no art for {n}"; return [cv2.cvtColor(f, cv2.COLOR_BGR2RGB)]


def cover(f):
    k = max(W / f.shape[1], H / f.shape[0]); f = cv2.resize(f, None, fx=k, fy=k, interpolation=cv2.INTER_LANCZOS4); y, x = (f.shape[0] - H) // 2, (f.shape[1] - W) // 2
    f = f[y:y + H, x:x + W].astype(np.float32); return np.clip(f + .55 * (f - cv2.GaussianBlur(f, (0, 0), 2.2)), 0, 255) / 255


def speed(f, i, cx, cy, op):
    """radial ink lines, redrawn every second frame"""
    r = np.random.default_rng(i // 2); m = np.zeros((H, W), np.uint8); c = np.array([cx * W, cy * H])
    for a in r.uniform(0, 2 * np.pi, 90):
        v, p = np.array([np.cos(a), np.sin(a)]), r.uniform(560, 900); q = np.array([-v[1], v[0]]) * r.uniform(3, 13)
        cv2.fillPoly(m, [np.int32([c + v * p, c + v * 1700 + q, c + v * 1700 - q])], 255, cv2.LINE_AA)
    f[:] = f + (1 - f) * (m[..., None] / 255 * op)


def rain(f, i):
    r = np.random.default_rng(900 + i); m = np.zeros((H, W), np.uint8)
    for x, y, l in zip(r.uniform(-100, W, 75), r.uniform(-200, H, 75), r.uniform(50, 190, 75)): cv2.line(m, (int(x), int(y)), (int(x + l * .22), int(y + l)), int(r.integers(50, 130)), 2, cv2.LINE_AA)
    f[:] = f + (1 - f) * (m[..., None] / 255 * .6)


def shot(k):
    n, a, b = tl["shots"][k]; src = frames_of(n); cached = {}; z0, z1, fx, fy, rot, shk = CAM[n]; N0, N1 = round(a * FPS), round(b * FPS); L = N1 - N0
    voice = json.load(open(os.path.splitext(sys.argv[2])[0] + ".json")); caps = [(voice[c][0], voice[c][1], text(r)) for c, r in CAPS.items()]
    extra = [(s, e, text(r), y) for s, e, r, y in CARDS]; logo = None
    out = f"{sys.argv[3]}.{k:02d}.mp4"
    pick, tiles = {1, L // 3, 2 * L // 3, L - 2}, []
    p = None if SHEET else subprocess.Popen([FF, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-crf", "17", "-preset", "fast", "-pix_fmt", "yuv420p", "-threads", "1", out], stdin=subprocess.PIPE)
    for i in sorted(pick) if SHEET else range(L):
        t = (N0 + i) / FPS; u = i / max(L - 1, 1); two = i - i % 2                                      # drawings on twos, camera on ones
        j = min(int(two * len(src) / L) if len(src) < L else two + max(0, tl.get("in", {}).get(n, 0)), len(src) - 1)
        if j not in cached: cached = {j: cover(src[j])}
        e = 1 - (1 - u) ** 2.2; z = z0 + (z1 - z0) * e; dec = shk * np.exp(-i / 7); r = np.random.default_rng(77 * k + i)
        dx, dy = r.uniform(-1, 1, 2) * dec; M = cv2.getRotationMatrix2D((fx * W, fy * H), rot * (e - .5), z + abs(rot) * .012 + dec / 500); M[:, 2] += dx, dy
        f = cv2.warpAffine(cached[j], M, (W, H), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
        if n in RAIN: rain(f, N0 + i)
        if n in LINES: speed(f, i, *LINES[n], .75 if n != "rise" else .75 * u)
        g = f.mean(2, keepdims=True)
        f += np.clip(cv2.GaussianBlur(cv2.resize(np.clip(f - .72, 0, 1), (W // 4, H // 4)), (0, 0), 9), 0, 1).repeat(4, 0).repeat(4, 1) * .8   # bloom
        if n in IMPACT and i < 3:
            m = (g > .42).astype(np.float32); m = {"invert": 1 - m, "mono": m, "mint": m}[IMPACT[n]]; f[:] = m * (np.array(MINT) / 255 if IMPACT[n] == "mint" else 1); speed(f, 40 + i, fx, fy, 1)
        elif i < 4 and k: f += (1 - f) * (.75 * (1 - i / 4))
        if n == "fall" and u > .72: f += (1 - f) * ((u - .72) / .28) ** 1.5
        if n == "dawn" and i < 20: f += (1 - f) * (1 - i / 20) ** 1.3
        f *= VIG
        f = np.clip(f, 0, 1).astype(np.float32)
        pop = lambda s: 1 + .28 * np.exp(-max(t - s, 0) * 13) * (1 if t >= s else 0)
        for s, e2, im in caps:
            if s - .05 <= t < max(e2 + .25, s + 1): put(f, im, 1420, pop(s))
        for s, e2, im, y in extra:
            if s <= t < e2: put(f, im, y, pop(s), min((t - s) / .08 + .3, 1))
        if n == "dawn" and t > LOGO[0]:
            if logo is None:
                q = Image.open(here + "/logo.png").convert("RGBA"); q = q.crop((407, 439, 1033, 1215)); q.thumbnail((560, 560), Image.LANCZOS); c = Image.new("RGBA", (W, 600)); c.paste(q, ((W - q.width) // 2, (600 - q.height) // 2)); logo = np.asarray(c).astype(np.float32) / 255; logo = np.dstack([logo[..., :3] * logo[..., 3:], logo[..., 3:]])
            put(f, logo, LOGO[1], pop(LOGO[0]), min((t - LOGO[0]) / .3, 1))
        if SHEET: tiles.append(cv2.resize(np.clip(f, 0, 1), (270, 480), interpolation=cv2.INTER_AREA)); continue
        p.stdin.write((np.clip(f, 0, 1) * 255 + GRAIN[i % 6]).clip(0, 255).astype(np.uint8).tobytes())
    if SHEET: return np.hstack(tiles)
    p.stdin.close(); assert p.wait() == 0; return out


yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); VIG = (1 - .48 * (((xx - W / 2) / W) ** 2 + ((yy - H / 2) / H) ** 2))[..., None]
GRAIN = np.random.default_rng(5).normal(0, 1.6, (6, H, W, 1)).astype(np.float32); SHEET = "--sheet" in sys.argv
WHITE = (255, 255, 255)
CAPS = {"mom": [("الفواتير... مين يلحق عليها؟", 74, WHITE)], "rosette": [("أنا أعرف كل شي.", 84, (225, 228, 240))], "girl": [("زادو... نحتاجك.", 80, GOLD)],
        "zado1": [("إنتوا تتكلمون...", 84, MINT)], "zado2": [("وأنا أدبّر البيت!", 112, MINT)]}
CARDS = [(0.0, 2.0, [("أذكى ٣ في العالم", 118, WHITE), ("مين فيهم يدبّر بيتك؟", 92, MINT)], 330), (31.0, 35, [("تدبير ذكي لبيت هادئ", 88, WHITE)], 560)]
LOGO = tuple(tl.get("logo", (30.5, 330)))
if "cards" in tl:   # a part with its own timeline brings its own words and effects
    C = {"white": WHITE, "mint": MINT, "grey": (225, 228, 240)}; CARDS = [(a, b, [(t, z, C[c]) for t, z, c in rows], y) for a, b, rows, y in tl["cards"]]
    CAPS = {k: v for k, v in (CAPS | {k: [(t, z, C[c])] for k, (t, z, c) in tl["caps"].items()}).items() if k in dict(tl["voice"])}
    IMPACT |= tl["impact"]; LINES |= {k: tuple(v) for k, v in tl["lines"].items()}; RAIN |= set(tl["rain"])

if __name__ == "__main__":
    with get_context("fork").Pool(4) as pool: parts = pool.map(shot, range(len(tl["shots"])), 1)
    if SHEET:
        parts += [np.zeros_like(parts[0])] * (len(parts) % 2); s = np.vstack([np.hstack(parts[i:i + 2]) for i in range(0, len(parts), 2)])
        cv2.imwrite(sys.argv[3], cv2.cvtColor((s * 255).astype(np.uint8), cv2.COLOR_RGB2BGR)); raise SystemExit
    out = sys.argv[3]; open(out + ".txt", "w").write("".join(f"file '{os.path.abspath(p)}'\n" for p in parts))
    subprocess.run([FF, "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", out + ".txt", "-i", sys.argv[2], "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-af", "loudnorm=I=-14:TP=-1.2:LRA=11", "-ar", "48000", "-shortest", "-movflags", "+faststart", out], check=True)
    for p in parts + [out + ".txt"]: os.remove(p)

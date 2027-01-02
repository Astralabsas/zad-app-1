"""Cut a finished drawing into layers that code can move: who is in front, how far everything is, and what is hidden behind.

Free models, all run on this machine's processor (Apache-2.0: anime-seg, Depth-Anything-V2-Small, LaMa; BSD-3: Real-ESRGAN animevideov3).
Put them in one folder (NN) as seg.onnx, depth.onnx, lama.onnx and animevideov3.pth.
"""
import os
import cv2, numpy as np, onnxruntime as ort, torch
from sharpen import Net

NN = os.environ.get("NN", "nn")
_s = {}


def _run(name, **feed):
    if name not in _s:
        o = ort.SessionOptions(); o.log_severity_level = 3
        _s[name] = ort.InferenceSession(f"{NN}/{name}.onnx", o)
    return _s[name].run(None, feed)[0]


def read(p):
    return cv2.cvtColor(cv2.imread(p), cv2.COLOR_BGR2RGB).astype(np.float32) / 255


def save(p, im):
    im = (np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)
    cv2.imwrite(p, im if im.ndim == 2 else cv2.cvtColor(im, cv2.COLOR_RGB2BGR))


def up4(im):
    """Four times larger, with the ink lines redrawn sharp."""
    net = Net().eval(); net.load_state_dict(torch.load(f"{NN}/animevideov3.pth", map_location="cpu", weights_only=True)["params"])
    with torch.inference_mode():
        return net(torch.from_numpy(im).permute(2, 0, 1)[None]).clamp(0, 1)[0].permute(1, 2, 0).numpy()


def people(im):
    """0-1 mask of the drawn characters."""
    h, w = im.shape[:2]; k = 1024 / max(h, w); nh, nw = round(h * k), round(w * k)
    box = np.zeros((1024, 1024, 3), np.float32); y, x = (1024 - nh) // 2, (1024 - nw) // 2
    box[y:y + nh, x:x + nw] = cv2.resize(im, (nw, nh), interpolation=cv2.INTER_AREA)
    m = _run("seg", img=box.transpose(2, 0, 1)[None])[0, 0]
    return cv2.resize(m[y:y + nh, x:x + nw], (w, h), interpolation=cv2.INTER_CUBIC).clip(0, 1)


def near(im):
    """0-1 map, 1 = nearest to the camera."""
    h, w = im.shape[:2]; k = 770 / max(h, w); nh, nw = round(h * k / 14) * 14, round(w * k / 14) * 14
    x = (cv2.resize(im, (nw, nh), interpolation=cv2.INTER_AREA) - [.485, .456, .406]) / [.229, .224, .225]
    d = _run("depth", pixel_values=x.transpose(2, 0, 1)[None].astype(np.float32))[0]
    d = cv2.resize(d, (w, h), interpolation=cv2.INTER_CUBIC)
    return (d - d.min()) / (d.max() - d.min())


def fill(im, hole):
    """Paint what is hidden under `hole` (bool). Works at 512 px, so the filled part is soft: fine behind something that moves a little."""
    h, w = im.shape[:2]
    m = (cv2.resize(hole.astype(np.float32), (512, 512), interpolation=cv2.INTER_AREA) > 0).astype(np.float32)
    x = cv2.resize(im, (512, 512), interpolation=cv2.INTER_AREA)
    y = _run("lama", image=x.transpose(2, 0, 1)[None], mask=m[None, None])[0].transpose(1, 2, 0)
    y = cv2.resize(y / 255 if y.max() > 2 else y, (w, h), interpolation=cv2.INTER_CUBIC)
    a = cv2.GaussianBlur(hole.astype(np.float32), (0, 0), 2)[..., None]; a = np.maximum(a, hole[..., None])
    return im * (1 - a) + y * a


# ---- moving the layers ----
W, H = 756, 1344  # every position in a shot is in the drawing's own pixels


def flow(t, *keys):
    """Keys (time, value): passes through each one without stopping or overshooting."""
    from scipy.interpolate import PchipInterpolator
    x, y = zip(*keys)
    return float(PchipInterpolator(x, y)(min(max(t, x[0]), x[-1])))


def step(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def tex(a):
    return torch.from_numpy(np.ascontiguousarray(a, np.float32)).permute(2, 0, 1)[None]


class Layer:
    """A picture (RGB, or RGBA with the colour already multiplied by alpha) lying over `box` of the drawing, with blurred copies for the lens."""
    SIG = (0, .35, 1, 2.5, 6, 14)

    def __init__(s, im, box=(0, 0, W, H)):
        s.box, s.lv, k = box, [], im.shape[1] / (box[2] - box[0])
        for sg in s.SIG:
            f = min(1, max(1.4, 2.2 / max(sg, .01)) / k) if sg else 1
            f = max(f, .5 / k)
            a = im if f == 1 else cv2.resize(im, None, fx=f, fy=f, interpolation=cv2.INTER_AREA)
            s.lv.append(tex(cv2.GaussianBlur(a, (0, 0), sg * k * f) if sg * k * f > .4 else a))

    def at(s, p, blur):
        """Colours at the points p (h, w, 2), seen with a blur of `blur` drawing pixels."""
        x0, y0, x1, y1 = s.box
        g = torch.stack([(p[..., 0] - x0) / (x1 - x0) * 2 - 1, (p[..., 1] - y0) / (y1 - y0) * 2 - 1], -1)[None]
        i = float(np.interp(blur, s.SIG, range(len(s.SIG)))); a = int(i); b = min(a + 1, len(s.SIG) - 1)
        pad = "zeros" if s.lv[0].shape[1] == 4 else "reflection"
        get = lambda n: torch.nn.functional.grid_sample(s.lv[n], g, padding_mode=pad, align_corners=False)[0]
        out = get(a) if i == a else get(a) * (1 - (i - a)) + get(b) * (i - a)
        return out.permute(1, 2, 0).numpy()


class Cam:
    """Looks at (x, y) of the drawing. Near things grow faster than far ones when it flies in, and slide past when it circles."""

    def __init__(s, w, x, y, zoom, roll=0, ox=0, oy=0):
        s.w, s.h, s.k = w, w * 16 // 9, w / W
        s.c, s.cz, s.o, s.r = np.array([x - W / 2, y - H / 2]), 1 - 1 / zoom, np.array([ox, oy]), np.radians(roll)
        v, u = np.mgrid[0:s.h:4, 0:s.w:4].astype(np.float32) + 2  # a quarter of the size: the paths are smooth
        u, v = (u - s.w / 2) / s.k, (v - s.h / 2) / s.k
        s.ray = np.stack([u * np.cos(s.r) + v * np.sin(s.r), v * np.cos(s.r) - u * np.sin(s.r)], -1).astype(np.float32)

    def land(s, near):
        """Which point of the drawing each screen pixel sees. near: 1 = Reem's distance, smaller = further; a number or a map."""
        p0 = np.array([W / 2, H / 2])
        see = lambda q: (p0 + s.ray * (1 - s.cz * q) + s.c * q + s.o * (1 - q)).astype(np.float32)
        if np.isscalar(near):
            p = see(near)
        else:
            p = see(1.)
            for _ in range(5):
                q = cv2.remap(near, p[..., 0], p[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)[..., None]
                p = see(q)
        return torch.from_numpy(cv2.resize(p, (s.w, s.h), interpolation=cv2.INTER_LINEAR))

    def put(s, x, y, near=1.):
        """Where a point of the drawing lands on the screen, and how many screen pixels one drawing pixel takes there."""
        o = (np.array([x - W / 2, y - H / 2]) - s.c * near - s.o * (1 - near)) / (1 - s.cz * near)
        c, n = np.cos(s.r), np.sin(s.r)
        return s.w / 2 + (o[0] * c - o[1] * n) * s.k, s.h / 2 + (o[1] * c + o[0] * n) * s.k, s.k / (1 - s.cz * near)


def over(img, rgba, light=1.):
    a = rgba[..., 3:]
    return img * (1 - a) + rgba[..., :3] * light


def bloom(img, cut=.8, gain=.5):
    k = img.shape[1] / 1080
    s = cv2.resize(img, None, fx=.25, fy=.25, interpolation=cv2.INTER_AREA)
    s = np.maximum(s - cut, 0)
    g = sum(cv2.GaussianBlur(s, (0, 0), r * k) * w for r, w in ((3, .5), (10, .35), (32, .3)))
    return img + cv2.resize(g, (img.shape[1], img.shape[0]), interpolation=cv2.INTER_LINEAR) * gain


def disc(img, x, y, r, col, ring=0.):
    """A soft round light added to the picture; ring > 0 makes it a lens circle with a bright edge."""
    R = int(r * (1.1 if ring else 1.9) + 2); a, b, c, d = int(x) - R, int(x) + R, int(y) - R, int(y) + R
    if b <= 0 or d <= 0 or a >= img.shape[1] or c >= img.shape[0]: return
    a0, b0, c0, d0 = max(a, 0), min(b, img.shape[1]), max(c, 0), min(d, img.shape[0])
    v, u = np.mgrid[c0:d0, a0:b0]; q = np.hypot(u + .5 - x, v + .5 - y) / r
    k = np.exp(-(q * 1.7) ** 2) if not ring else (1 - step(.9, 1.06, q)) * (.55 + ring * step(.6, .95, q))
    img[c0:d0, a0:b0] += (k[..., None] * col).astype(np.float32)


def moved(p, d):
    """Points p before the drawing-sized displacement d (1, 2, H, W) was applied: where to read a bent layer."""
    g = torch.stack([p[..., 0] / W * 2 - 1, p[..., 1] / H * 2 - 1], -1)[None]
    return p - torch.nn.functional.grid_sample(d, g, padding_mode="border", align_corners=False)[0].permute(1, 2, 0)


def look(a, p):
    """Read a drawing-sized map at the points p."""
    return cv2.remap(a, p[..., 0].numpy() - .5, p[..., 1].numpy() - .5, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)


def smear(img, now, soon):
    """Motion blur for a fast camera: `now` is this frame's Cam, `soon` the same camera half a frame later. Use it just before finish()."""
    v, u = np.mgrid[0:now.h, 0:now.w].astype(np.float32)
    o = (now.land(1.).numpy() - np.array([W / 2, H / 2]) - soon.c) / (1 - soon.cz); c, n = np.cos(soon.r), np.sin(soon.r)
    dx, dy = (soon.w / 2 + (o[..., 0] * c - o[..., 1] * n) * soon.k - u - .5).astype(np.float32), (soon.h / 2 + (o[..., 1] * c + o[..., 0] * n) * soon.k - v - .5).astype(np.float32)
    n = int(min(np.hypot(dx, dy).max() / 1.6, 48))
    if n < 2: return img
    img = img.astype(np.float32)
    return sum(cv2.remap(img, u + dx * j, v + dy * j, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE) for j in np.linspace(-.5, .5, n).astype(np.float32)) / n


def finish(img, vignette=.3):
    """The same last touch for every shot: darker corners, and the brightest parts roll off gently."""
    h, w = img.shape[:2]; v, u = np.mgrid[0:h, 0:w].astype(np.float32)
    img = img * (1 - vignette * step(.34, .82, np.hypot((u / w - .5) * 1.05, (v / h - .5) * 1.1)))[..., None]
    img = np.where(img > .82, .82 + .18 * np.tanh((img - .82) / .18 * .8), img)
    return (np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)


def shoot(frame, seconds, out, w, every=1, part="0/1", fps=24):
    """Draw frame(t, w) for the whole shot into out/NNNN.png (jpg for a quick look). ONLY="12 48" draws just those frames."""
    i, parts = map(int, part.split("/")); every = int(every); os.makedirs(out, exist_ok=True)
    torch.set_num_threads(1); cv2.setNumThreads(1); only = os.environ.get("ONLY", "").split()
    for f in range(0, round(seconds * fps), every):
        if f // every % parts == i and (not only or str(f) in only):
            cv2.imwrite(f"{out}/{f:04d}.{'jpg' if every > 1 else 'png'}", cv2.cvtColor(frame(f / fps, int(w)), cv2.COLOR_RGB2BGR))

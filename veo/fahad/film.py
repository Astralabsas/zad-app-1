"""«البيت في عهدتي»: 15 s vertical film from still pictures. python film.py PHOTO_DIR OUT.mp4 [t1,t2,..  -> stills only]
Camera moves, Zado's breathing and hops, paper cards and the music are all made here; the tune is our own."""
import math, os, subprocess, sys, wave
from concurrent.futures import ProcessPoolExecutor
import cv2, numpy as np
from PIL import Image
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../photos"))
import slides
cv2.setNumThreads(1)
W, H, FPS, BEAT, END = 1080, 1920, 30, .6, 15.0
FF = "/home/codespace/zado-work/v/lib/python3.14/site-packages/imageio_ffmpeg/binaries/ffmpeg-linux-x86_64-v9.0.2"
# scene: start, picture, camera keys (time, centre x, centre y, visible height), Zado (centre x, centre y, half width, half height, feet y)
S = [(0.0, "fahad/door", [(0, 1190, 560, 1000), (1.6, 1190, 640, 1180), (2.1, 1682, 860, 1290), (3.6, 1682, 930, 1120)], (1682, 1022, 250, 320, 1304)),
     (3.6, "fahad/hall", [(3.6, 1677, 960, 1080), (5.2, 1677, 880, 1240), (5.7, 1230, 700, 1390), (7.2, 1230, 670, 1240)], (1677, 1022, 350, 320, 1304)),
     (7.2, "fahad/kitchen", [(7.2, 640, 760, 800), (8.3, 640, 740, 700), (8.8, 1080, 600, 1190), (9.7, 1080, 580, 1080), (10.2, 1700, 900, 1220), (11.4, 1700, 960, 1060)], (1711, 1070, 300, 330, 1367)),
     (11.4, "own/p_recipes", [(11.4, 756, 1420, 2000), (12.6, 756, 1344, 2688), (15, 756, 1360, 2560)], (834, 1540, 460, 600, 2087))]
# card: in, out, bottom edge y, words, size, paper, ink
C = [(.15, 1.85, 1330, "أهلي راحوا أبها", 100, "lime", "ink"), (2.1, 3.55, 470, "والبيت في عهدتنا!", 100, "red", "white"),
     (3.75, 5.3, 470, "لا تشيل هم!", 112, "lime", "ink"), (5.7, 7.15, 1360, "نبدأ بالكبسة؟", 104, "red", "white"),
     (7.35, 8.45, 480, "بعد نص ساعة…", 96, "cream", "ink"), (8.75, 9.85, 1400, "احترقت!", 130, "red", "white"),
     (10.2, 11.35, 470, "مين نسي الوصفة؟", 96, "lime", "ink"),
     (11.7, 15.1, 400, "المرة الجاية", 112, "red", "white"), (12.0, 15.1, 560, "نفتح الوصفة أول", 72, "cream", "ink"), (12.9, 15.1, 690, "زاد على Google Play", 56, "lime", "ink")]
U, V = np.meshgrid(np.arange(W, dtype=np.float32) - W / 2, np.arange(H, dtype=np.float32) - H / 2)
ease = lambda x: x * x * (3 - 2 * x)

def load(d):
    global PIC, CARD
    PIC = {n: cv2.imread(f"{d}/{n}.jpg") for _, n, _, _ in S}
    assert all(p is not None for p in PIC.values())
    CARD = []
    for i, (a, b, y, t, size, bg, fg) in enumerate(C):
        im = Image.new("RGBA", (W, H)); slides.card(im, t, y, size, bg, fg, rot=(1.8, -1.6)[i % 2], seed=i)
        x0, y0, x1, y1 = im.getbbox(); k = np.asarray(im.crop((x0, y0, x1, y1))).astype(np.float32)
        CARD.append((a, b, (x0 + x1) / 2, (y0 + y1) / 2, k))

def cam(keys, t):
    for p, q in zip(keys, keys[1:]):
        if t <= q[0]:
            k = ease(max(0, (t - p[0]) / (q[0] - p[0])))
            return [p[i] + (q[i] - p[i]) * k for i in (1, 2, 3)]
    return keys[-1][1:]

def frame(n):
    t = n / FPS
    _, name, keys, (zx, zy, rw, rh, feet) = [s for s in S if s[0] <= t + 1e-6][-1]
    img = PIC[name]; ih, iw = img.shape[:2]
    cx, cy, h = cam(keys, t); w = h * W / H
    cx = min(max(cx, w / 2), iw - w / 2); cy = min(max(cy, h / 2), ih - h / 2)
    x = cx + U * (h / H); y = cy + V * (h / H)
    r = np.sqrt(((x - zx) / (rw * 1.35)) ** 2 + ((y - zy) / (rh * 1.3)) ** 2)
    m = np.clip((1.0 - r) / .3, 0, 1); m = m * m * (3 - 2 * m)
    a = .012 * math.sin(2 * math.pi * t / 2.4) + .035 * math.exp(-5 * (t % BEAT) / BEAT) * math.cos(9 * (t % BEAT))
    sway = 7 * math.sin(math.pi * t / BEAT)
    up = np.clip((feet - y) / (2 * rh), 0, 1.2)
    mx = zx + (x - zx) / (1 - .7 * a * m) - m * up * sway; mx = np.where(m > 0, mx, x)
    my = np.where(m > 0, feet + (y - feet) / (1 + a * m), y)
    f = cv2.remap(img, mx.astype(np.float32), my.astype(np.float32), cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT)
    if name == "fahad/kitchen":  # drifting flour
        g = np.random.default_rng(4); o = f.copy()
        for px, py, sp, rr in zip(g.uniform(0, W, 46), g.uniform(0, H, 46), g.uniform(40, 130, 46), g.uniform(2, 6, 46)):
            cv2.circle(o, (int((px + 26 * math.sin(t * 2 + px)) % W), int((py + sp * t) % H)), int(rr), (240, 246, 250), -1, cv2.LINE_AA)
        f = cv2.addWeighted(o, .6, f, .4, 0)
    f = f.astype(np.float32)
    for a0, b0, kx, ky, k in CARD:
        if a0 <= t < b0:
            q = t - a0; s = 1 - math.exp(-11 * q) * math.cos(17 * q); s = max(s, .02)
            if b0 - t < .12: s *= max((b0 - t) / .12, .02)
            A = np.float32([[s, 0, kx - s * k.shape[1] / 2], [0, s, ky - s * k.shape[0] / 2]])
            l = cv2.warpAffine(k, A, (W, H), flags=cv2.INTER_LINEAR); al = l[..., 3:] / 255
            f = f * (1 - al) + l[..., 2::-1] * al
    for s in S[1:]:  # soft flash on each cut
        if 0 <= t - s[0] < .13: f += (255 - f) * .55 * (1 - (t - s[0]) / .13)
    return np.clip(f, 0, 255).astype(np.uint8)

def part(a):
    d, i, lo, hi = a; load(d); out = f"/tmp/fahad_{os.getppid()}_{i}.mp4"
    p = subprocess.Popen([FF, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "bgr24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-threads", "1", "-preset", "fast", "-crf", "17", "-pix_fmt", "yuv420p", out], stdin=subprocess.PIPE)
    for n in range(lo, hi): p.stdin.write(frame(n).tobytes())
    p.stdin.close(); assert p.wait() == 0
    return out

def music(path):
    sr = 48000; mix = np.zeros(int(sr * (END + 1))); rng = np.random.default_rng(1)
    def put(t, s, g):
        i = int(t * sr); mix[i:i + len(s)] += g * s[:len(mix) - i]
    def pluck(m, d=.9):
        f = 440 * 2 ** ((m - 69) / 12); t = np.arange(int(sr * d)) / sr
        return sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (4 + 3 * k)) / k ** 1.2 for k in range(1, 7)) * np.minimum(1, t / .003)
    def noise(d, dec):
        t = np.arange(int(sr * d)) / sr; return np.diff(rng.standard_normal(len(t) + 1)) * np.exp(-t * dec)
    t = np.arange(int(sr * .3)) / sr; kick = np.sin(2 * np.pi * (55 * t + 5 * (1 - np.exp(-t * 28)))) * np.exp(-t * 11)
    tune = [62, 66, 69, None, 71, 69, 66, 64, 62, None, 66, 67, 69, 74, 71, None]
    for b in range(int(END / BEAT)):
        T = b * BEAT; quiet = 8.7 <= T < 9.5
        if quiet: continue
        put(T, kick, .55)
        if b % 2: put(T, noise(.09, 45), .13)
        put(T + BEAT / 2, noise(.04, 90), .07)
        root = (50, 47, 55, 57)[b // 4 % 4]; put(T, pluck(root - 12, 1.1), .3)
        for k in (0, 4 if root != 47 else 3, 7): put(T + BEAT / 2, pluck(root + 12 + k, .5), .07)
        for h in (0, 1):
            m = tune[(2 * b + h) % 16]
            if m: put(T + h * BEAT / 2, pluck(m + 12), .22)
    for a, *_ in C:
        q = np.arange(int(sr * .09)) / sr; put(a, np.sin(2 * np.pi * (380 * q + 3200 * q * q)) * np.exp(-q * 30), .3)
    for i, m in enumerate((67, 66, 65, 62)): put(8.75 + i * .17, pluck(m - 5, .7), .35)
    for m in (62, 66, 69, 74): put(14.4, pluck(m, 1.2), .2)
    mix = mix[:int(sr * END)]; mix[-int(.35 * sr):] *= np.linspace(1, 0, int(.35 * sr)); mix *= .7 / np.abs(mix).max()
    with wave.open(path, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((mix * 32767).astype("<i2").tobytes())

if __name__ == "__main__":
    d, out = sys.argv[1:3]
    if len(sys.argv) > 3:
        load(d); fs = [cv2.resize(frame(int(float(x) * FPS)), (324, 576), interpolation=cv2.INTER_AREA) for x in sys.argv[3].split(",")]
        fs += [np.zeros_like(fs[0])] * (-len(fs) % 6); cv2.imwrite(out, np.vstack([np.hstack(fs[i:i + 6]) for i in range(0, len(fs), 6)])); sys.exit()
    N = int(END * FPS); J = 3; e = [N * i // J for i in range(J + 1)]
    with ProcessPoolExecutor(J) as ex: ps = list(ex.map(part, [(d, i, e[i], e[i + 1]) for i in range(J)]))
    tmp = f"/tmp/fahad_{os.getpid()}"; music(tmp + ".wav"); open(tmp + ".lst", "w").write("".join(f"file '{p}'\n" for p in ps))
    subprocess.run([FF, "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", tmp + ".lst", "-i", tmp + ".wav", "-c:v", "copy", "-af", "acompressor=threshold=-22dB:ratio=3:attack=4:release=120:makeup=3,volume=5dB,aresample=192000,alimiter=limit=0.8:level=false,aresample=48000", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out], check=True)
    for p in ps + [tmp + ".wav", tmp + ".lst"]: os.remove(p)

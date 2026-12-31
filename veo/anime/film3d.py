"""Frames of all 3D shots + the score -> the finished film: TL=film.json python3 film3d.py FRAMES_ROOT SOUND.wav OUT.mp4 [WIDTH CRF]
Ink impact frames, soft bloom, vignette, grain, captions, title card and logo. A shot longer than its frames holds the last one."""
import glob, os, subprocess, sys
from multiprocessing import get_context
import cv2, numpy as np
from PIL import Image
import edit as E
from join3d import ink
tl, W, H, FPS = E.tl, E.W, E.H, E.tl["fps"]; ROOT, SND, OUT = sys.argv[1:4]; OW = int(sys.argv[4]) if len(sys.argv) > 4 else W; CRF = sys.argv[5] if len(sys.argv) > 5 else "17"; LOGO, LY = tl["logo"]
pop = lambda t, s: 1 + .28 * np.exp(-max(t - s, 0) * 13) * (t >= s)
def shot(k):
    n, a, b = tl["shots"][k]; fs = sorted(glob.glob(f"{ROOT}/{n}/*.jpg")); assert fs and [int(f[-8:-4]) for f in fs] == list(range(1, len(fs) + 1)), f"{n}: frames missing"
    N0, L = round(a * FPS), round(b * FPS) - round(a * FPS); assert len(fs) <= L, (n, len(fs), L); voice = E.json.load(open(os.path.splitext(SND)[0] + ".json"))
    caps = [(s, max(e + .25, s + 1), E.text(E.CAPS[c]), 1420) for c, (s, e) in voice.items()] + [(s, e, E.text(r), y) for s, e, r, y in E.CARDS]
    q = Image.open(E.here + "/logo.png").convert("RGBA").crop((407, 439, 1033, 1215)); q.thumbnail((400, 400), Image.LANCZOS); c = Image.new("RGBA", (W, 440)); c.paste(q, ((W - q.width) // 2, (440 - q.height) // 2)); logo = np.asarray(c).astype(np.float32) / 255; logo[330:, :, :3] = 1; logo = np.dstack([logo[..., :3] * logo[..., 3:], logo[..., 3:]])
    out = f"{OUT}.{k:02d}.mp4"; OH = OW * 16 // 9; p = subprocess.Popen([E.FF, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{OW}x{OH}", "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-crf", CRF, "-preset", "fast", "-pix_fmt", "yuv420p", "-threads", "1", out], stdin=subprocess.PIPE)
    for i in range(1, L + 1):
        t = (N0 + i - 1) / FPS; f = cv2.imread(fs[min(i, len(fs)) - 1]); hit = [h for h in tl["ink"].get(n, []) if h <= i < h + 3]
        if hit: f = ink(cv2.resize(f, (W, H), interpolation=cv2.INTER_LANCZOS4), i < hit[0] + 2)[..., ::-1].astype(np.float32) / 255
        else:
            f = E.cover(cv2.cvtColor(f, cv2.COLOR_BGR2RGB)); f += cv2.resize(cv2.GaussianBlur(cv2.resize(np.clip(f - .72, 0, 1), (W // 4, H // 4), interpolation=cv2.INTER_AREA), (0, 0), 9), (W, H)) * .4; f *= E.VIG
        if n == "dawn" and i <= 14: f += (1 - f) * (1 - i / 15) ** 1.4 * .8   # the light arrives
        f = np.clip(f, 0, 1).astype(np.float32)
        for s, e, im, y in caps:
            if s <= t < e: E.put(f, im, y, pop(t, s))
        if t >= LOGO and n == "dawn": E.put(f, logo, LY, pop(t, LOGO), min((t - LOGO) / .3, 1))
        f = np.clip(f * 255 + E.GRAIN[i % 6] * (OW == W), 0, 255).astype(np.uint8); p.stdin.write((f if OW == W else cv2.resize(f, (OW, OH), interpolation=cv2.INTER_AREA)).tobytes())
    p.stdin.close(); assert p.wait() == 0; return out
if __name__ == "__main__":
    with get_context("fork").Pool(4) as pool: parts = pool.map(shot, range(len(tl["shots"])), 1)
    open(OUT + ".txt", "w").write("".join(f"file '{os.path.abspath(p)}'\n" for p in parts))
    subprocess.run([E.FF, "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", OUT + ".txt", "-i", SND, "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-af", "loudnorm=I=-14:TP=-1.2:LRA=11", "-ar", "48000", "-shortest", "-movflags", "+faststart", OUT], check=True)
    [os.remove(p) for p in parts + [OUT + ".txt"]]

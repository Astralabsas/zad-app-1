# python cut.py FRAMES30_DIR PHOTO_KIT_DIR FFMPEG OUT.mp4   Frames f-000..f-239 at 30 a second, paper cards and our own tune.
import sys, subprocess, wave, os, tempfile
import numpy as np
from PIL import Image
fr, kit, FF, out = sys.argv[1:5]; sys.path.insert(0, kit); import slides
W, H, FPS, N, SR = 1080, 1920, 30, 240, 48000
CARDS = [(0, 2.0, 400, "برد الكشتة ما يرحم!", 92, "cream", "ink", -1.5), (2.1, 4.9, 400, "زادو ولّعها!", 108, "red", "white", 1.6), (5.1, 8.1, 400, "مين جاي يكشت معنا؟", 92, "lime", "ink", -1.4)]
LAY = []
for a, b, y, t, s, bg, fg, r in CARDS: im = Image.new("RGBA", (W, H)); slides.card(im, t, y, s, bg, fg, rot=r, seed=int(a * 9)); bb = im.getbbox(); LAY.append((a, b, im.crop(bb), (bb[0] + bb[2]) / 2, (bb[1] + bb[3]) / 2))
def music(path):
    mix = np.zeros(SR * 9); rng = np.random.default_rng(2)
    def put(t, s, g): i = int(t * SR); mix[i:i + len(s)] += g * s[:len(mix) - i]
    def pluck(m, d=.9): f = 440 * 2 ** ((m - 69) / 12); t = np.arange(int(SR * d)) / SR; return sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (3 + 3 * k)) / k ** 1.3 for k in range(1, 7)) * np.minimum(1, t / .003)
    def noise(d, dec): t = np.arange(int(SR * d)) / SR; return np.diff(rng.standard_normal(len(t) + 1)) * np.exp(-t * dec)
    t = np.arange(int(SR * .3)) / SR; drum = np.sin(2 * np.pi * (70 * t + 4 * (1 - np.exp(-t * 28)))) * np.exp(-t * 12)
    for i, m in enumerate((62, 65, 64, 62)): put(.1 + i * .45, pluck(m, 1.1), .22)          # cold and alone
    w = rng.standard_normal(int(SR * .9)); w = np.convolve(w, np.ones(24) / 24, "same") * np.sin(np.linspace(0, np.pi, len(w))) ** 2; put(1.05, w, .8)   # his breath
    f = np.convolve(rng.standard_normal(int(SR * .7)), np.ones(9) / 9, "same") * np.exp(-np.arange(int(SR * .7)) / SR * 6); put(2.05, f, 1.0); put(2.05, drum, 1)   # the fire leaps
    for T in rng.uniform(2.3, 7.8, 70): put(T, noise(.02, 260), rng.uniform(.03, .12))         # crackle
    B = .4; tune = [74, 77, 76, 74, 72, 74, 70, 72, 74, None, 77, 79, 81, 79, 77, 76, 74, 77, 76, 74, 81, 79, 77, None, 74, 77, 81, 86]
    for b in range(14):
        T = 2.3 + b * B; put(T, drum, .6); put(T + B * .75, drum[: SR // 8], .25); put(T + B / 2, noise(.05, 70), .12); root = (50, 46, 48, 50)[b // 4]; put(T, pluck(root, 1), .3); [put(T + B / 2, pluck(root + 12 + k, .5), .07) for k in ((0, 3, 7) if root == 50 else (0, 4, 7))]
        for h in (0, 1): m = tune[2 * b + h]; m and put(T + h * B / 2, pluck(m), .22)
    for i in range(17): put(3.0 + i * .07, pluck(86 + (0, 2, 3, 5, 7)[i % 5], .4), .035)        # one tick for each lamp
    mix = mix[:SR * N // FPS]; k = int(.3 * SR); mix[-k:] *= np.linspace(1, 0, k); mix *= .7 / np.abs(mix).max()
    with wave.open(path, "wb") as w_: w_.setnchannels(1); w_.setsampwidth(2); w_.setframerate(SR); w_.writeframes((mix * 32767).astype("<i2").tobytes())
wav = tempfile.mktemp(".wav"); music(wav)
p = subprocess.Popen([FF, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", wav, "-c:v", "libx264", "-crf", "17", "-preset", "fast", "-pix_fmt", "yuv420p", "-af", "acompressor=threshold=-22dB:ratio=3:attack=4:release=120:makeup=3,volume=5dB,aresample=192000,alimiter=limit=0.8:level=false,aresample=48000", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
for i in range(N):
    im = Image.open(f"{fr}/f-{i:03d}.png").convert("RGB").resize((W, H), Image.LANCZOS); t = i / FPS
    for a, b, c, cx, cy in LAY:
        if a <= t < b: u = t - a; k = 1 if a == 0 else 1 - np.exp(-14 * u) * np.cos(16 * u); k = max(k, .02); q = c if abs(k - 1) < .003 else c.resize((max(1, int(c.width * k)), max(1, int(c.height * k))), Image.BICUBIC); im.paste(q, (int(cx - q.width / 2), int(cy - q.height / 2)), q)
    p.stdin.write(im.tobytes())
p.stdin.close(); assert p.wait() == 0; os.remove(wav); print("CUT_DONE", out)

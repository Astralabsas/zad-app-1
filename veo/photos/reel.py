"""Pictures with sound: python reel.py DIR OUT.mp4 SEED [SECONDS]. DIR/1.jpg.. become one 9:16 video, on a tune made here (each seed is a new one)."""
import glob, os, subprocess, sys, tempfile, wave
import cv2
import numpy as np
W, H, FPS, SR = 1080, 1920, 30, 48000
FF = os.environ.get("FFMPEG", "ffmpeg")

def fit(p):
    im = cv2.imread(p); h, w = im.shape[:2]
    if abs(h / w - H / W) < .01: return cv2.resize(im, (W, H), interpolation=cv2.INTER_AREA)
    bg = cv2.GaussianBlur(cv2.resize(im, (W, H)), (0, 0), 40) * .7; h = round(h * W / w); y = (H - h) // 2
    assert h <= H, p
    bg[y:y + h] = cv2.resize(im, (W, h), interpolation=cv2.INTER_AREA); return bg.astype(np.uint8)

def music(path, secs, seed, cuts):
    r = np.random.default_rng(seed); mix = np.zeros(int(SR * (secs + 2)))
    def put(t, s, g): i = int(t * SR); s = s[:max(len(mix) - i, 0)]; mix[i:i + len(s)] += g * s
    def pluck(m, d=.9): f = 440 * 2 ** ((m - 69) / 12); t = np.arange(int(SR * d)) / SR; return sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (3 + 3 * k)) / k ** 1.3 for k in range(1, 7)) * np.minimum(1, t / .003)
    def noise(d, dec): t = np.arange(int(SR * d)) / SR; return np.diff(r.standard_normal(len(t) + 1)) * np.exp(-t * dec)
    t = np.arange(int(SR * .3)) / SR; drum = np.sin(2 * np.pi * (62 * t + 4 * (1 - np.exp(-t * 28)))) * np.exp(-t * 12)
    key = int(r.integers(-4, 5)); B = float(r.choice([.40, .43, .46, .50])); scale = [0, 2, 4, 7, 9, 12, 14, 16]; chords = [(0, 9, 5, 7), (0, 5, 9, 7), (0, 7, 9, 5)][int(r.integers(3))]
    n = 4; phrase = []; 
    for _ in range(16): n = int(np.clip(n + r.integers(-2, 3), 0, 7)); phrase.append(None if r.random() < .16 else scale[n])
    phrase[0] = 7; phrase[-1] = 12
    for b in range(int(secs / B)):
        T = b * B; put(T, drum, .55); b % 2 and put(T, noise(.08, 45), .13); put(T + B / 2, noise(.04, 90), .07)
        c = chords[b // 4 % 4]; root = 48 + key + c; put(T, pluck(root - (12 if c > 4 else 0), 1.1), .28)
        for k in (0, 3 if c == 9 else 4, 7): put(T + B / 2, pluck(root + 12 + k, .5), .07)
        for h in (0, 1):
            m = phrase[(2 * b + h) % 16]
            if m is not None: put(T + h * B / 2, pluck(72 + key + m), .2)
    for c in cuts: q = np.arange(int(SR * .1)) / SR; put(max(c - .05, 0), np.sin(2 * np.pi * (380 * q + 3200 * q * q)) * np.exp(-q * 28), .28)
    mix = mix[:int(secs * SR)]; k = int(.4 * SR); mix[-k:] *= np.linspace(1, 0, k); mix *= .7 / np.abs(mix).max()
    with wave.open(path, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype("<i2").tobytes())

if __name__ == "__main__":
    d, out, seed = sys.argv[1:4]; D = float(sys.argv[4]) if len(sys.argv) > 4 else 3.0
    P = [fit(p) for p in sorted(glob.glob(d + "/*.jpg"))]; assert P, d
    wav = tempfile.mktemp(".wav"); music(wav, D * len(P), int(seed), [D * i for i in range(1, len(P))])
    ff = subprocess.Popen([FF, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "bgr24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", wav, "-c:v", "libx264", "-crf", "18", "-preset", "veryfast", "-pix_fmt", "yuv420p", "-af", "acompressor=threshold=-22dB:ratio=3:attack=4:release=120:makeup=3,volume=4dB,aresample=192000,alimiter=limit=0.8:level=false,aresample=48000", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    def shot(i, t):   # a slow push in, with a small bounce when the picture lands
        k = 1 + .035 * t / D + .03 * np.exp(-9 * t) * np.cos(14 * t) * (i > 0) ; k = max(k, 1); return cv2.warpAffine(P[i], np.float32([[k, 0, W / 2 * (1 - k)], [0, k, H * .45 * (1 - k)]]), (W, H), flags=cv2.INTER_LINEAR)
    for f in range(int(D * len(P) * FPS)):
        i, t = divmod(f / FPS + 1e-6, D); i = int(i); im = shot(i, t); u = (D - t) / .2
        if u < 1 and i + 1 < len(P): x = int(W * (1 - u) ** 2); im = np.hstack([im[:, :W], P[i + 1]])[:, x:x + W] if x else im
        ff.stdin.write(np.ascontiguousarray(im).tobytes())
    ff.stdin.close(); assert ff.wait() == 0; os.remove(wav); print("REEL_DONE", out, D * len(P))

"""beats.py AUDIO [--fps 30] [--ffmpeg PATH] : tempo, beats, hits and loud/quiet stretches, as film frames (1 = first). JSON on stdout. Needs numpy, ffmpeg."""
import argparse, json, subprocess, sys
import numpy as np
SR, HOP, N = 22050, 256, 1024


def flux(x):
    k = np.lib.stride_tricks.sliding_window_view(np.pad(x, (N // 2, N)), N)[::HOP]; s = np.log1p(50 * np.abs(np.fft.rfft(k * np.hanning(N), axis=1)))
    d = np.maximum(np.diff(s, axis=0, prepend=s[:1]), 0); return d.mean(1), d[:, :8].mean(1)   # everything, and below ~150 Hz


def tempo(o, low, lo=70, hi=180):   # a true beat repeats at 1, 2, 3.. beats, and the bass drum says where it starts. Very fast tracks may come back at half speed
    r = SR / HOP; o = np.maximum(o - np.convolve(o, np.ones(87) / 87, "same"), 0); o = np.minimum(o, np.percentile(o, 99)); n = len(o); z = o - o.mean(); q = np.fft.rfft(z, 2 * n)
    ac = np.fft.irfft(q * np.conj(q))[:n] / np.arange(n, 0, -1); at = lambda lag: np.interp(lag, np.arange(n), ac); K = lambda p: np.arange(1, 1 + max(1, min(16, int(n * .6 / p))))
    B = np.arange(lo, hi, .125); sc = np.array([np.mean(at(K(60 * r / b) * 60 * r / b)) * np.exp(-.5 * (np.log2(b / 105) / .8) ** 2) for b in B]); bpm = B[sc.argmax()]; p = 60 * r / bpm
    ph = np.arange(0, p, .25); s = [np.interp(np.arange(x, n - 1, p), np.arange(n), low).sum() for x in ph]; return bpm, ph[int(np.argmax(s))] / r


def analyse(x, fps):
    o, low = flux(x); r = SR / HOP; bpm, first = tempo(o, low); dur = len(x) / SR; fr = lambda t: int(round(t * fps)) + 1
    m = o + low; th = m.mean() + 2 * m.std(); hits = [i for i in range(1, len(m) - 1) if m[i] > th and m[i] == m[max(0, i - 8):i + 9].max()]
    sec = [float(np.sqrt(np.mean(x[i:i + SR] ** 2) + 1e-12)) for i in range(0, len(x), SR)]; db = 20 * np.log10(np.array(sec)); med = np.median(db)
    return dict(bpm=float(bpm), seconds=round(dur, 3), frames=int(round(dur * fps)), frames_per_beat=round(60 / bpm * fps, 2), beats=[fr(t) for t in np.arange(first, dur, 60 / bpm)],
                hits=[fr(i / r) for i in hits], loud_seconds=[i for i, v in enumerate(db) if v > med + 2], quiet_seconds=[i for i, v in enumerate(db) if v < med - 6])


if __name__ == "__main__":
    if sys.argv[1:] == ["--test"]:   # clicks at a known tempo must come back
        x = np.zeros(SR * 20, "f4"); g = np.random.default_rng(1)
        for t in np.arange(.2, 19.8, 60 / 120): i = int(t * SR); x[i:i + 800] += g.normal(size=800) * np.exp(-np.arange(800) / 150)
        r = analyse(x, 30); assert abs(r["bpm"] - 120) < 1, r["bpm"]; assert abs(r["beats"][0] - 7) <= 1, r["beats"][:3]
        for b in (76, 93.75, 128, 140):   # kick on the beat, louder hats between
            x = (g.normal(size=SR * 30) * .02).astype("f4"); m = np.arange(3000) / SR
            for k, t in enumerate(np.arange(.3, 29.5, 30 / b)): i = int(t * SR); x[i:i + 3000] += g.normal(size=3000) * .25 * np.exp(-m * 90) if k % 2 else np.sin(2 * np.pi * 60 * m) * np.exp(-m * 25)
            r = analyse(x, 30); assert abs(r["bpm"] - b) < .5 and abs(r["beats"][0] - 10) <= 1, (b, r["bpm"], r["beats"][:3])
        print("ok"); sys.exit()
    a = argparse.ArgumentParser(); a.add_argument("audio"); a.add_argument("--fps", type=float, default=30); a.add_argument("--ffmpeg", default="ffmpeg"); a = a.parse_args()
    raw = subprocess.run([a.ffmpeg, "-v", "error", "-i", a.audio, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], stdout=subprocess.PIPE, check=True).stdout
    print(json.dumps(analyse(np.frombuffer(raw, "f4"), a.fps)))

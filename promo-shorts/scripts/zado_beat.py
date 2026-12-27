"""Synthesize the 30 s, 96 BPM beat for the Zado trend video (no samples, so no licence questions).
Hits land on the shot cuts in hf/index.html. Writes a 48 kHz stereo wav."""
import sys, wave, numpy as np

SR, BPM, DUR = 48000, 96, 30.0
B = 60 / BPM                      # 0.625 s per beat
CUTS = [1.875, 4.375, 7.5, 12.5, 15.625, 20.0, 24.375, 27.5]
rng = np.random.default_rng(7)
N = int(SR * DUR)
t = np.arange(N) / SR
mix = np.zeros(N)

def add(sig, at, gain=1.0):
    i = int(at * SR); j = min(N, i + len(sig))
    if 0 <= i < N: mix[i:j] += gain * sig[: j - i]

def env(n, a=0.002, d=0.2):
    x = np.arange(n) / SR
    return np.minimum(1, x / a) * np.exp(-x / d)

def kick():
    n = int(0.45 * SR); x = np.arange(n) / SR
    f = 45 + 110 * np.exp(-x * 28)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.001, 0.16)

def hat(d=0.04):
    n = int(0.12 * SR); s = rng.standard_normal(n)
    s = np.diff(s, prepend=0)       # crude highpass
    return s * env(n, 0.0005, d) * 0.5

def clap():
    n = int(0.25 * SR); s = rng.standard_normal(n)
    e = sum(env(n, 0.0005, 0.012) * (np.arange(n) >= k * SR // 100) for k in range(3)) + env(n, 0.001, 0.08)
    return np.diff(s, prepend=0) * e * 0.35

def boom():
    n = int(1.6 * SR); x = np.arange(n) / SR
    f = 32 + 80 * np.exp(-x * 9)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.002, 0.55)
    return s + rng.standard_normal(n) * env(n, 0.001, 0.05) * 0.6

def whoosh(length=0.5):
    n = int(length * SR); s = rng.standard_normal(n)
    k = np.linspace(0.02, 0.6, n)                  # one-pole lowpass opening up
    y = np.zeros(n); acc = 0.0
    for i in range(n):
        acc += k[i] * (s[i] - acc); y[i] = acc
    return y * np.linspace(0, 1, n) ** 2 * 0.5

def note(freq, length, harm=6, d=0.35):
    n = int(length * SR); x = np.arange(n) / SR
    s = sum(np.sin(2 * np.pi * freq * h * x) / h ** 1.3 for h in range(1, harm + 1))
    return s * env(n, 0.004, d)

def in_drop(at):
    return at >= CUTS[0] and not (12.5 <= at < 15.625) and at < 27.5

beats = int(DUR / B)
ROOTS = [55.0, 43.65, 65.41, 49.0]                 # A1 F1 C2 G1, one bar each
PENT = [440, 523.25, 587.33, 659.25, 783.99, 880]
for b in range(beats):
    at = b * B
    bar = (b // 4) % 4
    if at < CUTS[0]:
        if b % 2 == 0: add(kick(), at, 0.55)       # heartbeat intro
        continue
    if 12.5 <= at < 15.625:                         # breakdown: half-time, sparse
        if b % 4 == 0: add(kick(), at, 0.6)
        add(note(ROOTS[bar] * 2, B, 3, 0.5), at, 0.18)
        continue
    if at >= 27.5:
        continue
    add(kick(), at, 0.9)
    if b % 2 == 1: add(clap(), at, 0.8)
    for h in (0.5,): add(hat(), at + h * B, 0.5)
    add(hat(0.015), at + 0.25 * B, 0.25); add(hat(0.015), at + 0.75 * B, 0.25)
    add(note(ROOTS[bar], B * 0.9, 6, 0.28), at, 0.42)
    if at >= 15.625:                                # second half gets a pluck arp
        for s16 in range(4):
            add(note(PENT[(b * 3 + s16 * 2) % len(PENT)], 0.2, 3, 0.07), at + s16 * B / 4, 0.07)

# breakdown riser into the 15.625 drop
n = int(3.0 * SR); x = np.arange(n) / SR
add(np.sin(2 * np.pi * np.cumsum(200 + 900 * (x / 3) ** 2) / SR) * (x / 3) ** 2 * 0.15, 12.625)
for c in CUTS:
    add(whoosh(0.45), c - 0.45, 0.6)
    add(boom(), c, 0.55 if c in (1.875, 15.625, 27.5) else 0.3)
add(note(110, 2.5, 8, 1.2), 27.5, 0.3)              # final chord tail
add(note(164.81, 2.5, 8, 1.2), 27.5, 0.2)

mix[-int(0.5 * SR):] *= np.linspace(1, 0, int(0.5 * SR))
mix = np.tanh(mix * 1.1)
mix *= 0.89 / np.abs(mix).max()
pcm = (np.stack([mix, mix], 1) * 32767).astype("<i2")
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
assert abs(len(pcm) / SR - DUR) < 1e-3
print("ok", len(pcm) / SR)

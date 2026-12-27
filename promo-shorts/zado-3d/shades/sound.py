"""Soundtrack (music + SFX, no voice) for the 34 s Zado film: 1020 frames at 30 fps, 93.75 BPM.

python3 sound.py OUT.wav [--stems]      48 kHz 16-bit stereo, numpy + scipy only, fixed seed.
"""
import math, sys, wave
import numpy as np
from scipy.signal import butter, lfilter, sosfilt, fftconvolve, resample_poly
from scipy.ndimage import minimum_filter1d, uniform_filter1d

SR, FPS = 48000, 30
N = 34 * SR
BEAT = 0.64                                   # 93.75 BPM = 19.2 frames
T = lambda f: (f - 1) / FPS                   # frame 1 is t = 0
span = lambda a, b: (b - a) / FPS
rng = np.random.default_rng(93)
tt = lambda d: np.arange(int(d * SR)) / SR
db = lambda v: 10 ** (v / 20)
hz = lambda m: 440 * 2 ** ((m - 69) / 12)


# ---------------------------------------------------------------- DSP
def filt(x, lo=None, hi=None, order=2):
    """causal Butterworth: no pre-ringing, so transients keep their frame"""
    if lo: x = sosfilt(butter(order, lo, "highpass", fs=SR, output="sos"), x, axis=0)
    if hi: x = sosfilt(butter(order, hi, "lowpass", fs=SR, output="sos"), x, axis=0)
    return x


def noise(d, lo=None, hi=None):
    x = filt(rng.standard_normal(int(d * SR)), lo, hi)
    return x / (np.abs(x).max() + 1e-9)


def sweep(d, freqs, width=0.8):
    """noise through a band-pass whose centre moves along `freqs`"""
    n, hop, win = int(d * SR), 256, 1024
    src, out, w = rng.standard_normal(n + 2 * win), np.zeros(n + 2 * win), np.hanning(win)
    f = np.maximum(np.fft.rfftfreq(win, 1 / SR), 1)
    for i in range(0, n + win, hop):
        fc = np.interp((i - win / 2) / max(n, 1), np.linspace(0, 1, len(freqs)), freqs)
        g = np.exp(-0.5 * (np.log2(f / fc) / (width / 2)) ** 2)
        out[i:i + win] += np.fft.irfft(np.fft.rfft(src[i:i + win] * w) * g, win) * w
    out = out[win // 2:win // 2 + n]
    return out / (np.abs(out).max() + 1e-9)


def env(d, a, decay):
    t = tt(d)
    return np.minimum(t / max(a, 1e-4), 1) * np.exp(-np.maximum(t - a, 0) / decay) * np.clip((d - t) / 0.008, 0, 1)


def swell(d, peak=0.9, sharp=2.0):            # rises to 1 at peak*d, falls after
    u = tt(d) / d
    return np.where(u < peak, (u / peak) ** sharp, np.clip((1 - u) / (1 - peak), 0, 1) ** 2)


def gate(d, a=0.01, r=0.05):
    t = tt(d)
    return np.minimum(t / a, 1) * np.clip((d - t) / r, 0, 1)


def osc(d, f):
    ph = np.cumsum(np.broadcast_to(f, tt(d).shape)) / SR
    return np.sin(2 * np.pi * ph)


def saw(d, f, detune=0.0):                    # polyBLEP saw
    dt = f * (1 + detune) / SR
    p = (np.arange(int(d * SR)) * dt + rng.random()) % 1
    y = 2 * p - 1
    a, b = p < dt, p > 1 - dt
    u = p[a] / dt; y[a] -= u + u - u * u - 1
    u = (p[b] - 1) / dt; y[b] -= u * u + u + u + 1
    return y


def drop(d, f0, f1, tau):                     # pitched sine falling from f0 to f1
    return osc(d, f1 + (f0 - f1) * np.exp(-tt(d) / tau))


class Bus:
    def __init__(self):
        self.dry, self.send = np.zeros((N, 2)), np.zeros((N, 2))

    def add(self, x, t, gain=0.0, pan=0.0, rev=-18.0):
        i = int(round(t * SR))
        a = (np.broadcast_to(pan, x.shape) + 1) * math.pi / 4
        if i < 0: x, a, i = x[-i:], a[-i:], 0
        x, a = x[:max(N - i, 0)], a[:max(N - i, 0)]
        s = np.stack([x * np.cos(a), x * np.sin(a)], 1) * db(gain) * math.sqrt(2)
        self.dry[i:i + len(x)] += s
        self.send[i:i + len(x)] += s * db(rev)


def reverb(x):
    """small hall: 16 ms pre-delay, about 1.1 s, decorrelated"""
    d, out = 1.2, np.zeros((N, 2))
    r = np.random.default_rng(5)
    for c in range(2):
        ir = filt(r.standard_normal(int(d * SR)) * np.exp(-6.9 * tt(d) / 1.1), 250, 6500)
        ir[:int(0.016 * SR)] = 0
        for k, ms in enumerate((7, 11, 17, 23)):
            ir[int((ms + c * 1.7) * SR / 1000)] += 2.2 * 0.7 ** k
        out[:, c] = fftconvolve(x[:, c], ir / np.sqrt(np.sum(ir ** 2)))[:N]
    return out


# ---------------------------------------------------------------- instruments
def pluck(m, d, bright=0.6):                  # oud: Karplus-Strong + pear-shaped body
    f = hz(m)
    P = int(SR / f)
    n = int(d * SR * 1.05) + 2 * P
    y = np.zeros(n)
    y[:P] = filt(rng.uniform(-1, 1, P), None, 1500 + 6000 * bright, 1)
    y[:P] -= y[:P].mean()
    g = 0.001 ** (1 / (f * d * 1.3))
    for i in range(P, n, P - 1):
        j = min(i + P - 1, n)
        y[i:j] = g * 0.5 * (y[i - P:j - P] + y[i - P + 1:j - P + 1])
    y = np.interp(tt(d) * SR * (f * (P - 0.5) / SR), np.arange(n), y)
    y = filt(y, 110, 6500) + 0.3 * filt(y, 220, 520) + 0.35 * filt(y, 1800, 3600)
    y /= np.abs(y).max() + 1e-9
    y += 0.25 * noise(d, 1800, 6000) * env(d, 0.0005, 0.006)       # pick
    return y * env(d, 0.001, d * 0.55)


def piano(m, d):                              # detuned, slightly broken upright
    f = hz(m)
    x = sum(a * osc(d, f * h * (1 + c)) * env(d, 0.002, d * 0.45 / h ** 0.6)
            for h, a in ((1, 1.0), (2.003, 0.5), (3.01, 0.22), (4.02, 0.1)) for c in (-0.006, 0.0055))
    return (x / 2.5 + 0.2 * noise(d, 600, 3000) * env(d, 0.001, 0.008)) * 0.7


def metal(m, d, decay=0.18):                  # struck steel
    f = hz(m)
    x = sum(a * osc(d, min(f * r, 15000)) * env(d, 0.001, decay / r ** 0.5)
            for r, a in ((1, 1.0), (2.76, 0.55), (5.4, 0.3), (8.93, 0.15)))
    return x / 1.7


def bell(m, d, decay=0.45):                   # sweet FM bell
    t, f = tt(d), hz(m)
    x = np.sin(2 * np.pi * f * t + 1.6 * np.exp(-t / 0.12) * np.sin(2 * np.pi * f * 3.5 * t))
    return (x + 0.35 * np.sin(2 * np.pi * f * 2.001 * t) * np.exp(-t / 0.2)) / 1.35 * env(d, 0.002, decay)


def synth(m, d, cut=3500, det=0.007):
    f = hz(m)
    x = sum(saw(d, f, k * det) for k in (-1, 0, 1)) / 2.2
    return filt(x, 180, cut) * gate(d, 0.003, 0.02) * (0.35 + 0.65 * np.exp(-tt(d) / (d * 0.45)))


def brass(notes, d, open_=1.0):               # low brass stab: saws through an opening filter
    x = sum(saw(d, hz(m), c) for m in notes for c in (-0.004, 0.0, 0.005))
    x = filt(x, 90, 900) + filt(x, 500, 1000 + 2200 * open_) * np.exp(-tt(d) / 0.16)
    x = np.tanh(1.8 * x / (np.abs(x).max() + 1e-9))
    return x * env(d, 0.022, d * 0.5)


def bass_note(m, d, kind):
    f = hz(m)
    if kind == "upright":
        x = sum(a * osc(d, f * h) * env(d, 0.004, 0.3 / h ** 0.8) for h, a in ((1, 1), (2, .6), (3, .35), (4, .18), (5, .1)))
        x += 0.35 * noise(d, 300, 1800) * env(d, 0.001, 0.012)
    elif kind == "saw":
        x = 0.9 * osc(d, f) + 0.55 * filt(saw(d, f, 0.004) + saw(d, f, -0.004), 110, 1400) * (0.3 + np.exp(-tt(d) / 0.12))
        x = np.tanh(1.5 * x)
    else:                                     # deep sub with enough harmonics to read on a phone
        x = np.tanh(2.4 * (osc(d, f * (1 + 0.5 * np.exp(-tt(d) / 0.012))) + 0.25 * osc(d, 2 * f)))
        x = filt(x, None, 1300)
        x += 0.22 * filt(np.tanh(4 * osc(d, 2 * f)), 220, 900)
    return filt(x, 34) * gate(d, 0.004, 0.035)


def kick(big=1.0):
    d = 0.36
    x = drop(d, 190, 50, 0.028) * env(d, 0.001, 0.12 * big)
    return np.tanh(2.2 * x) + 0.45 * noise(d, 1500, 6000) * env(d, 0.0003, 0.004)


def snare():
    d = 0.3
    x = 0.8 * noise(d, 1100, 9000) * env(d, 0.001, 0.07) + 0.6 * drop(d, 290, 190, 0.02) * env(d, 0.001, 0.05)
    burst = lambda tau: noise(d, 900, 3500) * env(d, 0.001, tau)
    clap = sum(np.r_[np.zeros(int(k * SR)), burst(0.012 if k < .02 else 0.08)][:len(x)] for k in (0, 0.009, 0.019))
    return np.tanh(1.4 * (x + 0.6 * clap))


def snap():
    d = 0.18
    return 0.9 * noise(d, 1600, 5200) * env(d, 0.0005, 0.016) + 0.5 * osc(d, 2150) * env(d, 0.0005, 0.01) \
        + 0.35 * noise(d, 700, 1600) * env(d, 0.001, 0.035)


def dum():
    d = 0.3
    return drop(d, 170, 95, 0.025) * env(d, 0.001, 0.09) + 0.35 * osc(d, 215) * env(d, 0.001, 0.04) \
        + 0.25 * noise(d, 200, 1500) * env(d, 0.001, 0.015)


def tek(open_=False):
    d = 0.12
    return noise(d, 2600, 10000) * env(d, 0.0004, 0.03 if open_ else 0.012) + 0.45 * osc(d, 940) * env(d, 0.0005, 0.014)


def crushed():
    x = noise(0.07, 3000) * env(0.07, 0.0005, 0.016)
    return np.round(np.repeat(x[::6], 6)[:len(x)] * 7) / 7


# ---------------------------------------------------------------- music
drums, bass, keys = Bus(), Bus(), Bus()
KICKS = []


def grid(anchor, a, b, hits, length=8):
    """(time, payload) for a pattern of (beat, payload) repeating every `length` beats, beat 0 on frame `anchor`.
    Off-beat 16ths swing late."""
    out = []
    for n in range(-6, 12):
        for pos, p in hits:
            beat = n * length + pos
            t = T(anchor) + (beat + (0.035 if round(pos * 4) % 2 else 0)) * BEAT
            if T(a) - 1e-3 <= t < T(b) - 1e-3:
                out.append((t, p))
    return out


KICK_P = [(p, 0) for p in (0, 1.75, 2.5, 4, 4.75, 5.75, 6.5)]
SNARE_P = [(p, 0) for p in (1, 3, 5, 7)]
# darbuka hats: D = dum, T = tek, k = ghost
DARB_P = [(i * 0.25, c) for i, c in enumerate("TkTkkkDkTkkTDkTkTkTkkkDkTkTTDkTk")]
# the bass riff, two bars of D Hijaz: (beat, (midi, beats))
BASS_P = [(0, (38, .7)), (.75, (38, .22)), (1.5, (39, .4)), (1.75, (38, .5)), (2.5, (42, .4)), (3, (43, .45)), (3.5, (39, .4)),
          (4, (38, .7)), (4.75, (50, .22)), (5.5, (45, .4)), (5.75, (43, .5)), (6.5, (39, .4)), (7, (36, .45)), (7.5, (39, .45))]
# the hook: its long notes A, F#, Eb, D are the sonic logo
HOOK_P = [(0, (69, .7)), (.75, (74, .22)), (1, (78, .7)), (1.75, (79, .22)), (2, (78, .25)), (2.5, (75, .5)), (3, (74, .9)),
          (4, (69, .5)), (4.5, (70, .22)), (4.75, (69, .22)), (5, (78, .7)), (5.75, (75, .5)), (6.5, (74, .25)),
          (6.75, (75, .22)), (7, (74, .9))]


def kit(anchor, a, b, kg=-7, sg=-9, hg=-17, muffle=None, snare_fn=snare, hat_fn=None, bus=None):
    bus = bus or drums
    lp = (lambda x: filt(x, None, muffle)) if muffle else (lambda x: x)
    if kg is not None:
        for t, _ in grid(anchor, a, b, KICK_P):
            bus.add(lp(kick()), t, kg, 0, -30); KICKS.append(t)
    if sg is not None:
        for t, _ in grid(anchor, a, b, SNARE_P):
            bus.add(lp(snare_fn()), t, sg, 0.05, -13)
    if hg is not None:
        for t, c in grid(anchor, a, b, DARB_P):
            x = hat_fn() if hat_fn else dum() if c == "D" else tek(c == "T")
            g = hg + {"D": 2, "T": 0, "k": -7}[c] + rng.uniform(-1.2, 1.2)
            bus.add(lp(x), t + rng.uniform(0, 0.004), g, 0.35 if c != "D" else -0.25, -16)


def bassline(anchor, a, b, kind="sub", gain=-9):
    for t, (m, l) in grid(anchor, a, b, BASS_P):
        bass.add(bass_note(m, min(l * BEAT, T(b) - t + 0.05), kind), t, gain, 0, -60)


def hook(anchor, a, b, voice, gain=-13, pan=0.12, rev=-11, octave=0):
    for t, (m, l) in grid(anchor, a, b, HOOK_P):
        d = l * BEAT + 0.28
        keys.add(voice(m + octave, d), t, gain, pan, rev)


def pad(t, d, notes, gain, cut=2200):
    for k, m in enumerate(notes):
        x = sum(saw(d, hz(m), c) for c in (-0.004, 0.004))
        keys.add(filt(x, 160, cut) * gate(d, 0.18, 0.3), t, gain, (k - (len(notes) - 1) / 2) * 0.4, -10)


def stab(f, gain=-10, notes=(38, 45, 50, 54), d=0.55, open_=1.0):
    keys.add(brass(notes, d, open_), T(f), gain, -0.1, -10)


def music():
    oud = lambda m, d: pluck(m, d, 0.6)
    bright = lambda m, d: pluck(m, d, 0.95)
    # noir 1-139: snaps, upright bass, low brass. The grid lands a beat on 140 (and on 82)
    pad(T(1), span(1, 28) + 0.2, (38, 45), -27, 700)
    for t, _ in grid(140, 28, 128, [(1, 0), (3, 0)], 4):
        drums.add(snap(), t, -6, 0.3, -9)
    kit(140, 28, 82, kg=None, sg=None, hg=-24)
    kit(140, 82, 128, kg=-8, sg=None, hg=-19)
    bassline(140, 28, 128, "upright", -9)
    hook(140, 82, 128, oud, -14)
    stab(28, -10, (38, 45, 50), 0.9, 0.6); stab(82, -9, (38, 45, 51, 54)); stab(101, -15, (43, 50, 55), 0.35)
    # comic 140-275: muffled kit, detuned piano, rain (rain is in the sfx)
    kit(140, 140, 262, kg=-7, sg=-9, hg=-17, muffle=2600)
    bassline(140, 140, 262, "sub", -10)
    hook(140, 140, 262, piano, -11, -0.15, -9)
    stab(140, -11, (38, 45, 50), 0.5, 0.3)
    # vault 305-391: steel percussion, gear ticks on the 16ths
    stab(305, -9, (38, 45, 50, 54), 0.7)
    kit(305, 305, 392, kg=-7, sg=None, hg=None)
    for t, _ in grid(305, 305, 392, SNARE_P):
        drums.add(metal(62, 0.3, 0.09) + 0.6 * snare()[:int(0.3 * SR)], t, -11, 0.1, -10)
    for i, (t, _) in enumerate(grid(305, 276, 392, [(k * 0.25, 0) for k in range(32)])):
        drums.add(metal(98 if i % 4 else 93, 0.05, 0.008), t, -22 if i % 2 else -18, 0.45 if i % 2 else -0.45, -20)
    for t, m in grid(305, 305, 392, [(.5, 74), (1.5, 75), (2.75, 81), (3.5, 78), (4.5, 74), (6.25, 70), (7.5, 69)]):
        keys.add(metal(m, 0.5), t, -17, -0.35, -9)
    bassline(305, 305, 392, "sub", -10)
    hook(305, 305, 392, oud, -15)
    # gold 403-555: full drums, coins, bright oud
    stab(403, -8); stab(454, -15, (43, 50, 55, 59), 0.4); stab(523, -10, (39, 46, 51, 55), 0.4); stab(534, -10, (38, 45, 50, 54))
    kit(403, 403, 556, -6, -8, -16)
    bassline(403, 403, 556, "sub", -9)
    hook(403, 403, 556, bright, -10.5, 0.15, -10)
    hook(403, 480, 556, bright, -19, -0.4, -10, 12)
    for t, _ in grid(403, 403, 556, [(k * 0.5 + 0.25, 0) for k in range(16)]):
        drums.add(metal(rng.integers(103, 110), 0.09, 0.02), t, -24, rng.uniform(-0.7, 0.7), -12)
    pad(T(403), span(403, 480), (62, 66, 69), -30); pad(T(480), span(480, 556), (63, 67, 70), -30)
    # cyber 556-719: arps, crushed hats, saw bass (same grid as gold: 556 is beat 8)
    stab(556, -11)
    kit(403, 556, 720, -6, -9, -18, hat_fn=crushed)
    bassline(403, 556, 720, "saw", -11)
    for i, (t, _) in enumerate(grid(403, 556, 720, [(k * 0.25, 0) for k in range(32)])):
        m = (62, 66, 69, 74, 75, 74, 69, 66)[i % 8] + (12 if i % 16 >= 8 else 0)
        keys.add(synth(m, 0.13, 4200), t, -19, 0.6 * math.sin(i * 0.8), -13)
    hook(403, 556, 720, lambda m, d: synth(m, d, 3000, 0.012), -16, 0.0, -10)
    # 738-795: the drop, everything at once
    stab(738, -6, (38, 45, 50, 54, 57), 1.1)
    stab(767, -13, (39, 46, 51), 0.4)
    kit(738, 738, 796, -5, -7, -15)
    bassline(738, 738, 796, "sub", -8)
    hook(738, 738, 796, bright, -9, 0.1, -10)
    hook(738, 738, 796, lambda m, d: synth(m, d, 2600), -20, -0.2, -10, -12)
    pad(T(738), span(738, 796), (50, 57, 62, 66), -27)
    # 796-822: the hook alone
    hook(738, 796, 823, oud, -10, 0.0, -7)
    # 823-870: intimate
    for f, m, g in ((823, 62, -13), (832.6, 69, -15), (842, 75, -15), (851.8, 74, -14), (861.4, 70, -17)):
        keys.add(pluck(m, 1.4, 0.35), T(f), g, -0.15, -7)
    pad(T(823), span(823, 871), (50, 57, 66), -33, 900)
    # 871-900: suspended on the dominant
    pad(T(871), span(871, 898), (45, 50, 58, 64), -28, 1500)
    for k, f in enumerate((871, 880.6, 885.4, 890.2, 892.6, 895)):
        keys.add(pluck(69, 0.5, 0.4 + 0.08 * k), T(f), -20 + k, 0.2, -9)
    # end card 901-: full warm groove, then the logo A - F# - Eb - D
    kit(901, 901, 962, -6, -8, -17)
    bassline(901, 901, 962, "sub", -9)
    hook(901, 901, 940, oud, -12)
    pad(T(901), span(901, 943), (50, 57, 62, 66), -27)
    pad(T(943), span(943, 981), (45, 55, 61, 64), -28)
    for f, m, d in ((943.0, 69, .55), (952.6, 78, .55), (962.2, 75, .75)):
        keys.add(pluck(m, d + 0.2, 0.9), T(f), -8, 0.0, -9)
        keys.add(bell(m, d, 0.25), T(f), -16, 0.0, -9)
        keys.add(pluck(m - 12, d, 0.6), T(f), -13, -0.2, -10)
        bass.add(bass_note(45, 0.28, "sub"), T(f), -12, 0, -60)
        drums.add(dum(), T(f), -11, 0, -12)
    stab(981, -10, (38, 45, 50, 54), 1.0, 0.7)              # the resolution
    bass.add(bass_note(38, 1.0, "sub") * env(1.0, 0.004, 0.4), T(981), -9, 0, -60)
    drums.add(kick(1.4), T(981), -7, 0, -20)
    for k, m in enumerate((50, 57, 62, 66, 69, 74)):
        keys.add(pluck(m, 1.1, 0.75), T(981) + 0.012 * k, -13, (k - 2.5) * 0.16, -8)
    pad(T(981), span(981, 1018), (50, 57, 62, 66, 74), -29)


# ---------------------------------------------------------------- SFX
sfx = Bus()
big = Bus()                                   # hits that must cut through


def add(x, f, gain, pan=0.0, rev=-16, bus=None):
    (bus or sfx).add(x, T(f), gain, pan, rev)


def impact(f, gain, size=1.0, bright=1.0, pan=0.0):
    """transient + body + tail"""
    add(noise(0.06, 1200, 11000 * bright) * env(0.06, 0.0003, 0.009), f, gain - 4, pan, -12, big)
    d = 0.3 + 0.35 * size
    add(np.tanh(2.6 * drop(d, 260, 48, 0.03) * env(d, 0.001, 0.08 + 0.09 * size)), f, gain - 2, pan, -24, big)
    add(noise(0.25, 220, 2400 * bright) * env(0.25, 0.001, 0.05), f, gain - 5, pan, -12, big)
    d = 0.4 + 1.0 * size
    add(sweep(d, (4000 * bright, 1400, 500, 260), 1.6) * env(d, 0.004, d * 0.22), f, gain - 12, pan, -8, big)


def tick(f, freq, gain, pan=0.0, rev=-15):
    add(noise(0.02, 1800, 10000) * env(0.02, 0.0003, 0.003), f, gain - 2, pan, rev)
    x = osc(0.09, freq) * env(0.09, 0.0006, 0.018) + 0.5 * osc(0.09, freq * 2.37) * env(0.09, 0.0006, 0.008) \
        + 0.4 * osc(0.09, freq * 0.41) * env(0.09, 0.001, 0.022)
    add(x, f, gain, pan, rev)


def whoosh(a, b, freqs, gain, pan=(0, 0), peak=0.75, rev=-14, width=1.1):
    d = span(a, b)
    add(sweep(d, freqs, width) * swell(d, peak, 1.6), a, gain, np.linspace(pan[0], pan[1], int(d * SR)), rev)


def rise(a, b, f0, f1, gain, rev=-14):
    d = span(a, b)
    f = f0 * (f1 / f0) ** (tt(d) / d)
    x = (osc(d, f) + 0.6 * osc(d, f * 1.503) + 0.35 * osc(d, f * 2.01)) / 2 * (0.6 + 0.4 * osc(d, np.linspace(12, 34, len(f))))
    add((x + 0.8 * sweep(d, (f0 * 3, f1 * 3), 0.7)) * (tt(d) / d) ** 1.7 * gate(d, 0.01, 0.015), a, gain, 0, rev)


def paper(f, gain, pan=0.0, bright=1.0):
    d = rng.uniform(0.045, 0.085)
    x = noise(d, 1400 * bright, 9000 * bright)
    am = np.clip(np.sin(2 * np.pi * rng.uniform(38, 80) * tt(d) + rng.uniform(0, 6)), 0, 1) ** 0.6
    add(x * am * env(d, 0.002, d * 0.4), f, gain, pan, -15)


def shimmer(f, d, gain, pan, n=14, lo=3000, hi=9000):
    for k in range(n):
        u = k / max(n - 1, 1)
        x = osc(0.25, lo + (hi - lo) * u * rng.uniform(0.85, 1.1)) * env(0.25, 0.002, 0.05)
        sfx.add(x, T(f) + u * d + rng.uniform(0, 0.008), gain + rng.uniform(-3, 2), pan[0] + (pan[1] - pan[0]) * u, -8)


def buzz(a, b, f0, gain, pan=0.0, flicker=23):
    d = span(a, b)
    x = filt(saw(d, f0) + saw(d, f0 * 1.007), 250, 4500)
    am = (np.sin(2 * np.pi * flicker * tt(d)) > -0.3).astype(float)
    add(x / 2 * uniform_filter1d(am, 96) * gate(d, 0.002, 0.02), a, gain, pan, -18)


def glint(f, m, gain, pan=0.0):
    add(bell(m, 0.8, 0.18), f, gain, pan, -7)
    add(noise(0.25, 7000, 14000) * env(0.25, 0.001, 0.04), f, gain - 6, pan, -8)


def shards(f, n, spread, gain, glassy=True):
    for k in range(n):
        t = T(f) + spread * (k / n) ** 1.6 + rng.uniform(0, 0.01)
        g, pan = gain - 11 * k / n + rng.uniform(-3, 2), rng.uniform(-0.9, 0.9)
        if glassy and k % 2 == 0:
            sfx.add(metal(rng.uniform(96, 112), 0.14, 0.035), t, g - 4, pan, -10)
        sfx.add(noise(0.05, rng.uniform(1500, 3500), 10000) * env(0.05, 0.0004, 0.01), t, g, pan, -13)


def coin(t, gain, pan):
    m = rng.uniform(100, 107)
    for k, dt in enumerate((0, rng.uniform(0.035, 0.06))):
        sfx.add(metal(m + 0.4 * k, 0.22, 0.05), t + dt, gain - 5 * k, pan, -12)


def thunder(f, d, gain):
    am = np.interp(tt(d), np.linspace(0, d, 14), rng.uniform(0.25, 1, 14))
    add(noise(d, 70, 650) * am * env(d, 0.05, d * 0.4), f, gain, -0.3, -8)


def soft_pop(f, freq, gain, pan):
    add(drop(0.16, freq * 0.55, freq, 0.008) * env(0.16, 0.001, 0.03), f, gain, pan, -12)
    add(noise(0.012, 2500, 8000) * env(0.012, 0.0003, 0.003), f, gain - 4, pan, -14)


def heartbeat(out):
    for dt, g in ((0, -13), (0.115, -18)):
        d = 0.16
        x = np.tanh(2 * drop(d, 110, 52, 0.02)) * env(d, 0.004, 0.035)
        i = int(round((T(735) + dt) * SR))
        out[i:i + len(x)] += (x * db(g))[:, None]


def effects():
    # 1-27
    d = span(1, 28)
    add((osc(d, 55) + 0.6 * osc(d, 82.6) + 0.5 * sweep(d, (150, 300, 900), 1.5)) * swell(d, 0.93, 2.2), 1, -15, 0, -14)
    shimmer(8, span(8, 24), -25, (-0.9, 0.9), 22)
    whoosh(4.5, 11.5, (220, 900, 2000), -13, (0, 0), 0.92)                # he comes up into his shades
    add(np.tanh(2 * drop(0.25, 150, 55, 0.03)) * env(0.25, 0.001, 0.07), 11.5, -8, 0, -20)
    add(metal(88, 0.4, 0.09), 11.6, -17, 0.1, -8)
    tick(28, 210, -4)                                                     # light switch
    tick(28.02, 1450, -7)
    impact(28, -5, 1.0, 0.7)
    for i in range(8):                                                    # 45-68 letters
        tick(45 + 2.4 * i, 900 * 2 ** (i / 14) * rng.uniform(0.97, 1.03), -12, -0.5 + i / 7)
    for f, p in ((50, -1), (60, 1), (70, -1), (81, 1)):
        d = 0.17
        add(sweep(d, (900, 3800, 7500), 0.6) * gate(d, 0.004, 0.06), f, -14, np.linspace(-p, p, int(d * SR)))
        add(filt(saw(d, 118), 600, 5000) * env(d, 0.002, 0.04), f, -18, -p * 0.4)
    impact(82, -5, 0.6)
    for i in range(9):                                                    # 83-97 heavier letters
        f = 83 + 1.6 * i
        tick(f, 330 * 2 ** (i / 18), -8, -0.6 + i * 0.15)
        add(drop(0.1, 240, 90, 0.012) * env(0.1, 0.001, 0.025), f, -10, -0.6 + i * 0.15, -18)
    for f, p in ((92, -1), (99, 1), (106, -1)):
        add(noise(0.05, 2500) * env(0.05, 0.0003, 0.008), f, -11, -p * 0.7)
        whoosh(f, f + 6, (1500, 9000, 3000), -9, (-p, p), 0.3, width=0.6)
    add(drop(0.3, 5200, 140, 0.05) * env(0.3, 0.001, 0.09), 118, -11)     # zap
    add(noise(0.12, 2000) * env(0.12, 0.001, 0.025), 118, -13)
    rise(125, 137.5, 300, 2600, -12)
    for i in range(20):
        u = (i / 20) ** 0.7
        add(metal(86 + 22 * u + rng.uniform(-1, 1), 0.08, 0.02), 125 + 12 * u, -25 + 8 * u, rng.uniform(-0.8, 0.8))
    # 140 ink slap
    add(noise(0.14, 250, 5000) * env(0.14, 0.0005, 0.03), 140, -2, 0, -12, big)
    add(np.tanh(2 * drop(0.3, 320, 70, 0.025) * env(0.3, 0.001, 0.08)), 140, -5, 0, -22, big)
    add(sweep(0.3, (2500, 900, 350), 1.0) * env(0.3, 0.002, 0.07), 140, -9, 0, -10, big)
    for i in range(16):                                                   # drops
        f = 140.5 + 5.5 * (i / 16)
        fr = rng.uniform(600, 2200)
        add(drop(0.07, fr * 0.6, fr, 0.012) * env(0.07, 0.002, 0.016), f, rng.uniform(-19, -13), rng.uniform(-0.9, 0.9))
    d = span(146, 149.5)                                                  # tear
    add(noise(d, 900, 8000) * (0.25 + np.repeat(rng.random(int(d * 190) + 1) ** 2, SR // 190 + 1)[:int(d * SR)]) * gate(d, 0.003, 0.02),
        146, -7, 0.2)
    d = span(143, 262)                                                    # rain bed
    rain = 0.5 * noise(d, 1800, 9000) + 0.2 * noise(d, 350, 1500)
    drip = np.zeros(int(d * SR)); drip[rng.integers(0, len(drip), int(d * 260))] = rng.uniform(-1, 1, int(d * 260))
    add((rain + 1.3 * filt(drip, 1200, 7000)) * gate(d, 0.2, 0.3), 143, -22, 0, -20)
    for a in (157, 180):                                                  # shoe swing
        whoosh(a, a + 4, (400, 1400), -20, (-0.2, 0.1))
    for f, freq, g in ((161, 1250, -3), (180, 760, -1)):                  # "tek" then heavier "tak"
        tick(f, freq, g, 0.1)
        add(np.tanh(2 * drop(0.2, 200, 70, 0.02) * env(0.2, 0.001, 0.045 if f == 161 else 0.08)), f, g - 3, 0.1, -20, big)
        add(noise(0.3, 700, 6500) * env(0.3, 0.008, 0.06), f, g - 8, 0.1, -10)   # puddle
        for i in range(9):
            add(drop(0.05, 700, 1900, 0.01) * env(0.05, 0.001, 0.012), f + 0.7 + 4 * rng.random(), -20, rng.uniform(-0.6, 0.8))
    impact(199, -10, 0.4, 1.2)
    shards(199, 70, span(199, 206) + 0.12, -9)
    d = span(207, 227)                                                    # projector rattle + reel
    for i, f in enumerate(np.arange(207, 226.6, 30 / 17)):
        tick(f, 1700 if i % 2 else 1250, -15 + rng.uniform(-2, 1), 0.3 if i % 2 else 0.1)
    add((filt(saw(d, 96), 150, 1800) * 0.5 + sweep(d, (500, 1500, 1800), 0.8)) * (0.65 + 0.35 * osc(d, 8.5)) * gate(d, 0.08, 0.06),
        207, -19, -0.2)
    whoosh(227, 237.6, (300, 900, 3000, 7000), -7, (0.6, 0), 0.93)
    impact(238, -5, 0.7, 0.6)                                             # spotlight
    tick(238, 180, -6)
    thunder(239, 2.0, -12)
    tick(243, 2350, -7, -0.35); tick(245, 2850, -7, 0.35)                 # eyes
    d = 0.36                                                              # angry strings
    x = sum(saw(d, hz(m) * (1 + 0.012 * np.sin(2 * np.pi * 7)), c) for m in (62, 63, 68) for c in (-0.005, 0.006))
    add(filt(x / 4, 250, 5500) * env(d, 0.012, 0.16) * (0.7 + 0.3 * osc(d, 31)), 251, -7, 0, -9)
    whoosh(255, 272, (250, 700, 2500, 8000), -10, (-0.5, 0), 0.96, -30)
    add(drop(0.08, 1500, 420, 0.006) * env(0.08, 0.0005, 0.014), 272, -5, 0, -40, big)   # dry pop
    add(noise(0.012, 2000) * env(0.012, 0.0002, 0.002), 272, -8, 0, -40, big)
    # vault
    f, gap = 276.3, 1.0
    while f < 289.5:                                                      # ratchet slowing
        tick(f, 2100 + rng.uniform(-150, 150), -9, -0.2)
        f += gap; gap *= 1.22
    for f, fr, g in ((291, 520, -4), (291.6, 240, -7)):
        tick(f, fr, g)
    impact(291, -9, 0.4, 0.8)
    d = span(291, 305)
    am = 0.7 + 0.3 * osc(d, 11)
    add((noise(d, 60, 420) + 0.5 * filt(saw(d, 49) + saw(d, 73.5), 90, 700) + 0.3 * sweep(d, (500, 900), 0.6)) * am * gate(d, 0.04, 0.05),
        291, -9, 0, -16)
    impact(305, -3, 1.0)
    add(metal(50, 1.4, 0.45), 305, -11, 0, -8, big)
    for a, fa, fb, p in ((315, 300, 620, -0.5), (319, 700, 420, 0.5), (323, 380, 900, -0.2)):   # servos + slides
        d = span(a, a + 4)
        fq = np.linspace(fa, fb, int(d * SR))
        add((osc(d, fq) + 0.4 * osc(d, fq * 3.01)) * gate(d, 0.008, 0.02), a, -18, p)
        add(sweep(d, (3000, 4800), 0.5) * gate(d, 0.01, 0.04), a, -18, -p)
        tick(a + 4, 480, -9, p)
    for i, f in enumerate(np.arange(327, 350, 2.4)):
        tick(f, 1500 if i % 2 else 1050, -12, 0.5 if i % 2 else -0.5)
    for k, f in enumerate((352, 355, 358)):                               # rings
        whoosh(f - 2.5, f + 3, (500, 2500 + 900 * k, 600), -8, ((-1) ** k * 0.8, -(-1) ** k * 0.8), 0.45)
        add(metal(62 + 7 * k, 0.9, 0.25), f, -12, 0, -8)
    for i in range(14):                                                   # gold bars
        f = 360 + 9 * (i / 14) ** 1.3 + rng.uniform(0, 0.4)
        add(metal(rng.uniform(74, 86), 0.3, 0.06), f, -10 - i * 0.6, rng.uniform(-0.7, 0.7))
        add(drop(0.08, 400, 160, 0.01) * env(0.08, 0.001, 0.02), f, -13 - i * 0.6)
    rise(377, 392, 70, 190, -12)                                          # power-up hum
    add(drop(0.09, 1200, 2600, 0.02) * env(0.09, 0.002, 0.025), 383, -10)
    rise(392, 401, 250, 3600, -10)
    # gold
    impact(403, -1, 1.2, 1.2)
    whoosh(403, 409, (900, 5000, 1800), -7, (-0.9, 0.9), 0.3)
    for i in range(14):
        paper(403 + i * 0.32, -8 - i * 0.4, (-1) ** i * 0.8)
    for i in range(28):
        f = 411 + 7 * i / 27
        paper(f, -10 + rng.uniform(-2, 1), -0.7 + 1.4 * i / 27, 1.2)
        if i % 3 == 0: tick(f, 2600 + 40 * i, -20, -0.7 + 1.4 * i / 27)
    for a, b, g in ((430, 440, -10), (446, 454, -11)):
        whoosh(a, b, (2200, 5000, 3200), g, (-0.4, 0.4), 0.5, width=0.9)
    for f in (446, 450): paper(f, -8, -0.3, 0.8)
    tick(454, 1900, -8)                                                   # "paid"
    for m, dt in ((93, 0), (100, 0.07)):
        sfx.add(bell(m, 0.9, 0.22), T(454) + dt, -8, 0.1, -9)
    whoosh(466, 481, (500, 2200, 4000, 1500), -10, (-0.7, 0.7), 0.4)
    for i in range(36):
        paper(466 + 14 * rng.random(), rng.uniform(-16, -9), rng.uniform(-0.9, 0.9))
    for k, m in enumerate((86, 90, 93)):
        add(metal(m, 0.5, 0.12), 470 + 4 * k, -19, 0.4 * (k - 1))
    f, gap = 480.0, 2.4
    while f < 518:                                                        # riffle
        paper(f, -13 + 6 * max(f - 500, 0) / 18, 0.5 * math.sin(f), 0.9)
        if f > 508: gap = max(gap * 0.86, 0.5)
        f += gap
    whoosh(518, 524, (900, 6000, 2500), -8, (0, 0), 0.35)
    for i in range(30):
        paper(518 + 6 * rng.random(), rng.uniform(-13, -8), rng.uniform(-1, 1))
    for k, f in enumerate((523, 528, 534)):                               # card slams
        impact(f, -5 + 1.5 * (k == 2), 0.35 + 0.3 * k, 1.0, (-0.4, 0.4, 0)[k])
        add(noise(0.09, 600, 4000) * env(0.09, 0.0005, 0.018), f, -5, (-0.4, 0.4, 0)[k], -14, big)
    for i in range(85):
        u = rng.random() ** 0.8
        coin(T(523.5) + u * span(523.5, 550), rng.uniform(-22, -15) - 6 * u, rng.uniform(-0.9, 0.9))
    # cyber
    d = span(556, 570)                                                    # disintegration
    x = filt(rng.standard_normal(int(d * SR)), 500, 9000)
    x = np.repeat(x[::14], 14)[:int(d * SR)]
    grain = np.repeat(rng.random(int(d * 70) + 1) > 0.35, SR // 70 + 1)[:len(x)]
    add(x / np.abs(x).max() * uniform_filter1d(grain.astype(float), 64) * np.linspace(1, 0.1, len(x)) * gate(d, 0.002, 0.03), 556, -8)
    for i in range(26):
        add(osc(0.03, rng.uniform(900, 7000)) * gate(0.03, 0.002, 0.01), 556 + 14 * rng.random() ** 1.3, -19, rng.uniform(-0.9, 0.9))
    d = span(574, 583)
    add((osc(d, np.linspace(500, 1900, int(d * SR))) * 0.6 + sweep(d, (1500, 6000), 0.4)) * gate(d, 0.02, 0.05),
        574, -15, np.linspace(-0.9, 0.9, int(d * SR)))
    for m, dt in ((81, 0), (88, 0.07)):
        sfx.add(bell(m, 0.4, 0.09), T(576) + dt, -9, 0, -10)
    for k, f in enumerate((583, 587, 590.5, 594)):
        whoosh(f, f + 6, (700, 4500, 900), -12, ((-1) ** k, -(-1) ** k), 0.55)
    for i in range(12):                                                   # tiles snap
        tick(598 + 8 * (i / 12), 700 * 2 ** (i / 7), -13 + i * 0.4, rng.uniform(-0.5, 0.5))
    tick(606, 520, -3); impact(606, -11, 0.2)
    whoosh(613, 622.8, (300, 1500, 6000), -9, (0, 0), 0.93)
    add(np.tanh(2 * drop(0.3, 180, 65, 0.03)) * env(0.3, 0.001, 0.07), 623, -6, 0, -18, big)   # lamp thunk
    tick(623, 800, -8)
    d = span(623, 684)
    add((osc(d, 100) * 0.3 + osc(d, 200) * 0.5 + osc(d, 400) * 0.35 + 0.25 * noise(d, 2000, 6000)) * gate(d, 0.05, 0.3), 623, -26)
    for f in (641, 659):                                                  # slide changes
        whoosh(f - 3, f, (900, 2500), -18, (-0.3, 0.3))
        tick(f, 640, -5); tick(f + 2, 900, -9)
    for i, f in enumerate((684, 688, 692, 697, 701, 706)):
        tick(f, 1150 * rng.uniform(0.85, 1.2), -8, rng.uniform(-0.3, 0.3))
        add(drop(0.06, 350, 150, 0.01) * env(0.06, 0.001, 0.015), f, -12)
    tick(717, 420, -2); impact(717, -9, 0.3)                              # ENTER
    add(bell(81, 0.5, 0.1), 717, -13)
    for c in range(5):                                                    # split-flap
        for f in np.arange(720 + c * 0.35, 728.5 + c * 0.9, 1.15):
            tick(f, 1500 + 260 * c + rng.uniform(-100, 100), -17, -0.6 + 0.3 * c, -20)
    d = span(732, 733.4)
    add(osc(d, np.linspace(420, 40, int(d * SR))) * gate(d, 0.002, 0.008), 732, -9)        # power cut
    # the big one
    impact(738, 1, 1.6, 1.3)
    add(noise(0.5, 120, 9000) * env(0.5, 0.001, 0.09), 738, -5, 0, -10, big)
    for m, p in ((74, -0.5), (81, 0.5), (87.3, 0)):                       # chrome
        add(metal(m, 1.8, 0.6), 738, -11, p, -7, big)
    for i in range(90):                                                   # embers
        u = rng.random()
        add(noise(0.01, 3000, 11000) * env(0.01, 0.0003, 0.002), 741 + 40 * u, rng.uniform(-20, -13) - 9 * u, rng.uniform(-1, 1))
    for f, b, p in ((752, 754.2, -0.5), (755, 757.2, 0.5), (758, 764, 0)):
        buzz(f, b, 147 if p else 220, -13, p)
        tick(f, 3100, -14, p)
    whoosh(762.5, 767, (400, 2000, 7000), -7, (-0.6, 0.6), 0.85)
    for i, f in enumerate(np.arange(767, 792, 1.3)):                      # reels spinning
        tick(f, 1900 + 200 * (i % 3), -19 - 4 * (f - 767) / 25, 0.5 * math.sin(i))
    d = span(767, 792)
    add(sweep(d, (1800, 1500, 700), 0.8) * (0.6 + 0.4 * osc(d, 21)) * gate(d, 0.03, 0.2), 767, -19)
    for k, f in enumerate((770, 775, 781, 786, 792)):
        tick(f, 340 + 40 * k, -4, -0.6 + 0.3 * k)
        add(np.tanh(2 * drop(0.18, 210, 75, 0.018)) * env(0.18, 0.001, 0.04), f, -8, -0.6 + 0.3 * k, -18, big)
    add(bell(86, 0.6, 0.15), 792, -12)
    glint(796, 98, -7, 0.3)
    glint(808, 105, -14, -0.3)
    whoosh(815, 822.5, (5000, 1500, 250), -8, (0, 0), 0.75)
    d = span(816, 828)
    add((sweep(d, (2500, 4200, 3600), 0.5) + 0.3 * osc(d, hz(93) * (1 + 0.004 * np.sin(2 * np.pi * 5 * tt(d))))) * swell(d, 0.45, 1.5),
        816, -19, 0.2, -7)
    for i in range(14):                                                   # engraving
        f = 826 + 1.7 * i
        add(noise(0.035, 4000, 12000) * env(0.035, 0.0003, 0.007), f, -13 + rng.uniform(-2, 1), -0.5 + i / 13, -12)
        add(osc(0.1, rng.uniform(4200, 7800)) * env(0.1, 0.0006, 0.018), f, -18, -0.5 + i / 13, -9)
    shimmer(856, span(856, 868), -24, (-0.7, 0.7), 16, 4000, 9500)
    whoosh(871, 880, (350, 2400, 700), -10, (-0.8, 0.8), 0.5)
    add(drop(0.09, 1200, 2600, 0.02) * env(0.09, 0.002, 0.025), 891, -10)
    # end card
    add(np.tanh(2 * drop(0.35, 170, 62, 0.03)) * env(0.35, 0.002, 0.09), 901, -3, 0, -16, big)   # warm lamp
    tick(901, 620, -6)
    glint(901, 86, -13)
    for i, f in enumerate((902, 905, 908)):
        buzz(f, f + 1.8 + i, 294, -15, -0.3 + 0.3 * i)
    for i in range(10):
        soft_pop(906 + 1.2 * i, hz((74, 75, 78, 79, 81, 82, 84, 86, 87, 90)[i]), -12, -0.5 + i / 9)
    for i, f in enumerate((930, 934, 938, 942)):
        soft_pop(f, hz((57, 62, 66, 69)[i]), -9, -0.45 + 0.3 * i)
        add(noise(0.09, 500, 2500) * env(0.09, 0.004, 0.025), f, -17, -0.45 + 0.3 * i)
    soft_pop(956, 520, -6, 0)
    add(noise(0.05, 900, 5000) * env(0.05, 0.001, 0.01), 956, -10)
    whoosh(970, 980.5, (1800, 3800, 2600), -19, (0.7, 0.0), 0.6, width=0.7)
    add(noise(0.014, 2500, 11000) * env(0.014, 0.0002, 0.0025), 981, 0, 0, -16, big)       # click
    add(osc(0.05, 2300) * env(0.05, 0.0004, 0.008) + 0.7 * drop(0.05, 500, 180, 0.008) * env(0.05, 0.0005, 0.012), 981, -3, 0, -16, big)
    for k, m in enumerate((86, 90, 93, 98)):                              # success chime
        big.add(bell(m, 1.3, 0.38), T(981) + 0.045 + 0.055 * k, -8 - 0.5 * k, (k - 1.5) * 0.25, -6)
    for f, m, p in ((987, 105, -0.6), (992, 110, 0.6), (997, 102, 0.2), (1003, 112, -0.3), (1009, 107, 0.5)):
        add(bell(m, 0.3, 0.06), f, -22 - (f - 987) * 0.25, p, -6)


# ---------------------------------------------------------------- mix and master
def curve(points):                            # (frame, gain) breakpoints
    f, g = zip(*points)
    return np.interp(np.arange(N) / SR, [T(x) for x in f], g)[:, None]


def mute(breaks):                             # 1 everywhere, `floor` inside each [a, b)
    pts = [(1, 1)]
    for a, b, floor in breaks:
        pts += [(a - 1.5, 1), (a, floor), (b - 0.15, floor), (b, 1)]
    return curve(pts + [(1021, 1)])


def duck(times, depth, tau, attack=0.004):
    g = np.zeros(N)
    n = int(6 * tau * SR)
    shape = np.r_[np.linspace(0, 1, int(attack * SR)), np.exp(-tt(6 * tau) / tau)]
    for t in times:
        i = max(int((t - attack) * SR), 0)
        m = min(len(shape), N - i)
        g[i:i + m] = np.maximum(g[i:i + m], shape[:m])
    return db(-depth * g)[:, None]


def loudness(x):
    """integrated LUFS, BS.1770"""
    y = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585], x, axis=0)
    y = lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], y, axis=0)
    w, h = int(0.4 * SR), int(0.1 * SR)
    p = np.array([np.sum(np.mean(y[i:i + w] ** 2, axis=0)) for i in range(0, len(y) - w + 1, h)])
    l = -0.691 + 10 * np.log10(p + 1e-12)
    g = l > -70
    g &= l > -0.691 + 10 * np.log10(p[g].mean()) - 10
    return -0.691 + 10 * np.log10(p[g].mean())


def true_peak(x):                             # per sample, 4x oversampled
    up = np.abs(resample_poly(x, 4, 1, axis=0)).max(1)
    return up[:len(x) * 4].reshape(len(x), 4).max(1)


def limit(x, ceil_db):
    """look-ahead brickwall: gain is held over 3 ms each side, then smoothed, plus a slow release"""
    need = np.minimum(1, db(ceil_db) / (true_peak(x) + 1e-9))
    w = int(0.003 * SR)
    g = minimum_filter1d(need, 2 * w + 1)
    a = math.exp(-1 / (0.06 * SR))            # release
    r = 1 - g
    out = np.empty_like(r); v = 0.0
    for i, s in enumerate(r.tolist()):
        v = s if s > v * a else v * a
        out[i] = v
    g = uniform_filter1d(1 - out, w)
    return x * np.minimum(g, need)[:, None]


def mix(stems=False):
    music(); effects()
    # sidechain from the kick, ducking under the big hits, breaks before the world changes
    side = duck(KICKS, 9, 0.11)
    bass.dry *= side; keys.dry *= duck(KICKS, 3, 0.11)
    hits = duck([T(f) for f in (28, 82, 140, 161, 180, 238, 305, 403, 523, 528, 534, 738, 901, 981)], 6, 0.16)
    breaks = mute([(129, 140, 0.0), (262, 276, 0.0), (392, 403, 0.0), (720, 738, 0.0)])
    for b in (drums, bass, keys):
        b.dry *= hits * breaks; b.send *= hits * breaks
    music_dry = drums.dry * db(-1) + bass.dry * db(-2) + keys.dry
    music_send = drums.send + keys.send
    fx_dry, fx_send = sfx.dry + big.dry, sfx.send + big.send
    wet = reverb(music_send * db(-1) + fx_send) * db(-3)
    wet *= mute([(137, 140, 0.25), (273.5, 276, 0.15), (401.5, 403, 0.2)])
    x = music_dry * db(-2) + fx_dry * db(1) + wet
    x = filt(x, 32)
    x = x - 0.3 * filt(x, None, 120, 1)                                  # keep the low end out of the mud
    # black-out 733-737: cut everything, tails too; only the heartbeat
    x *= curve([(1, 1), (733, 1), (733.5, 0.004), (737.8, 0.004), (737.97, 1), (1021, 1)])
    # loop point: starts from silence, ends in silence
    x *= curve([(1, 0), (1.2, 1), (996, 1), (1008, 0.35), (1017, 0.04), (1020.5, 0), (1021, 0)])
    hb = np.zeros((N, 2)); heartbeat(hb)
    x += hb
    gain = -13.0 - loudness(x)
    for _ in range(4):                        # soft clip for density, limit, give back what they ate
        y = x * db(gain)
        y = np.where(np.abs(y) < 0.6, y, np.sign(y) * (0.6 + 0.4 * np.tanh((np.abs(y) - 0.6) / 0.4)))
        y = limit(y, -1.5)
        gain += -13.0 - loudness(y)
    if stems:
        return y, {"music": music_dry, "sfx": fx_dry}
    return y, None


def write_wav(path, x):
    pcm = x + (rng.random(x.shape) - rng.random(x.shape)) / 32768
    pcm[-48:] = 0
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(np.round(np.clip(pcm, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    y, stems = mix("--stems" in sys.argv)
    write_wav(sys.argv[1], y)
    if stems:
        for k, v in stems.items():
            write_wav(f"{sys.argv[1][:-4]}_{k}.wav", v * 0.5)
    tp = 20 * math.log10(true_peak(y).max())
    assert len(y) == N and tp <= -1.0, (len(y), tp)
    print(f"SOUND {sys.argv[1]} {len(y) / SR:.3f}s lufs={loudness(y):.2f} truepeak={tp:.2f}dBTP")

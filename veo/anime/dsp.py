"""Soundtrack (music + SFX, no voice) for the 34 s Zado film: 1020 frames at 30 fps, 93.75 BPM.

python3 sound.py OUT.wav [--stems]      48 kHz 16-bit stereo, numpy + scipy only, fixed seed.
"""
import os
import math, sys, wave
import numpy as np
from scipy.signal import butter, lfilter, sosfilt, fftconvolve, resample_poly
from scipy.ndimage import minimum_filter1d, uniform_filter1d

SR, FPS = 48000, 30
N = int(float(os.environ.get("LEN", 35)) * SR)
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

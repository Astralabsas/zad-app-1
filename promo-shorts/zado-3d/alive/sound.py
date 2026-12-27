"""Sound for «كلها مرتّبة»: SFX, music and voice mixed to a 48 kHz stereo wav. numpy only, fixed seed.

python3 sound.py OUT.wav
assemble.sh also imports this file for the timeline and the word timings.
"""
import json, math, os, sys, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SR, FPS = 48000, 30

# ---------------------------------------------------------------- timeline: same formulas as scene.py (which imports bpy)
_V = json.load(open(os.path.join(HERE, "voice.json")))
L1, L2 = len(_V["a1"]) // 2, len(_V["a2"]) // 2
LAND = 13
LIFT = 66
TALK1 = 88
SNAP = TALK1 + L1 + 14
CUT_B, CUT_C = 44, SNAP + 3
STACK = SNAP + 26
TALK2 = SNAP + 14
DROP = TALK2 + L2 + 3
END = DROP + 40

N = round(END / FPS * SR)
T = lambda f: (f - 1) / FPS          # frame 1 is shown at t = 0

# ---------------------------------------------------------------- captions: text and word starts
LINES = (("a1", TALK1, "فواتير البيت؟"), ("a2", TALK2, "عندي كلها مرتّبة."))
# word starts in seconds inside each take, read off its energy envelope: {take: (take length, starts)}
_WORDS = {"a1": (0.90, (0.0, 0.66)), "a2": (1.21, (0.0, 0.31, 0.62))}


def load_voice(name):
    w = wave.open(os.path.join(HERE, "vo", name + ".wav"))
    assert w.getsampwidth() == 2 and w.getframerate() == SR, "voice must be 16-bit 48 kHz"
    x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768
    return x.reshape(-1, w.getnchannels()).mean(axis=1)


def word_times():
    """[(line start s, line end s, words, [word start s])]"""
    out = []
    for name, frame, text in LINES:
        dur, words = len(load_voice(name)) / SR, text.split()
        known = _WORDS.get(name)
        if known and abs(known[0] - dur) < 0.05 and len(known[1]) == len(words):
            starts = known[1]
        else:   # a new take: share the time by letter count
            n = np.array([len(w) for w in words], float)
            starts = np.r_[0, np.cumsum(n)[:-1]] / n.sum() * dur
        out.append((T(frame), T(frame) + dur, words, [T(frame) + float(s) for s in starts]))
    return out


# ---------------------------------------------------------------- DSP tools
rng = np.random.default_rng(20)
tt = lambda d: np.arange(int(d * SR)) / SR
db = lambda v: 10 ** (v / 20)


def filt(x, lo=None, hi=None, order=4):
    """zero-phase Butterworth-shaped band limit, done in the frequency domain"""
    n = len(x) + 4096
    X, f = np.fft.rfft(x, n), np.fft.rfftfreq(n, 1 / SR)
    g = np.ones_like(f)
    if lo: g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
    if hi: g *= 1 / np.sqrt(1 + (f / hi) ** (2 * order))
    return np.fft.irfft(X * g, n)[:len(x)]


def noise(d, lo=None, hi=None):
    x = filt(rng.standard_normal(int(d * SR)), lo, hi)
    return x / (np.abs(x).max() + 1e-9)


def sweep(d, freqs, width=0.8):
    """noise through a band-pass whose centre moves along `freqs` (evenly spaced over d)"""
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
    return np.minimum(t / max(a, 1e-4), 1) * np.exp(-np.maximum(t - a, 0) / decay) * np.minimum((d - t) / 0.008, 1)


def swell(d, peak, sharp=2.0):   # rises to 1 at `peak` seconds, falls after
    t = tt(d)
    return np.where(t < peak, (t / peak) ** sharp, (np.clip(1 - (t - peak) / (d - peak), 0, 1)) ** 2.5)


def sine(d, f):   # f: number or per-sample array
    ph = np.cumsum(np.broadcast_to(f, tt(d).shape)) / SR
    return np.sin(2 * np.pi * ph)


class Bus:
    def __init__(self):
        self.dry, self.send = np.zeros((N, 2)), np.zeros((N, 2))

    def add(self, x, t, gain=0.0, pan=0.0, rev=-18.0):
        i = int(round(t * SR))
        if i < 0: x, i = x[-i:], 0
        x = x[:max(N - i, 0)]
        a = (pan + 1) * math.pi / 4
        s = np.stack([x * math.cos(a), x * math.sin(a)], 1) * db(gain) * math.sqrt(2)
        self.dry[i:i + len(x)] += s
        self.send[i:i + len(x)] += s * db(rev)


def reverb(x):
    """small hall: 18 ms pre-delay, about 1.1 s tail, decorrelated left and right"""
    d, out = 1.2, np.zeros((N, 2))
    r = np.random.default_rng(5)
    for c in range(2):
        ir = filt(r.standard_normal(int(d * SR)) * np.exp(-6.9 * tt(d) / 1.1), 220, 6000, 2)
        ir[:int(0.018 * SR)] = 0
        for k, ms in enumerate((7, 11, 17, 23)):
            ir[int((ms + c * 1.7) * SR / 1000)] += 2.2 * 0.7 ** k
        ir /= np.sqrt(np.sum(ir ** 2))
        n = N + len(ir)
        out[:, c] = np.fft.irfft(np.fft.rfft(x[:, c], n) * np.fft.rfft(ir, n), n)[:N]
    return out


# ---------------------------------------------------------------- SFX: one function per visible action
def fall(b):
    d = T(LAND)                                    # from the first frame to the floor
    x = sweep(d, (2600, 1500, 800, 320), 1.3) * swell(d + 1e-6, d * 0.93, 1.6)
    b.add(x, 0, -9, rev=-22)
    b.add(sine(d, np.linspace(1150, 330, len(tt(d)))) * swell(d + 1e-6, d * 0.85, 1.2), 0, -24)   # cartoon whistle


def landing(b):
    t = T(LAND)
    b.add(noise(0.05, 900, 7000) * env(0.05, 0.001, 0.008), t, -9)                                  # contact
    b.add(sine(0.35, 75 + 120 * np.exp(-tt(0.35) / 0.028)) * env(0.35, 0.002, 0.085), t, -4, rev=-16)   # body
    b.add(noise(0.22, 90, 650) * env(0.22, 0.002, 0.045), t, -9, rev=-14)
    b.add(sine(0.9, 44 + 30 * np.exp(-tt(0.9) / 0.09)) * env(0.9, 0.012, 0.24), t, -6, rev=-60)     # sub tail
    bo = 300 + 190 * np.sin(np.minimum(tt(0.3) / 0.16, 1) * np.pi * 0.5) + 35 * np.sin(2 * np.pi * 15 * tt(0.3))
    b.add(sine(0.3, bo) * env(0.3, 0.01, 0.075), t + 0.055, -18, rev=-14)                           # the cute bounce
    for i in range(14):                                                                              # gold flecks
        f = rng.uniform(3200, 8200)
        b.add(sine(0.12, f) * env(0.12, 0.001, 0.022), t + 0.02 + rng.uniform(0, 0.34), rng.uniform(-36, -28), rng.uniform(-0.8, 0.8), -10)


def paper(b, t, gain, pan, bright=1.0, rev=-16):
    d = rng.uniform(0.045, 0.085)
    x = noise(d, 1400 * bright, 8500 * bright)
    am = np.clip(np.sin(2 * np.pi * rng.uniform(38, 80) * tt(d) + rng.uniform(0, 6)), 0, 1) ** 0.6
    b.add(x * am[:len(x)] * env(d, 0.004, d * 0.4), t, gain, pan, rev)


def flutter(b):
    for i in range(46):                            # bills already in the air, a gust when he lands, then they settle
        t = rng.uniform(0.0, 1.9)
        near = math.exp(-((t - 0.62) / 0.42) ** 2)
        paper(b, t, -30 + 11 * near + rng.uniform(-4, 2), rng.uniform(-0.9, 0.9), rng.uniform(0.7, 1.2))
    for i in range(16):                            # a faint drift while they hang there
        paper(b, rng.uniform(1.9, T(SNAP) - 0.6), rng.uniform(-37, -32), rng.uniform(-0.9, 0.9), 0.8)


def eyes(b):
    for f, hz, pan in ((45.5, 2350, -0.35), (58, 2850, 0.35)):   # middle of each glance ramp in act()
        x = (sine(0.07, hz) + 0.5 * sine(0.07, hz * 2.71)) * env(0.07, 0.001, 0.012)
        b.add(x, T(f), -16, pan, -14)
        b.add(noise(0.012, 3000, 9000) * env(0.012, 0.0005, 0.003), T(f), -20, pan)


def clack(b, t, gain, hz, pan):
    b.add(noise(0.03, 1500, 9000) * env(0.03, 0.0004, 0.004), t, gain - 3, pan)
    x = sine(0.14, hz) * env(0.14, 0.001, 0.022) + 0.6 * sine(0.14, hz * 1.73) * env(0.14, 0.001, 0.013)
    b.add(x + 0.5 * sine(0.14, hz * 0.31) * env(0.14, 0.001, 0.03), t, gain, pan, -15)


def shades_up(b):
    d = T(LIFT + 11) - T(LIFT)                     # the hand travels to the shades
    b.add(noise(d, 500, 2600) * swell(d + 1e-6, d * 0.6, 1.5)[:len(tt(d))], T(LIFT), -27, -0.45)
    d = T(82) - T(LIFT + 13)                       # back() first reaches 1 at LIFT+16
    b.add(sweep(d, (900, 2200, 4600), 0.7) * swell(d + 1e-6, d * 0.8, 1.3), T(LIFT + 13), -17, -0.3)
    clack(b, T(LIFT + 16), -12, 1750, -0.3)
    d = T(LIFT + 37) - T(LIFT + 25)                # hand goes back down
    b.add(noise(d, 350, 1800) * swell(d + 1e-6, d * 0.45, 1.5)[:len(tt(d))], T(LIFT + 25), -30, -0.45)


def arm_throw(b):
    t = T(SNAP)
    clack(b, t, -13, 2500, 0.25)                   # the snap itself
    b.add(sweep(0.42, (350, 1100, 3800, 5200, 2600), 1.2) * swell(0.42, 0.14, 1.4), t, -6, 0.35, -14)
    b.add(noise(0.3, 120, 500) * swell(0.3, 0.10, 1.5), t, -13, 0.3)


def stacking(b):
    t0, t1, n = T(SNAP + 3), T(STACK) - 0.025, 26
    for k in range(n):                             # u ** 0.55: the gaps keep shrinking
        u = k / (n - 1)
        t = t0 + (t1 - t0) * u ** 0.55
        paper(b, t, -19 + 9 * u + rng.uniform(-1.5, 1.5), (-1) ** k * 0.55 * (1 - u) + 0.25 * u, 0.8 + 0.6 * u)
        b.add(noise(0.014, 2000 + 1500 * u, 9000) * env(0.014, 0.0005, 0.003), t, -22 + 8 * u, 0.25 * u)


def stack_thump(b):
    t = T(STACK)
    b.add(noise(0.09, 500, 5000) * env(0.09, 0.001, 0.016), t, -6, 0.25, -14)
    b.add(sine(0.4, 68 + 95 * np.exp(-tt(0.4) / 0.025)) * env(0.4, 0.002, 0.085), t, -4, 0.15, -18)
    b.add(noise(0.2, 110, 900) * env(0.2, 0.002, 0.038), t, -8, 0.2, -16)
    for i in range(4):
        paper(b, t + 0.035 + 0.028 * i, -24 - 3 * i, 0.25 + rng.uniform(-0.2, 0.2))


def shades_down(b):
    d = T(DROP + 4) - T(DROP)
    b.add(sweep(d, (4200, 2000, 1000), 0.7) * swell(d + 1e-6, d * 0.8, 1.3), T(DROP), -20, -0.15)
    clack(b, T(DROP + 4), -8, 1450, -0.1)
    clack(b, T(DROP + 9), -21, 1900, -0.1)         # the small bounce on the nose


def sting(b):
    t = T(DROP + 5)
    for i, m in enumerate((74, 78, 81, 86, 88)):   # D5 F#5 A5 D6 E6
        f = 440 * 2 ** ((m - 69) / 12)
        x = sum(a * sine(1.1, f * r * (1 + 0.0015 * j)) * env(1.1, 0.008, 0.45 / r ** 0.7)
                for j, (r, a) in enumerate(((1, 1.0), (1.003, 0.7), (2.76, 0.18))))
        b.add(x, t + 0.042 * i, -26, (i - 2) * 0.3, -7)
    b.add(noise(1.0, 6000, 13000) * swell(1.0, 0.2, 1.2) * (0.6 + 0.4 * sine(1.0, 13)), t, -33, 0, -8)


SFX = (fall, landing, flutter, eyes, shades_up, arm_throw, stacking, stack_thump, shades_down, sting)


# ---------------------------------------------------------------- music: frame drum and a plucked oud, D Hijaz opening into D major
def pluck(midi, d, bright=0.5):
    f = 440 * 2 ** ((midi - 69) / 12)
    P = int(SR / f)
    n = int(d * SR * 1.05) + P
    y = np.zeros(n)
    y[:P] = filt(rng.uniform(-1, 1, P), None, 1200 + 5000 * bright, 1)
    y[:P] -= y[:P].mean()
    g = 0.001 ** (1 / (f * d * 1.3))
    for i in range(P, n, P - 1):                   # Karplus-Strong, one period at a time
        j = min(i + P - 1, n)
        y[i:j] = g * 0.5 * (y[i - P:j - P] + y[i - P + 1:j - P + 1])
    y = np.interp(tt(d) * SR * (f * (P - 0.5) / SR), np.arange(n), y)   # fine tune
    y = filt(y, 90, 5200, 2) + 0.25 * filt(y, 180, 420, 2)                # pear-shaped body
    return y / (np.abs(y).max() + 1e-9) * env(d, 0.002, d * 0.6)


def dum(b, t, gain):
    x = sine(0.45, 78 + 45 * np.exp(-tt(0.45) / 0.03)) * env(0.45, 0.003, 0.13)
    x = x + 0.25 * sine(0.45, 172) * env(0.45, 0.002, 0.05) + 0.2 * noise(0.45, 80, 900) * env(0.45, 0.001, 0.02)
    b.add(x, t, gain, -0.1, -13)


def tak(b, t, gain, pan=0.25):
    x = noise(0.12, 1800, 7500) * env(0.12, 0.001, 0.022) + 0.5 * sine(0.12, 640) * env(0.12, 0.001, 0.018)
    b.add(x, t, gain, pan, -12)


def pad(b, t, d, notes, gain):
    for k, m in enumerate(notes):
        f = 440 * 2 ** ((m - 69) / 12)
        x = sum(sine(d, f * h * (1 + dt)) / h ** 2 for h in (1, 2, 3) for dt in (-0.002, 0.002))
        e = np.minimum(tt(d) / 0.25, 1) * np.minimum((d - tt(d)) / 0.5, 1)
        b.add(x * e, t, gain, (k - (len(notes) - 1) / 2) * 0.35, -9)


def music():
    before, after = Bus(), Bus()
    s = T(SNAP)
    beat = (T(DROP + 4) - s) / 3                   # the grid hits the snap and the shades landing (about 95 bpm)
    at = lambda k: s + k * beat
    # tension: sparse drum, Hijaz steps that climb and do not resolve
    pad(before, T(LAND), at(-0.8) - T(LAND), (38, 45), -31)
    for k, m, g in ((-6, 50, -12), (-5.5, 62, -16), (-4.5, 63, -17), (-4, 66, -15), (-3.5, 63, -18), (-3, 62, -15),
                    (-2.5, 50, -15), (-2, 67, -15), (-1.5, 69, -14), (-1, 70, -13)):
        if at(k) >= T(LAND) - 0.02:
            before.add(pluck(m, 0.9, 0.45), at(k), g, 0.2 if m > 55 else -0.2, -11)
    for k in (-6, -4, -2.5):
        dum(before, max(at(k), T(LAND)), -13)
    for k in (-5, -3.25, -3, -1.75):
        tak(before, at(k), -22)
    # the breath before the snap
    i0, i1 = int((s - 0.42) * SR), int((s - 0.24) * SR)
    g = np.ones(N); g[i0:i1] = np.linspace(1, 0, i1 - i0) ** 2; g[i1:] = 0
    before.dry *= g[:, None]; before.send *= g[:, None]
    # the lift: D major, khaleeji-style skipping drum, the oud answers upward
    for k, g in ((0, -9), (1.25, -14), (2, -11), (3, -9)):
        dum(after, at(k), g)
    for k, g in ((0.5, -19), (0.75, -17), (1.5, -18), (1.75, -22), (2.5, -18), (2.75, -16)):
        tak(after, at(k), g)
    for k, m, g in ((0, 50, -11), (0, 57, -15), (0.5, 66, -15), (0.75, 69, -15), (1, 74, -13), (1.5, 73, -17),
                    (1.75, 71, -16), (2, 55, -13), (2, 71, -14), (2.5, 73, -15), (2.75, 76, -16),
                    (3, 50, -10), (3.04, 57, -13), (3.08, 62, -13), (3.12, 66, -13), (3.16, 74, -13)):
        after.add(pluck(m, 1.6 if k >= 3 else 0.9, 0.6), at(k), g, 0.25 if m > 62 else -0.2, -10)
    pad(after, at(0), at(2) - at(0) + 0.2, (50, 57, 66), -29)
    pad(after, at(2), at(3) - at(2) + 0.2, (43, 59, 67), -29)
    pad(after, at(3), N / SR - at(3), (50, 57, 66, 76), -28)
    before.dry += after.dry; before.send += after.send
    return before


# ---------------------------------------------------------------- mix and master
def voice_track():
    v = np.zeros(N)
    for name, frame, _ in LINES:
        x = filt(load_voice(name), 85, None, 2)
        x += 0.22 * filt(x, 2200, 6000, 2)         # a little presence
        e = np.sqrt(filt(x ** 2, None, 25, 2).clip(1e-8))
        ref = np.sqrt(np.mean(x[e > e.max() * 0.2] ** 2))
        x *= np.minimum((e / ref).clip(0.3) ** -0.25, 1.35) * db(-15) / ref   # gentle leveller, both takes alike
        x[:240] *= np.linspace(0, 1, 240); x[-480:] *= np.linspace(1, 0, 480)
        i = int(round(T(frame) * SR))
        v[i:i + len(x)] += x[:N - i]
    return v


def duck_curve(depth):
    """gain that dips while a line is spoken: down 80 ms early, back up over 300 ms"""
    t, g = np.arange(N) / SR, np.zeros(N)
    for a, b, _, _ in word_times():
        g = np.maximum(g, np.clip(np.minimum((t - a + 0.12) / 0.08, (b + 0.30 - t) / 0.30), 0, 1))
    return db(-depth * g)[:, None]


def loudness(x):
    """integrated LUFS, ITU-R BS.1770 (K weighting applied in the frequency domain)"""
    n = len(x) + SR
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(n, 1 / SR) / SR)
    k = ((1.53512485958697 - 2.69169618940638 * z + 1.19839281085285 * z * z) / (1 - 1.69065929318241 * z + 0.73248077421585 * z * z)
         * (1 - 2 * z + z * z) / (1 - 1.99004745483398 * z + 0.99007225036621 * z * z))
    y = np.fft.irfft(np.fft.rfft(x, n, axis=0) * k[:, None], n, axis=0)[:len(x)]
    w, h = int(0.4 * SR), int(0.1 * SR)
    p = np.array([np.sum(np.mean(y[i:i + w] ** 2, axis=0)) for i in range(0, len(y) - w + 1, h)])
    l = -0.691 + 10 * np.log10(p + 1e-12)
    g = l > -70
    g &= l > -0.691 + 10 * np.log10(p[g].mean()) - 10
    return -0.691 + 10 * np.log10(p[g].mean())


def true_peak(x):   # per sample, from 4x oversampling
    n = len(x)
    up = np.stack([np.abs(np.fft.irfft(np.fft.rfft(x[:, c]), 4 * n) * 4) for c in range(2)], 1).max(1)
    return up.reshape(n, 4).max(1)


def limit(x, ceil_db):
    need = np.minimum(1, db(ceil_db) / (true_peak(x) + 1e-9))
    w = int(0.004 * SR)

    def slide_min(a, r):
        out = a.copy()
        s = 1
        while s <= r:                              # doubling steps cover the whole window
            out = np.minimum(out, np.minimum(np.r_[out[s:], np.ones(s)], np.r_[np.ones(s), out[:-s]]))
            s *= 2
        return out

    g = slide_min(need, 2 * w)
    g = np.convolve(np.pad(g, w, mode="edge"), np.ones(2 * w + 1) / (2 * w + 1), "valid")
    return x * g[:, None]


def sfx_bus(funcs=SFX):
    b = Bus()
    for f in funcs:
        f(b)
    return b


def mix():
    sfx, mus, v = sfx_bus(), music(), voice_track()
    duck_m, duck_s = duck_curve(10), duck_curve(4)
    voice = np.stack([v, v], 1)
    wet = reverb(sfx.send * duck_s + mus.send * duck_m * db(2) + voice * db(-24))
    x = voice + sfx.dry * duck_s + mus.dry * duck_m * db(2) + wet * db(-3)
    x = np.stack([filt(x[:, c], 28, None, 2) for c in range(2)], 1)
    x[:96] *= np.linspace(0, 1, 96)[:, None]
    fade = int(0.35 * SR)
    x[-fade:] *= (np.linspace(1, 0, fade) ** 1.5)[:, None]
    gain = -16.0 - loudness(x)
    for _ in range(3):                             # the limiter eats a little loudness: give it back
        y = limit(x * db(gain), -2.3)              # margin for the AAC encoder
        gain += -16.0 - loudness(y)
    return y


def write_wav(path, x):
    pcm = np.clip(x + (rng.random(x.shape) - rng.random(x.shape)) / 32768, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(np.round(pcm * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    y = mix()
    write_wav(sys.argv[1], y)
    print(f"SOUND {sys.argv[1]} {len(y) / SR:.3f}s lufs={loudness(y):.2f} truepeak={20 * math.log10(true_peak(y).max()):.2f}dBTP "
          f"LAND={LAND} SNAP={SNAP} TALK2={TALK2} STACK={STACK} DROP={DROP} END={END}")

"""The original score and sound of the anime short, made from nothing but numbers (numpy + scipy).

usage: score.py OUT.wav   writes 48 kHz stereo, locked to the cut list below (seconds).
Oud and harp are plucked strings (Karplus-Strong), the orchestra is a detuned ensemble, wind and sand are shaped noise.
"""
import sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR, LEN = 48000, 33.0
CUT = {"eye": 0.0, "storm": 3.0, "find": 7.0, "drop": 10.0, "rise": 13.0, "threads": 18.0, "house": 22.0, "home": 25.0, "end": 28.0}
rng = np.random.default_rng(7)
N = int(SR * LEN)
mix = {k: np.zeros((N, 2)) for k in ("dry", "hall")}  # hall = goes through the reverb
NOTE = {n: i for i, n in enumerate("C Db D Eb E F Gb G Ab A Bb B".split())}


def hz(name):
    return 440.0 * 2 ** ((NOTE[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


def band(x, lo=None, hi=None, order=2):
    if lo:
        x = sosfilt(butter(order, lo, "hp", fs=SR, output="sos"), x)
    if hi:
        x = sosfilt(butter(order, min(hi, SR * 0.45), "lp", fs=SR, output="sos"), x)
    return x


def put(x, t, vol, pan=0.0, hall=0.5):
    """Place a mono sound at t seconds; pan -1..1; hall = share sent to the reverb."""
    i = int(t * SR)
    if i >= N:
        return
    x = x[: N - i] * vol
    a = (pan + 1) * np.pi / 4
    st = np.stack([x * np.cos(a), x * np.sin(a)], 1)
    mix["dry"][i:i + len(x)] += st * (1 - 0.35 * hall)
    mix["hall"][i:i + len(x)] += st * hall


def pluck(f, dur, bright=0.5, damp=0.996, pos=0.18):
    """One plucked string. The loop filter gives the decay; the comb at the picking point gives the wooden colour."""
    n = int(SR * dur)
    p = SR / f
    L = int(p - 0.5)
    frac = p - 0.5 - L
    ex = rng.uniform(-1, 1, L)
    ex = band(ex, None, 900 + 7000 * bright, 1)
    k = max(1, int(L * pos))
    ex = ex - np.roll(ex, k) * 0.9
    x = np.zeros(n)
    x[:L] = ex * np.hanning(2 * L)[:L] ** 0.15
    # y[n] = x[n] + damp * (0.5 y[n-L] + 0.5 y[n-L-1]), with the fractional length folded into the two taps
    a = np.zeros(L + 2)
    a[0], a[L], a[L + 1] = 1.0, -damp * (1 - (0.5 * (1 + frac) - 0.25)), -damp * (0.5 * (1 + frac) - 0.25)
    y = lfilter([1.0], a, x)
    fade = np.ones(n)
    m = int(0.08 * SR)
    fade[-m:] = np.linspace(1, 0, m)
    return y / (np.abs(y).max() + 1e-9) * fade


def oud(name, t, dur=2.2, vol=0.2, pan=-0.12):
    f = hz(name)
    v = pluck(f, dur, 0.34, 0.9955) + 0.8 * np.roll(pluck(f * 1.0016, dur, 0.3, 0.995), int(0.004 * SR))  # a double course
    body = band(v, 90, 2600) + 0.5 * band(v, 180, 420)
    knock = band(rng.normal(0, 1, int(0.03 * SR)), 300, 1800) * np.exp(-np.arange(int(0.03 * SR)) / (0.006 * SR))
    body[: len(knock)] += 0.10 * knock
    put(body, t, vol, pan, 0.45)


def harp(name, t, dur=3.5, vol=0.12, pan=0.25):
    put(band(pluck(hz(name), dur, 0.75, 0.9985, 0.3), 120, 7000), t, vol, pan, 0.8)


def env(n, a, r, s=1.0):
    e = np.ones(n) * s
    A, R = min(int(a * SR), n), min(int(r * SR), n)
    e[:A] *= np.sin(np.linspace(0, np.pi / 2, A)) ** 2
    e[-R:] *= np.cos(np.linspace(0, np.pi / 2, R)) ** 2
    return e


def strings(names, t, dur, vol=0.05, a=0.7, r=0.9, hi=2600, grow=1.0):
    """A section: nine slightly out-of-tune bowed players per note, each with its own slow vibrato, spread left to right."""
    n = int(SR * dur)
    tt = np.arange(n) / SR
    swell = np.linspace(1.0, grow, n) * env(n, a, r)
    for name in names:
        for k in range(9):
            f = hz(name) * 2 ** (rng.normal(0, 5) / 1200)
            vib = 1 + 0.0032 * np.sin(2 * np.pi * (rng.uniform(4.6, 5.8) * tt + rng.random())) * np.clip(tt / 0.8, 0, 1)
            ph = np.cumsum(f * vib) / SR + rng.random()
            saw = 2 * (ph % 1) - 1
            x = band(band(saw, 0.7 * f, hi * rng.uniform(0.8, 1.15), 2), None, 5200, 1)
            put(x * swell, t + rng.uniform(0, 0.05), vol / 3, (k - 4) / 5.2, 0.75)


def violin(seq, t, vol=0.07, pan=0.1):
    """One singing line: [(note, seconds), ...] with short glides, for the theme over the strings."""
    fs, am = [], []
    last = hz(seq[0][0])
    for name, d in seq:
        m = int(d * SR)
        f = hz(name)
        g = min(int(0.07 * SR), m)
        fs += [np.concatenate([np.linspace(last, f, g), np.full(m - g, f)])]
        e = np.ones(m)
        h = min(int(0.05 * SR), m // 3)
        e[:h] *= np.linspace(0.72, 1, h)
        am += [e]
        last = f
    f, e = np.concatenate(fs), np.concatenate(am)
    n = len(f)
    tt = np.arange(n) / SR
    for k in range(4):
        vib = 1 + 0.0055 * np.sin(2 * np.pi * (5.4 + 0.15 * k) * tt + k) * np.clip((tt % 1.0) / 0.25, 0.3, 1)
        ph = np.cumsum(f * vib * 2 ** ((k - 1.5) * 4 / 1200)) / SR + k * 0.21
        x = band(2 * (ph % 1) - 1, 220, 4200, 2) * e * env(n, 0.12, 0.5)
        put(x, t, vol / 2.2, pan + (k - 1.5) * 0.16, 0.7)


def horns(names, t, dur, vol=0.06, grow=1.6):
    n = int(SR * dur)
    tt = np.arange(n) / SR
    for name in names:
        f = hz(name)
        for k in range(3):
            ph = np.cumsum(f * (1 + 0.0015 * np.sin(2 * np.pi * 4.7 * tt + k)) * 2 ** (rng.normal(0, 4) / 1200)) / SR
            s = 2 * (ph % 1) - 1
            x = band(s, 80, 520, 2) * 0.9 + band(s, 400, 1500, 2) * np.linspace(0.05, 0.4, n)
            put(x * env(n, 0.35, 0.7) * np.linspace(1, grow, n), t, vol / 1.8, 0.35 - 0.2 * k, 0.8)


def drum(t, vol=0.4, f=62, dur=1.0, pan=0.0):
    """Big frame drum: a falling tone and the skin's slap."""
    n = int(SR * dur)
    tt = np.arange(n) / SR
    tone = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.9 * np.exp(-tt / 0.03))) / SR) * np.exp(-tt / (0.28 * dur))
    slap = band(rng.normal(0, 1, n), 200, 2400) * np.exp(-tt / 0.018) * 0.25
    put(tone + slap, t, vol, pan, 0.45)


def bell(f, t, vol=0.08, dur=3.0, pan=0.0):
    tt = np.arange(int(SR * dur)) / SR
    x = sum(a * np.sin(2 * np.pi * f * m * tt) * np.exp(-tt / d) for m, a, d in ((1, 1, 1.1), (2.01, 0.4, 0.6), (3.02, 0.2, 0.35), (5.4, 0.08, 0.15)))
    x[: int(0.002 * SR)] *= np.linspace(0, 1, int(0.002 * SR))
    put(x, t, vol, pan, 0.85)


def noise(t, dur, lo, hi, vol, a, r, gust=0.0, pan=(0.0, 0.0)):
    """Shaped air. gust adds slow swells; pan moves from the first value to the second."""
    n = int(SR * dur)
    x = band(rng.normal(0, 1, n), lo, hi, 2)
    tt = np.arange(n) / SR
    g = 1 + gust * (0.6 * np.sin(2 * np.pi * 0.37 * tt + 1) + 0.4 * np.sin(2 * np.pi * 0.83 * tt + 2))
    x = x / (np.std(x) + 1e-9) * np.clip(g, 0.05, 3) * env(n, a, r)
    for part in range(8):  # the pan, in eight overlapping steps
        w = np.clip(1 - np.abs(tt / dur * 7 - part), 0, 1)
        put(x * w, t, vol, pan[0] + (pan[1] - pan[0]) * part / 7, 0.25)


def main(out):
    C = CUT
    # 1. The eye: a held breath, the sand slides, one low swell and one oud note as it opens
    strings(["D2", "A2"], 0.0, 3.4, 0.07, 0.5, 0.9, 700, 1.5)
    noise(0.0, 3.1, 250, 2600, 0.018, 0.2, 0.5, 0.3)
    noise(0.5, 2.2, 1800, 9000, 0.022, 0.4, 0.9, 0.0, (-0.3, 0.3))  # sliding sand
    drum(1.35, 0.62, 44, 2.0)
    oud("D3", 1.38, 2.6, 0.24)
    bell(hz("A5"), 1.75, 0.03, 2.4, 0.3)

    # 2. The storm: everyone alone
    noise(C["storm"] - 0.35, 4.7, 300, 3200, 0.060, 0.35, 0.8, 0.55, (-0.5, 0.6))
    noise(C["storm"] - 0.2, 4.4, 2500, 9000, 0.020, 0.3, 0.9, 0.7, (0.6, -0.5))
    strings(["D3", "F3", "A3"], C["storm"], 4.3, 0.035, 0.9, 1.0, 1500)
    for name, t, v in (("D4", 3.25, .21), ("F4", 3.85, .19), ("E4", 4.25, .18), ("D4", 4.65, .2), ("A3", 5.15, .21), ("Bb3", 5.85, .18), ("A3", 6.3, .2)):
        oud(name, t, 2.0, v)

    # 3. She finds the sprout
    noise(C["find"] - 0.1, 6.0, 300, 1800, 0.016, 0.5, 1.5, 0.4)
    strings(["Bb2", "F3", "D4"], C["find"], 3.2, 0.03, 0.9, 1.0, 1700)
    for name, t, v in (("D4", 7.3, .19), ("F4", 7.8, .19), ("A4", 8.3, .21), ("G4", 9.0, .17)):
        oud(name, t, 2.2, v)
    harp("D5", 8.35, 3, 0.08)
    harp("A5", 8.6, 3, 0.07, 0.4)

    # 4. The last drop: nearly nothing, then the drop
    strings(["A5", "D6"], C["drop"], 3.2, 0.010, 1.0, 0.8, 7000)
    tt = np.arange(int(0.16 * SR)) / SR
    drop = np.sin(2 * np.pi * np.cumsum(700 + 1500 * (tt / 0.16) ** 2) / SR) * np.exp(-tt / 0.045)
    put(drop, 11.5, 0.30, -0.15, 0.9)
    for k, (name, t) in enumerate((("D6", 11.56), ("A6", 11.72), ("F6", 11.95), ("D7", 12.2))):
        bell(hz(name), t, 0.040 - 0.006 * k, 2.6, -0.3 + 0.2 * k)

    # 5. The giant wakes: the ground first, then the orchestra
    noise(12.55, 5.2, 28, 140, 0.20, 0.6, 1.0, 0.35)
    noise(13.2, 4.8, 900, 8000, 0.040, 1.2, 1.3, 0.3, (-0.4, 0.4))  # sand pouring off him
    strings(["Bb2", "F3", "Bb3", "D4"], 13.0, 2.7, 0.040, 0.5, 0.5, 2200, 1.5)
    strings(["C3", "G3", "C4", "E4"], 15.5, 2.7, 0.055, 0.35, 0.5, 3000, 1.5)
    horns(["F3", "Bb3"], 13.0, 2.7, 0.06)
    horns(["G3", "C4"], 15.5, 2.7, 0.085)
    violin([("F4", .5), ("G4", .5), ("A4", 1.0), ("Bb4", .5), ("G4", .5), ("A4", 1.0), ("C5", 1.0)], 13.0, 0.05)
    for t, v in ((13.0, .7), (14.0, .45), (15.0, .5), (15.5, .7), (16.0, .45), (16.5, .55), (17.0, .5), (17.25, .45), (17.5, .6), (17.75, .6)):
        drum(t, v, 55)

    # 6-8. The theme, in the major at last
    drum(18.0, 0.95, 46, 2.2)
    bell(hz("D6"), 18.0, 0.035, 4, 0.2)
    chords = ((18.0, 2.0, ["D3", "A3", "D4", "Gb4"]), (20.0, 2.0, ["Db3", "A3", "E4", "A4"]), (22.0, 1.5, ["B2", "Gb3", "D4", "Gb4"]),
              (23.5, 1.5, ["G2", "D3", "B3", "G4"]), (25.0, 1.5, ["Gb2", "D3", "A3", "D4"]), (26.5, 1.5, ["A2", "E3", "A3", "Db4"]), (28.0, 4.8, ["D2", "A2", "D3", "Gb3", "A3"]))
    for i, (t, d, names) in enumerate(chords):
        last = i == len(chords) - 1
        strings(names, t, d + 0.45, 0.052 if t < 25 else 0.040 if not last else 0.034, 0.22, 0.6 if not last else 3.2, 3000 if t < 25 else 2300)
        if not last:
            for k, x in enumerate([names[0], names[1], names[2], names[3]] * 2):  # harp waves under the chord
                harp(x[:-1] + str(int(x[-1]) + 1), t + k * d / 8, 2.4, 0.055, -0.3 + 0.08 * k)
    theme = [("D5", .5), ("Gb5", .5), ("E5", .5), ("D5", .5), ("E5", 1.0), ("Db5", .5), ("A4", .5), ("B4", .5), ("D5", .5), ("Gb5", .5), ("E5", .75), ("D5", .75),
             ("A4", .5), ("D5", .5), ("Gb5", .5), ("E5", 1.0), ("Db5", .5)]
    violin(theme, 18.0, 0.062)
    t = 18.0
    for name, d in theme:
        oud(name[:-1] + str(int(name[-1]) - 1), t, 1.8, 0.17)
        t += d
    for t in (19.0, 20.0, 21.0, 22.0, 23.5, 25.0):
        drum(t, 0.38, 58, 0.8)
    # the threads fly past, left to right
    for k in range(3):
        noise(18.15 + 0.5 * k, 1.5, 1500 + 700 * k, 9000, 0.020, 0.5, 0.9, 0.0, (-0.7, 0.7) if k % 2 == 0 else (0.7, -0.7))
    # night at home: crickets, very far
    for t in np.arange(22.3, 27.6, 0.62):
        tt = np.arange(int(0.22 * SR)) / SR
        put(np.sin(2 * np.pi * 4300 * tt) * (np.sin(2 * np.pi * 28 * tt) > 0.2) * np.hanning(len(tt)), t, 0.006, 0.6, 0.5)
    # the end: oud and harp alone over the last chord
    for name, t, v in (("D4", 28.05, .2), ("Gb4", 28.45, .17), ("A4", 28.85, .17), ("D5", 29.4, .18), ("A4", 30.3, .12), ("D4", 31.0, .15)):
        oud(name, t, 2.6, v)
    for name, t in (("D5", 29.4), ("Gb5", 29.55), ("A5", 29.7), ("D6", 29.9)):
        harp(name, t, 3.2, 0.06)

    # the hall: a smooth 2.4 s tail, darker as it fades, different in each ear
    n = int(2.4 * SR)
    tt = np.arange(n) / SR
    wet = np.zeros((N, 2))
    for c in range(2):
        ir = band(rng.normal(0, 1, n), 180, 6500, 1) * np.exp(-tt / 0.55) * 0.6 + band(rng.normal(0, 1, n), 120, 2200, 1) * np.exp(-tt / 0.95)
        ir[: int(0.018 * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        wet[:, c] = fftconvolve(mix["hall"][:, c], ir)[:N]
    y = mix["dry"] + 0.55 * wet
    y = np.stack([band(y[:, c], 30) for c in range(2)], 1)
    y *= env(N, 0.02, 1.2)[:, None]
    y = np.tanh(y / np.abs(y).max() * 1.25) / np.tanh(1.25) * 0.89  # soft ceiling
    wavfile.write(out, SR, (y * 32767).astype(np.int16))
    for k, a in C.items():
        b = min([v for v in C.values() if v > a] + [LEN])
        s = y[int(a * SR):int(b * SR)]
        print(f"{k:8} {a:5.1f}-{b:4.1f}  rms {20 * np.log10(np.sqrt(np.mean(s ** 2)) + 1e-9):6.1f} dB  peak {20 * np.log10(np.abs(s).max() + 1e-9):5.1f}")


if __name__ == "__main__":
    main(sys.argv[1])

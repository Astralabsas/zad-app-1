"""موسيقى الحلقة ٤ «أقساط أبو فهد»: إيقاع توتر تقويمي (بيانو، عود، ساعة بتعدّ ليوم ٢٧، باس عميق) وبعدين راحة ودفا. أصلية بالكود.
python tools/music_ep4.py"""
import os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter, fftconvolve

R = 44100
rng = np.random.default_rng(42)
O = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'public', 's', '')
t = lambda d: np.arange(int(d * R)) / R

def lp(x, f):
    b, a = butter(2, f / (R / 2))
    return lfilter(b, a, x)

def bp(x, lo, hi):
    b, a = butter(2, [lo / (R / 2), hi / (R / 2)], 'band')
    return lfilter(b, a, x)

hz = lambda s: 146.83 * 2 ** (s / 12)

def piano(f, d=3.0):
    x = t(d)
    y = sum(
        np.sin(2 * np.pi * f * k * (1 + 0.0004 * k * k) ** 0.5 * x + rng.uniform(0, 6))
        * np.exp(-(1.15 + 0.5 * k) * x) / k ** 1.5
        for k in range(1, 8)
    )
    return lp(y * np.minimum(1, x / 0.006), 2700) * np.minimum(1, (d - x) / 0.2)

def oud(f, d=1.5, br=0.42):
    N = int(R / f)
    n = int(d * R)
    ex = np.zeros(n)
    ex[:N] = lfilter([1 - br], [1, -br], rng.uniform(-1, 1, N))
    a = np.zeros(N + 2)
    a[0] = 1
    a[N] = a[N + 1] = -0.4985
    y = lfilter([1], a, ex)
    return y / (np.abs(y).max() + 1e-9) * np.minimum(1, (n - np.arange(n)) / (0.08 * R))

def strings(f, d):
    x = t(d)
    y = 0
    for c in (-6, -2, 3, 7):
        ph = 2 * np.pi * f * 2 ** (c / 1200) * x + 0.1 * np.sin(2 * np.pi * (4.4 + c * 0.05) * x + c)
        y = y + sum(np.sin(k * ph) / k for k in range(1, 9))
    e = np.minimum(1, x / 1.3) * np.minimum(1, (d - x) / 1.5)
    return lp(y, 1150) * e / 6

def add(T, s, at, g, pan=0):
    i = int(at * R)
    if i < len(T):
        s = s[:len(T) - i]
        T[i:i + len(s), 0] += s * g * (1 - pan) ** 0.5
        T[i:i + len(s), 1] += s * g * (1 + pan) ** 0.5

def room(T, sec, wet):
    x = t(sec)
    out = T.copy()
    for c in (0, 1):
        ir = lp(rng.normal(0, 1, len(x)), 4000) * np.exp(-5.0 * x / sec)
        ir /= np.sqrt((ir ** 2).sum())
        out[:, c] += fftconvolve(T[:, c], ir)[:len(T)] * wet
    return out

def tick(hi=False):
    x = t(0.045)
    return bp(rng.normal(0, 1, len(x)), 3000 if hi else 2200, 7600) * np.exp(-130 * x)

def pulse():
    x = t(0.45)
    return np.sin(2 * np.pi * (44 * x + 1.8 * (1 - np.exp(-28 * x)))) * np.exp(-8.5 * x)

def save(n, T, p=0.8):
    T = T / (np.abs(T).max() + 1e-9) * p
    wavfile.write(O + n + '.wav', R, (T * 32767).astype('int16'))

def case(sec):
    # توتر تقويمي 76 BPM — دقات منتظمة زي عد تنازلي ليوم ٢٧
    b = 60 / 76
    bar = 4 * b
    T = np.zeros((int(sec * R), 2))
    ch = [[-12, 3, 7], [-14, 2, 5], [-16, 1, 7], [-17, 0, 5]]
    ml = [
        [(0, 12), (1.0, 15), (2.5, 14), (3.5, 12)],
        [(0, 14), (1.5, 10), (3.0, 12)],
        [(0, 13), (1.0, 12), (2.0, 8), (3.0, 10)],
        [(0, 12), (1.5, 7), (2.5, 8)],
    ]
    for k in range(int(sec / bar) + 1):
        o = k * bar
        for n, s in enumerate(ch[k % 4]):
            add(T, strings(hz(s), bar + 1.4), o, 0.16, (n - 1) * 0.48)
        for at, s in ml[k % 4]:
            add(T, piano(hz(s)), o + at * b, 0.4, 0.22)
            add(T, piano(hz(s - 12)), o + at * b, 0.13, -0.22)
        if k % 2 == 0:
            add(T, oud(hz(ml[k % 4][0][1] - 12)), o + 3.0 * b, 0.22, -0.45)
        for i in range(8):
            add(T, tick(i % 4 == 0), o + i * b / 2, 0.14 if i % 2 == 0 else 0.06, 0.4 if i % 2 else -0.4)
        add(T, pulse(), o, 0.78)
        add(T, pulse(), o + 1.5 * b, 0.42)
        add(T, pulse(), o + 2.5 * b, 0.56)
    return room(T, 2.4, 0.46)

def warm(sec):
    # راحة وطمأنينة 82 BPM — عود وبيانو دافي في المقام المريح
    b = 60 / 82
    bar = 4 * b
    T = np.zeros((int(sec * R), 2))
    ch = [[-12, 0, 4, 7], [-7, 0, 5, 9], [-10, -3, 2, 7], [-5, 2, 7, 11]]
    ml = [
        [(0, 12), (1.0, 16), (2.5, 19), (3.5, 16)],
        [(0, 17), (1.5, 14), (3.0, 16)],
        [(0, 14), (1.0, 19), (2.0, 16), (3.0, 14)],
        [(0, 12), (1.5, 16), (3.0, 12)],
    ]
    for k in range(int(sec / bar) + 1):
        o = k * bar
        for n, s in enumerate(ch[k % 4]):
            add(T, strings(hz(s), bar + 1.5), o, 0.18, (n - 1.5) * 0.38)
        for at, s in ml[k % 4]:
            add(T, oud(hz(s)), o + at * b, 0.38, -0.25)
            add(T, piano(hz(s)), o + at * b, 0.26, 0.25)
        for i in range(8):
            add(T, piano(hz(ch[k % 4][1 + i % 3]), 1.1), o + i * b / 2, 0.09, 0.38)
        add(T, pulse(), o, 0.55)
        add(T, pulse(), o + 2.0 * b, 0.45)
    return room(T, 2.1, 0.38)

if __name__ == '__main__':
    save('m4_case', case(72))
    save('m4_warm', warm(64))
    # مؤثر تصادم القسطين (ضربة معدنية + ساب باس عميق)
    x = t(1.8)
    col = (
        np.sin(2 * np.pi * (42 * x + 9 * (1 - np.exp(-14 * x)))) * np.exp(-2.6 * x)
        + 0.35 * bp(rng.normal(0, 1, len(x)), 900, 3200) * np.exp(-18 * x)
    )
    save('collision', room(np.stack([col, col], 1), 1.6, 0.55), 0.92)
    # مؤثر تقليب ورقة التقويم السريع
    x2 = t(0.28)
    flip = bp(rng.normal(0, 1, len(x2)), 1400, 5200) * np.sin(np.pi * x2 / 0.28) ** 2 * np.exp(-6 * x2)
    save('calflip', np.stack([flip, flip], 1), 0.72)
    print('ok: m4_case, m4_warm, collision, calflip')

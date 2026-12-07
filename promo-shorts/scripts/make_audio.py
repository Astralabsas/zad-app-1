"""هوية زاد الصوتية: موسيقى ومؤثرات متولّدة بالكود (ملكنا، من غير حقوق لحد).

python3 scripts/make_audio.py  ← public/audio/*.mp3
"""
import math, os, random, struct, subprocess, tempfile, wave

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "public", "audio")
random.seed(7)  # نفس الملفات كل مرة


def silence(seconds):
    return [0.0] * int(seconds * RATE)


def mix(track, sound, at, gain=1.0):
    start = int(at * RATE)
    for i, v in enumerate(sound[: max(0, len(track) - start)]):
        track[start + i] += v * gain


def pluck(freq, length=0.5):
    """خشبة ماريمبا: هجمة سريعة ورنة بتخمد"""
    out = []
    for i in range(int(length * RATE)):
        t = i / RATE
        env = min(1, t / 0.004) * math.exp(-9 * t)
        out.append(env * (math.sin(2 * math.pi * freq * t) + 0.35 * math.sin(2 * math.pi * freq * 3.9 * t) * math.exp(-22 * t)))
    return out


def noise(length, low, high, env):
    """ضوضاء مفلترة: low/high معاملين تنعيم بين 0 و1"""
    out, a, b = [], 0.0, 0.0
    for i in range(int(length * RATE)):
        white = random.uniform(-1, 1)
        a += high * (white - a)
        b += low * (a - b)
        out.append((a - b) * env(i / RATE))
    return out


def kick():
    return [math.sin(2 * math.pi * (55 + 50 * math.exp(-30 * i / RATE)) * i / RATE) * math.exp(-14 * i / RATE) for i in range(int(0.25 * RATE))]


NOTE = {"C": 261.63, "D": 293.66, "E": 329.63, "G": 392.0, "A": 440.0}


def music(seconds=45.0):
    """لوب هادي ١٠٠ نبضة: ماريمبا خماسي وطبلة ناعمة وشيكر"""
    beat = 60 / 100
    bars = [("C", "E", "G", "E"), ("A", "C", "E", "C"), ("D", "G", "A", "G"), ("G", "D", "E", "D")]
    bass = ["C", "A", "D", "G"]
    track = silence(seconds)
    shaker = noise(0.09, 0.35, 0.9, lambda t: math.exp(-45 * t))
    for bar in range(int(seconds / (4 * beat)) + 1):
        t0 = bar * 4 * beat
        mix(track, pluck(NOTE[bass[bar % 4]] / 2, 1.2), t0, 0.5)
        for i, n in enumerate(bars[bar % 4] * 2):
            mix(track, pluck(NOTE[n] * (2 if i % 4 == 2 else 1)), t0 + i * beat / 2, 0.28 if i % 2 == 0 else 0.18)
        for b in (0, 2):
            mix(track, kick(), t0 + b * beat, 0.55)
        for i in range(8):
            mix(track, shaker, t0 + i * beat / 2 + beat / 4, 0.12)
    return track


def signature():
    """لحن زاد: تلات نقرات طالعة، بيتكرر في كل حلقة"""
    track = silence(1.4)
    for at, freq, gain in [(0.0, 659.25, 0.8), (0.14, 783.99, 0.85), (0.30, 1046.5, 1.0), (0.30, 523.25, 0.4)]:
        mix(track, pluck(freq, 1.0), at, gain)
    return track


def rustle():
    track = silence(1.2)
    for i in range(34):
        mix(track, noise(0.07, 0.2, 0.75, lambda t: math.sin(math.pi * t / 0.07)), random.uniform(0, 1.05), random.uniform(0.2, 0.7))
    return track


def sizzle(seconds=5.0):
    track = noise(seconds, 0.5, 0.95, lambda t: 0.22 * min(1, t * 3) * min(1, (seconds - t) * 2))
    for _ in range(int(seconds * 28)):
        mix(track, noise(0.012, 0.3, 0.9, lambda t: math.exp(-300 * t)), random.uniform(0, seconds - 0.05), random.uniform(0.2, 0.9))
    return track


def hum(seconds=3.0):
    """تلاجة مفتوحة"""
    return [0.5 * (math.sin(2 * math.pi * 100 * i / RATE) + 0.4 * math.sin(2 * math.pi * 200 * i / RATE)) * min(1, i / RATE * 4) * min(1, (seconds - i / RATE) * 3) for i in range(int(seconds * RATE))]


def clink():
    track = silence(0.5)
    for freq, gain in [(2350, 0.6), (3720, 0.35), (5100, 0.2)]:
        mix(track, [math.sin(2 * math.pi * freq * i / RATE) * math.exp(-16 * i / RATE) for i in range(int(0.45 * RATE))], 0, gain)
    return track


def tap():
    return noise(0.05, 0.1, 0.5, lambda t: math.exp(-120 * t))


def buzz():
    track = silence(0.9)
    for at in (0.0, 0.45):
        mix(track, [0.6 * math.sin(2 * math.pi * 170 * i / RATE) * (0.6 + 0.4 * math.sin(2 * math.pi * 28 * i / RATE)) for i in range(int(0.3 * RATE))], at)
    return track


def save(name, samples, peak=0.85):
    top = max(abs(v) for v in samples) or 1
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "a.wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(b"".join(struct.pack("<h", int(v / top * peak * 32767)) for v in samples))
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-b:a", "128k", os.path.join(OUT, name + ".mp3")], check=True)
    print("ok", name, f"{len(samples) / RATE:.1f}s")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, make in [("music", music), ("signature", signature), ("rustle", rustle), ("sizzle", sizzle), ("hum", hum), ("clink", clink), ("tap", tap), ("buzz", buzz)]:
        save(name, make())

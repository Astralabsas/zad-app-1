"""يبني الحلقة ١: python episode/build.py eg|sa [--stills]
محتاج: ffmpeg، ومتصفح playwright-core (npm install في episode/)."""
import json, os, shutil, struct, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
WORK, ASSETS = os.path.join(HERE, "work"), os.path.join(HERE, "assets")
FPS, GAP, TARGET = 30, 0.22, 32.0
ORDER = ["hook", "who", "sara", "tarek", "malak", "receipt", "spend", "shock", "money", "cta", "teta"]
SFX = {"hook": "thud", "who": "thud", "sara": "whoosh", "tarek": "pop", "malak": "whoosh", "receipt": "shutter",
       "spend": "pop", "shock": "thud", "money": "ding", "cta": "ding", "teta": "whoosh"}


def run(*a):
    subprocess.run(a, check=True)


def envelope(path):
    """فتحة البق لكل فريم من شدة الصوت."""
    rate = 8000
    raw = subprocess.check_output(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "s16le", "-ac", "1", "-ar", str(rate), "-"])
    pcm = struct.unpack(f"<{len(raw) // 2}h", raw)
    step = rate // FPS
    rms = [(sum(x * x for x in pcm[i:i + step]) / step) ** .5 for i in range(0, len(pcm) - step, step)]
    top = max(rms) or 1
    return [round(min(1.0, r / top * 1.3), 2) for r in rms], len(pcm) / rate


def main(d, stills):
    os.makedirs(WORK, exist_ok=True)
    shutil.rmtree(ASSETS, ignore_errors=True)
    shutil.copytree(os.path.join(ROOT, "public", "assets", "cut"), os.path.join(ASSETS, "cut"))
    shutil.copytree(os.path.join(ROOT, "public", "assets", "app"), os.path.join(ASSETS, "app"))
    shutil.copy(os.path.join(ROOT, "public", "logo.svg"), ASSETS)
    shutil.copy(os.path.join(ROOT, "public", "cairo.ttf"), os.path.join(HERE, "cairo.ttf"))
    if not os.path.exists(os.path.join(ROOT, "public", "sfx", "thud.wav")):
        run("bash", os.path.join(ROOT, "scripts", "make-sfx.sh"))

    voice = {k: os.path.join(ROOT, "public", "voice", d, "ep01", f"{k}.mp3") for k in ORDER}
    info = {k: envelope(voice[k]) for k in ORDER}
    spoken = sum(n for _, n in info.values())
    # لو الكلام قصير نوزّع الباقي سكتات لحد ٣٢ ثانية؛ ولو طويل المدة بتطول.
    pad = max(GAP, (TARGET - spoken) / len(ORDER))
    segments, at = [], 0.0
    for k in ORDER:
        mouth, n = info[k]
        dur = round((n + pad) * FPS) / FPS
        segments.append({"key": k, "start": round(at, 4), "dur": dur, "mouth": mouth})
        at += dur
    hits = [0.5, segments[1]["start"] + 0.35]
    with open(os.path.join(WORK, f"timeline-{d}.json"), "w") as f:
        json.dump({"fps": FPS, "total": at, "hits": hits, "segments": segments}, f)
    print(f"{d}: spoken {spoken:.1f}s, total {at:.1f}s", flush=True)

    frames = os.path.join(WORK, f"frames-{d}")
    shutil.rmtree(frames, ignore_errors=True)
    run("node", os.path.join(HERE, "render.mjs"), d, "stills" if stills else "full")
    if stills:
        return

    inputs, chains, labels = [], [], []
    sfx_dir = os.path.join(ROOT, "public", "sfx")
    cues = [(voice[s["key"]], s["start"] + 0.1, 1.5) for s in segments]
    cues += [(os.path.join(sfx_dir, f"{SFX[s['key']]}.wav"), s["start"], 0.45) for s in segments]
    cues += [(os.path.join(sfx_dir, "thud.wav"), h, 1.4) for h in hits]
    for i, (path, when, vol) in enumerate(cues, start=1):
        inputs += ["-i", path]
        chains.append(f"[{i}]aresample=44100,adelay={int(when * 1000)}:all=1,volume={vol}[a{i}]")
        labels.append(f"[a{i}]")
    graph = ";".join(chains) + f";{''.join(labels)}amix=inputs={len(labels)}:normalize=0,alimiter=limit=0.95,apad[m]"
    out = os.path.join(ROOT, "out", f"ep01-{d}.mp4")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    run("ffmpeg", "-loglevel", "error", "-y", "-framerate", str(FPS), "-i", os.path.join(frames, "%05d.jpg"), *inputs,
        "-filter_complex", graph, "-map", "0:v", "-map", "[m]", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20",
        "-c:a", "aac", "-b:a", "160k", "-t", f"{at:.3f}", "-movflags", "+faststart", out)
    print("OUT", out)


main(sys.argv[1], "--stills" in sys.argv)

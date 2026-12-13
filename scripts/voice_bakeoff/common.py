import json, os, sys, time, traceback, wave, pathlib, subprocess
HERE = pathlib.Path(__file__).parent
SENTENCES = json.load(open(HERE / "sentences.json", encoding="utf-8"))

def write_wav(path, samples, sr):
    """samples: float list/np array in [-1,1] -> 16-bit mono PCM."""
    import numpy as np
    a = np.asarray(samples, dtype="float32").reshape(-1)
    a = (np.clip(a, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(a.tobytes())
    return len(a) / sr

REF_TEXT = "مرحبا بكم في زاد، أنا هنا عشان أساعدكم في كل يوم."

def wav_seconds(path):
    with wave.open(str(path)) as w: return w.getnframes() / w.getframerate()

def edge_ref(dialect, out):
    """Reference voice for XTTS-style cloning (free edge-tts)."""
    v = "ar-EG-SalmaNeural" if dialect == "eg" else "ar-SA-HamedNeural"
    subprocess.run([sys.executable, "-m", "edge_tts", "--voice", v, "--text",
                    REF_TEXT, "--write-media", str(out) + ".mp3"], check=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(out) + ".mp3", "-ar", "24000", "-ac", "1", str(out)], check=True)
    return str(out)

def run(model_id, dialects, make_synth, outdir):
    """make_synth(dialect_refs) -> fn(text, dialect, path) -> audio seconds. Never raises."""
    out = pathlib.Path(outdir) / model_id; out.mkdir(parents=True, exist_ok=True)
    report = {"model": model_id, "items": [], "error": None}
    try:
        t0 = time.time()
        synth = make_synth(out)
        report["load_seconds"] = round(time.time() - t0, 1)
        for s in SENTENCES:
            if s["dialect"] not in dialects: continue
            item = {"id": s["id"], "dialect": s["dialect"]}
            try:
                t = time.time()
                dur = synth(s["text"], s["dialect"], out / f'{s["id"]}.wav')
                el = time.time() - t
                item.update(seconds=round(el, 2), audio_seconds=round(dur, 2), rtf=round(el / dur, 3) if dur else None)
            except Exception as e:
                item["error"] = f"{type(e).__name__}: {e}"[:500]; traceback.print_exc()
            report["items"].append(item)
    except Exception as e:
        report["error"] = f"{type(e).__name__}: {e}"[:800]; traceback.print_exc()
    json.dump(report, open(out / "timing.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(json.dumps(report, ensure_ascii=False, indent=2))

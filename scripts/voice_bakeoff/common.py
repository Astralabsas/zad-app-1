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

REF_DIR = pathlib.Path(os.environ.get("REF_DIR", "refs"))
ACCENT = {"eg": "Egyptian Arabic colloquial accent (Cairene), as spoken naturally in Egypt",
          "sa": "Saudi / Gulf Arabic colloquial accent"}

def wav_seconds(path):
    with wave.open(str(path)) as w: return w.getnframes() / w.getframerate()

def ref_text(dialect):
    return (REF_DIR / f"ref_{dialect}.txt").read_text(encoding="utf-8").strip()

def edge_ref(dialect, out=None):
    """Reference clip for cloning models: the warm female Gemini clip made by make_refs.py (name kept for callers)."""
    return str(REF_DIR / f"ref_{dialect}.wav")

def gemini_prompt(text, dialect):
    """Mirrors buildTtsPrompt in _shared/zadVoice.ts (warm, young woman, country accent)."""
    return "\n".join([
        "Read the following text aloud as a voice performance — generate audio only, no written text.",
        "Voice: a young, cute, very natural-sounding woman, never robotic or announcer-like.",
        f"Speak with a {ACCENT[dialect]}.",
        "Delivery: Warm, relaxed and completely natural, like a young woman chatting with her closest friend on the phone. Casual rhythm, audible breaths, small natural pauses, a smile you can hear.",
        "Say exactly the words in the text, in its own language, without adding words.",
        "Stop the moment the text ends: no closing words or sounds after its last word.",
        "", text, "", "Now generate the speech audio for this text."])

def gemini_pcm(text, dialect, key, voice="Aoede", model="gemini-2.5-flash-preview-tts"):
    import base64, json as j, urllib.request, urllib.error
    body = {"contents": [{"parts": [{"text": gemini_prompt(text, dialect)}]}], "generationConfig": {
        "responseModalities": ["AUDIO"], "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice}}}}}
    for attempt in range(5):
        req = urllib.request.Request(f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent",
                                     data=j.dumps(body).encode(), headers={"content-type": "application/json", "x-goog-api-key": key})
        try:
            r = j.load(urllib.request.urlopen(req, timeout=120))
            return base64.b64decode(r["candidates"][0]["content"]["parts"][0]["inlineData"]["data"])
        except urllib.error.HTTPError as e:
            if e.code not in (429, 500, 503) or attempt == 4: raise
            time.sleep(15 * (attempt + 1))

def write_pcm(path, pcm, sr=24000):
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(pcm)
    return len(pcm) / 2 / sr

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

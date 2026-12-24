"""عينات راوي «مين ياكل الراتب؟»: Groq سعودي (جملة جملة) وGemini (تسجيل واحد)، ومعاهم توقيت الكلمات من Whisper."""
import base64, json, os, subprocess, time, urllib.error, urllib.request, uuid

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "out", "salary-voice")
LINES = json.load(open(os.path.join(ROOT, "salary", os.environ.get("LINES", "lines.json")), encoding="utf-8"))
keys = [v for v in (os.environ.get(k) for k in ("K1", "K2", "K3")) if v]
GROQ = next((k for k in keys if k.startswith("gsk_")), None)
GEMINI = [k for k in keys if not k.startswith("gsk_")]
STYLE = ("A young Saudi man narrating a fast, witty YouTube business documentary in natural Saudi dialect. "
         "Sounds like a real person telling a friend a surprising story: varied pace, real pauses, no announcer voice.")


def call(url, body, headers, tries=5):
    for n in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, body, {"User-Agent": "voice-client/1.0", **headers}), timeout=180) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace")[:300]
            print(f"HTTP {e.code} {msg}", flush=True)
            if e.code not in (429, 500, 503) or n == tries - 1:
                return None
            time.sleep(15 * (n + 1))


def groq(text, voice):
    return call("https://api.groq.com/openai/v1/audio/speech",
                json.dumps({"model": "canopylabs/orpheus-arabic-saudi", "input": text, "voice": voice, "response_format": "wav"}).encode(),
                {"Authorization": "Bearer " + GROQ, "Content-Type": "application/json"})


def gemini(text, voice, key):
    raw = call("https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash-tts:generateContent", json.dumps({
        "contents": [{"role": "user", "parts": [{"text": text, "speech_metadata": {"style": STYLE}}]}],
        "generationConfig": {"responseModalities": ["AUDIO"], "speechConfig": {"voiceConfig": {"voice": voice}}},
    }).encode(), {"x-goog-api-key": key, "Content-Type": "application/json"}, 2)
    if not raw:
        return None
    part = json.loads(raw)["candidates"][0]["content"]["parts"][0]["inlineData"]
    return base64.b64decode(part["data"]), part.get("mimeType", "")


def words(path):
    b = uuid.uuid4().hex
    form = b""
    for k, v in (("model", "whisper-large-v3"), ("language", "ar"), ("response_format", "verbose_json"), ("timestamp_granularities[]", "word")):
        form += f'--{b}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode()
    form += f'--{b}\r\nContent-Disposition: form-data; name="file"; filename="a.wav"\r\nContent-Type: audio/wav\r\n\r\n'.encode() + open(path, "rb").read() + f"\r\n--{b}--\r\n".encode()
    raw = call("https://api.groq.com/openai/v1/audio/transcriptions", form, {"Authorization": "Bearer " + GROQ, "Content-Type": f"multipart/form-data; boundary={b}"})
    return json.loads(raw).get("words", []) if raw else []


def save(raw, path, mime="wav"):
    tmp = path + ".raw"
    open(tmp, "wb").write(raw)
    pcm = [] if raw[:4] == b"RIFF" or "wav" in mime else ["-f", "s16le", "-ar", "24000", "-ac", "1"]
    subprocess.run(["ffmpeg", "-v", "error", "-y", *pcm, "-i", tmp, "-ar", "48000", "-ac", "1", path], check=True)
    os.remove(tmp)


os.makedirs(OUT, exist_ok=True)
print("groq", bool(GROQ), "gemini keys", len(GEMINI))
full = "\n\n".join(l["text"] for l in LINES)
for voice in ("Charon", "Iapetus", "Sadachbia"):
    for key in GEMINI:
        got = gemini(full, voice, key)
        if got:
            p = os.path.join(OUT, f"gemini-{voice}.wav")
            save(got[0], p, got[1])
            if GROQ:
                json.dump(words(p), open(p[:-3] + "json", "w"), ensure_ascii=False)
            print("ok gemini", voice, flush=True)
            break
if GROQ:
    for voice in ("fahad", "abdullah", "sultan"):
        d = os.path.join(OUT, "groq-" + voice)
        os.makedirs(d, exist_ok=True)
        for line in LINES:
            raw = groq(line["text"], voice)
            if raw:
                p = os.path.join(d, line["id"] + ".wav")
                save(raw, p)
                json.dump(words(p), open(p[:-3] + "json", "w"), ensure_ascii=False)
        print("done", voice, len(os.listdir(d)), flush=True)

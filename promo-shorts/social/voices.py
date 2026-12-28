# python3 voices.py lines.json OUT   one clip per line of dialogue, plus what Whisper heard, so a wrong word is caught before the pictures are made
import base64, json, os, subprocess, sys, time, urllib.error, urllib.request, uuid
SRC, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True)
keys = [v for v in (os.environ.get(k) for k in ("K1", "K2", "K3")) if v]
GROQ = next((k for k in keys if k.startswith("gsk_")), None); GEM = [k for k in keys if not k.startswith("gsk_")]
def call(url, body, head):
    try:
        with urllib.request.urlopen(urllib.request.Request(url, body, {"User-Agent": "voice-client/1.0", **head}), timeout=180) as r: return r.read()
    except urllib.error.HTTPError as e: print("HTTP", e.code, e.read().decode(errors="replace")[:200], flush=True)
def speak(l):
    body = json.dumps({"contents": [{"role": "user", "parts": [{"text": l["text"], "speech_metadata": {"style": l["style"]}}]}], "generationConfig": {"responseModalities": ["AUDIO"], "speechConfig": {"voiceConfig": {"voice": l["voice"]}}}}).encode()
    for n in range(4):
        for k in GEM:
            raw = call("https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash-tts:generateContent", body, {"x-goog-api-key": k, "Content-Type": "application/json"})
            if raw: p = json.loads(raw)["candidates"][0]["content"]["parts"][0]["inlineData"]; return base64.b64decode(p["data"]), p.get("mimeType", "")
        time.sleep(20 * (n + 1))
def heard(path):
    b = uuid.uuid4().hex; f = "".join(f'--{b}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n' for k, v in (("model", "whisper-large-v3"), ("language", "ar"), ("response_format", "verbose_json"), ("timestamp_granularities[]", "word"))).encode()
    f += f'--{b}\r\nContent-Disposition: form-data; name="file"; filename="a.wav"\r\nContent-Type: audio/wav\r\n\r\n'.encode() + open(path, "rb").read() + f"\r\n--{b}--\r\n".encode()
    raw = GROQ and call("https://api.groq.com/openai/v1/audio/transcriptions", f, {"Authorization": "Bearer " + GROQ, "Content-Type": f"multipart/form-data; boundary={b}"}); return json.loads(raw) if raw else {}
bad = []
for l in json.load(open(SRC, encoding="utf-8")):
    for t in range(l.get("takes", 1)):
        got, p = speak(l), os.path.join(OUT, f"{l['id']}-{t + 1}.wav")
        if not got: bad.append(l["id"]); continue
        open(p + ".raw", "wb").write(got[0]); pcm = [] if got[0][:4] == b"RIFF" or "wav" in got[1] else ["-f", "s16le", "-ar", "24000", "-ac", "1"]
        subprocess.run(["ffmpeg", "-v", "error", "-y", *pcm, "-i", p + ".raw", "-ar", "48000", "-ac", "1", p], check=True); os.remove(p + ".raw")
        h = heard(p); json.dump(h, open(p[:-3] + "json", "w"), ensure_ascii=False); print("OK", os.path.basename(p), round(h.get("duration", 0), 2), "|", l["text"], "|", h.get("text"), flush=True)
if bad: raise SystemExit(f"no voice for {bad}")

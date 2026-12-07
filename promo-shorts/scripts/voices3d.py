"""صوت حلقات 3D: ElevenLabs أو Gemini TTS، وبعدين حركة البُق من الصوت نفسه.

python3 scripts/voices3d.py hook|ep01 eg|sa
ElevenLabs: ELEVENLABS_API_KEY و ELEVEN_VOICE_DAD و ELEVEN_VOICE_ZADO و ELEVEN_VOICE_SARA
Gemini:     GEMINI_API_KEY
من غير أي مفتاح بيخرج بسلام والفيديو يترندر من غير كلام.
"""
import array, base64, json, math, os, subprocess, sys, tempfile, time, urllib.error, urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FPS = 60
GEMINI_VOICES = {"dad": "Charon", "zado": "Puck", "sara": "Kore"}
env = os.environ.get


def post(url, body, headers):
    req = urllib.request.Request(url, json.dumps(body).encode(), {"Content-Type": "application/json", **headers})
    for attempt in range(6):
        try:
            with urllib.request.urlopen(req, timeout=120) as res:
                return json.load(res)
        except urllib.error.HTTPError as e:
            reason = e.read().decode(errors="replace")[:600]
            if e.code not in (429, 500, 503) or attempt == 5:
                raise SystemExit(f"voice API {e.code}: {reason}")
            print(f"retry {attempt + 1}: HTTP {e.code}", flush=True)
            time.sleep(20 * (attempt + 1))


def eleven(line):
    voice = env("ELEVEN_VOICE_" + line["who"].upper())
    data = post(f"https://api.elevenlabs.io/v1/text-to-speech/{voice}/with-timestamps",
                {"text": line["text"], "model_id": env("ELEVEN_MODEL") or "eleven_v3", "language_code": "ar"},
                {"xi-api-key": env("ELEVENLABS_API_KEY")})
    return base64.b64decode(data["audio_base64"])


def gemini(line):
    model = env("GEMINI_TTS_MODEL") or "gemini-3.8-flash-tts"
    data = post(f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent", {
        "contents": [{"role": "user", "parts": [{"text": line["text"], "speech_metadata": {"style": line["style"]}}]}],
        "generationConfig": {"responseModalities": ["AUDIO"],
                             "speechConfig": {"voiceConfig": {"voice": GEMINI_VOICES[line["who"]]}}},
    }, {"x-goog-api-key": env("GEMINI_API_KEY")})
    return base64.b64decode(data["candidates"][0]["content"]["parts"][0]["inlineData"]["data"])


def provider():
    if env("ELEVENLABS_API_KEY") and all(env("ELEVEN_VOICE_" + who.upper()) for who in GEMINI_VOICES):
        return "ElevenLabs", eleven
    if env("GEMINI_API_KEY"):
        return "Gemini", gemini
    return None, None


def ffmpeg(*args):
    return subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True, capture_output=True).stdout


def duration(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                         check=True, capture_output=True, text=True).stdout
    return float(out)


def fit(raw, out, slot):
    """يقص السكوت، ولو الجملة أطول من مكانها يسرّعها"""
    cut = "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"
    trimmed = raw + ".wav"
    ffmpeg("-i", raw, "-af", cut, trimmed)
    speed = max(1.0, duration(trimmed) / slot)
    if speed > 1.35:
        print(f"::warning::{os.path.basename(out)} أطول من مكانه ({speed:.2f}x)، قصّر الجملة")
    ffmpeg("-i", trimmed, "-af", f"atempo={min(speed, 2.0):.3f},loudnorm=I=-15:TP=-1.5", "-ar", "48000", out)


def envelope(path):
    """فتحة البُق من 0 لـ1 لكل فريم حسب علو الصوت"""
    rate = 24000
    pcm = array.array("h", ffmpeg("-i", path, "-f", "s16le", "-ac", "1", "-ar", str(rate), "-"))
    size = rate // FPS
    rms = [math.sqrt(sum(v * v for v in pcm[i:i + size]) / size) for i in range(0, len(pcm), size)]
    peak = max(rms) or 1
    smooth = [sum(rms[max(0, i - 1):i + 2]) / len(rms[max(0, i - 1):i + 2]) for i in range(len(rms))]
    return [round(min(1.0, v / peak * 1.25), 2) if v / peak > 0.08 else 0 for v in smooth]


def build(episode, dialect, synth, out_dir, voice_json):
    with open(os.path.join(ROOT, "src", "3d", f"{episode}.lines.json"), encoding="utf-8") as f:
        lines = json.load(f)[dialect]
    os.makedirs(out_dir, exist_ok=True)
    mouths = {}
    for line in lines:
        out = os.path.join(out_dir, line["id"] + ".mp3")
        with tempfile.TemporaryDirectory() as tmp:
            raw = os.path.join(tmp, "raw")
            with open(raw, "wb") as f:
                f.write(synth(line))
            fit(raw, out, line["end"] - line["start"])
        mouths[line["id"]] = envelope(out)
        print("ok", dialect, line["id"], f"{duration(out):.2f}s")
    with open(voice_json, "w", encoding="utf-8") as f:
        json.dump({dialect: mouths}, f)


if __name__ == "__main__":
    episode, dialect = sys.argv[1], sys.argv[2]
    name, synth = provider()
    if not name:
        print("::warning::مفيش مفتاح صوت: الفيديو هيطلع من غير كلام")
        sys.exit(0)
    print("voice provider:", name)
    build(episode, dialect, synth, os.path.join(ROOT, "public", "voice", dialect, "hook3d" if episode == "hook" else episode + "-3d"),
          os.path.join(ROOT, "src", "3d", f"voice.{episode}.json"))

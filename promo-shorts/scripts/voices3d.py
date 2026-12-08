"""صوت حلقات 3D: ElevenLabs أو Gemini TTS، وبعدين حركة البُق من الصوت نفسه.

python3 scripts/voices3d.py hook|ep01 eg|sa
Groq:       GROQ_API_KEY (للنسخة السعودية بس، الموديل العربي عندهم سعودي)
ElevenLabs: ELEVENLABS_API_KEY و ELEVEN_VOICE_DAD و ELEVEN_VOICE_ZADO و ELEVEN_VOICE_SARA
Gemini:     GEMINI_API_KEY_2 (الأولوية الأولى) أو GEMINI_API_KEY
كل جملة بتتولّد مرة واحدة: جنبها ملف .txt فيه كلامها، وماتتعادش غير لو اتغير.
لو المزوّد فشل (حصة خلصت أو 429) أو مفيش مفتاح، باقي الجمل بتطلع من edge-tts المجاني، والرندر مايقفش.
جملة edge-tts متعلّمة في ملف .txt، فبتتعاد أول ما المزوّد الأساسي يشتغل.
"""
import array, base64, json, math, os, subprocess, sys, tempfile, time, urllib.error, urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FPS = 60
GEMINI_VOICES = {"dad": "Charon", "zado": "Leda", "sara": "Kore", "kid": "Puck", "lulu": "Kore", "teta": "Kore"}
GROQ_VOICES = {"dad": "abdullah", "zado": "lulwa", "sara": "noura", "kid": "sultan", "lulu": "noura", "teta": "aisha"}
# Groq ماعندوش أصوات أطفال: بنرفع الطبقة للعيال وننزلها شوية للجدة
GROQ_PITCH = {"zado": 1.12, "kid": 1.22, "lulu": 1.25, "teta": 0.94}
EDGE_VOICES = {d: {"dad": m, "zado": f, "kid": m, "sara": f, "lulu": f, "teta": f}
               for d, m, f in (("sa", "ar-SA-HamedNeural", "ar-SA-ZariyahNeural"), ("eg", "ar-EG-ShakirNeural", "ar-EG-SalmaNeural"))}
env = os.environ.get


def post(url, body, headers, raw=False):
    req = urllib.request.Request(url, json.dumps(body).encode(),
                                 {"Content-Type": "application/json", "User-Agent": "voice-client/1.0", **headers})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=120) as res:
                return res.read() if raw else json.load(res)
        except urllib.error.HTTPError as e:
            reason = e.read().decode(errors="replace")[:600]
            if e.code not in (429, 500, 503) or attempt == 3:
                raise SystemExit(f"voice API {e.code}: {reason}")
            print(f"retry {attempt + 1}: HTTP {e.code}", flush=True)
            time.sleep(20 * (attempt + 1))


def eleven(line):
    voice = env("ELEVEN_VOICE_" + line["who"].upper())
    data = post(f"https://api.elevenlabs.io/v1/text-to-speech/{voice}/with-timestamps",
                {"text": line["text"], "model_id": env("ELEVEN_MODEL") or "eleven_v3", "language_code": "ar"},
                {"xi-api-key": env("ELEVENLABS_API_KEY")})
    return base64.b64decode(data["audio_base64"])


def gemini(line, key=None):
    model = env("GEMINI_TTS_MODEL") or "gemini-3.8-flash-tts"
    data = post(f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent", {
        "contents": [{"role": "user", "parts": [{"text": line["text"], "speech_metadata": {"style": line["style"]}}]}],
        "generationConfig": {"responseModalities": ["AUDIO"],
                             "speechConfig": {"voiceConfig": {"voice": GEMINI_VOICES[line["who"]]}}},
    }, {"x-goog-api-key": key or env("GEMINI_API_KEY")})
    return base64.b64decode(data["candidates"][0]["content"]["parts"][0]["inlineData"]["data"])


def groq(line):
    return post("https://api.groq.com/openai/v1/audio/speech",
                {"model": "canopylabs/orpheus-arabic-saudi", "input": line["text"].replace("\u00a0", " "),
                 "voice": GROQ_VOICES[line["who"]], "response_format": "wav"},
                {"Authorization": "Bearer " + env("GROQ_API_KEY")}, raw=True)


def edge(line, dialect):
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "edge.mp3")
        pitch = "+40Hz" if line["who"] == "zado" else "+0Hz"
        subprocess.run(["edge-tts", "--voice", EDGE_VOICES[dialect][line["who"]], "--pitch=" + pitch,
                        "--text", line["text"].replace("\u00a0", " "), "--write-media", out], check=True, timeout=120)
        with open(out, "rb") as f:
            return f.read()


def providers(dialect):
    """بالترتيب: Groq (سعودي)، مفتاح Gemini التاني، ElevenLabs، مفتاح Gemini القديم. وبعدهم edge-tts."""
    found = []
    # مفتاح Groq بيبدأ بـgsk_: لو اتحط في خانة Gemini التانية نستعمله في مكانه الصح
    if (env("GEMINI_API_KEY_2") or "").startswith("gsk_"):
        print("المفتاح التاني مفتاح Groq، هيتستعمل مع Groq")
        os.environ["GROQ_API_KEY"] = os.environ.pop("GEMINI_API_KEY_2")
    if dialect == "sa" and env("GROQ_API_KEY"):
        found.append(("Groq", groq))
    if env("GEMINI_API_KEY_2"):
        found.append(("Gemini-2", lambda line: gemini(line, env("GEMINI_API_KEY_2"))))
    if env("ELEVENLABS_API_KEY") and all(env("ELEVEN_VOICE_" + who.upper()) for who in GEMINI_VOICES):
        found.append(("ElevenLabs", eleven))
    if env("GEMINI_API_KEY"):
        found.append(("Gemini", gemini))
    return found


def ffmpeg(*args):
    return subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True, capture_output=True).stdout


def duration(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                         check=True, capture_output=True, text=True).stdout
    return float(out)


PACE = 1.08  # الكلام أسرع شوية عشان يبقى زي ردود الناس


def fit(raw, out, slot, pitch=1.0):
    """يقص السكوت، ولو الجملة أطول من مكانها يسرّعها"""
    cut = "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"
    trimmed = raw + ".wav"
    if pitch != 1.0:  # زادو صوته أرفع
        cut += f",aresample=48000,asetrate={int(48000 * pitch)},aresample=48000,atempo={1 / pitch:.4f}"
    ffmpeg("-i", raw, "-af", cut, trimmed)
    speed = max(PACE, duration(trimmed) / slot)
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


def build(episode, dialect, chain, out_dir, voice_json):
    with open(os.path.join(ROOT, "src", "3d", f"{episode}.lines.json"), encoding="utf-8") as f:
        lines = json.load(f)[dialect]
    os.makedirs(out_dir, exist_ok=True)
    mouths = {}
    for line in lines:
        out = os.path.join(out_dir, line["id"] + ".mp3")
        note = os.path.join(out_dir, line["id"] + ".txt")
        signature = f"{line['who']}|{line['text']}|{line['style']}|{line['end'] - line['start']:.2f}|{GROQ_VOICES[line['who']]}"
        if os.path.exists(out) and os.path.exists(note) and open(note, encoding="utf-8").read() == signature:
            print("cached", dialect, line["id"])
        else:
            data, pitch = None, 1.0
            while chain and data is None:
                name, synth = chain[0]
                try:
                    data = synth(line)
                    pitch = GROQ_PITCH.get(line["who"], 1.0) if name == "Groq" else 1.0
                except (Exception, SystemExit) as e:
                    chain.pop(0)
                    print(f"::warning::{name} فشل، بنجرّب اللي بعده: {e}", flush=True)
            used_edge = data is None
            if used_edge:
                try:
                    data, pitch = edge(line, dialect), 1.0
                except Exception as e:
                    print(f"::warning::مفيش صوت لجملة {dialect}/{line['id']}: {e}", flush=True)
                    continue
            with tempfile.TemporaryDirectory() as tmp:
                raw = os.path.join(tmp, "raw")
                with open(raw, "wb") as f:
                    f.write(data)
                fit(raw, out, line["end"] - line["start"], pitch)
            with open(note, "w", encoding="utf-8") as f:
                f.write(signature + ("|edge" if used_edge else ""))
            print("ok", dialect, line["id"], "edge-tts" if used_edge else chain[0][0], f"{duration(out):.2f}s", flush=True)
        mouths[line["id"]] = envelope(out)
    with open(voice_json, "w", encoding="utf-8") as f:
        json.dump({dialect: mouths}, f)


if __name__ == "__main__":
    episode, dialect = sys.argv[1], sys.argv[2]
    chain = providers(dialect)
    print("voice providers:", ", ".join([name for name, _ in chain] + ["edge-tts"]))
    build(episode, dialect, chain, os.path.join(ROOT, "public", "voice", dialect, "hook3d" if episode == "hook" else episode + "-3d"),
          os.path.join(ROOT, "src", "3d", f"voice.{episode}.json"))

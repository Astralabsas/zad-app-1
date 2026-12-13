"""Usage: python run_model.py <model_id> <outdir>. Best-effort; errors land in timing.json, exit code always 0."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from common import *

def xtts(repo, dialects, files=None):
    def make(out):
        from huggingface_hub import snapshot_download
        from TTS.tts.configs.xtts_config import XttsConfig
        from TTS.tts.models.xtts import Xtts
        import torch
        d = snapshot_download(repo)
        cfg = XttsConfig(); cfg.load_json(os.path.join(d, "config.json"))
        m = Xtts.init_from_config(cfg)
        m.load_checkpoint(cfg, checkpoint_dir=d, vocab_path=os.path.join(d, "vocab.json") if os.path.exists(os.path.join(d, "vocab.json")) else None, use_deepspeed=False)
        refs = {k: edge_ref(k, out / f"ref_{k}.wav") for k in dialects}
        def f(text, dialect, path):
            r = m.synthesize(text, cfg, speaker_wav=refs[dialect], language="ar")
            return write_wav(path, r["wav"], 24000)
        return f
    return make

def habibi(dialects):
    def make(out):
        from habibi_tts import HabibiTTS  # API per pip habibi-tts README; adjust if it differs
        t = HabibiTTS(dialect="SAU") if "SAU" else HabibiTTS()
        def f(text, dialect, path):
            wav, sr = t.infer(text)[:2]
            return write_wav(path, wav, sr)
        return f
    return make

def voicetut(dialects):
    def make(out):
        from voicetut_tts import VoiceTuTTTS
        t = VoiceTuTTTS()
        def f(text, dialect, path):
            r = t.synthesize(text)
            wav, sr = (r if isinstance(r, tuple) else (r, 24000))
            return write_wav(path, wav, sr)
        return f
    return make

def hf_pipeline(repo, dialects):
    """Generic fallback: transformers text-to-speech pipeline (VoiceDesign / MOSS / silma if they support it)."""
    def make(out):
        from transformers import pipeline
        p = pipeline("text-to-speech", model=repo, trust_remote_code=True)
        def f(text, dialect, path):
            r = p(text)
            return write_wav(path, r["audio"], r["sampling_rate"])
        return f
    return make

def gemini(dialects):
    def make(out):
        import base64, json as j, urllib.request
        key = os.environ["GEMINI_KEY"]
        def f(text, dialect, path):
            body = {"contents": [{"parts": [{"text": text}]}], "generationConfig": {"responseModalities": ["AUDIO"],
                    "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": "Aoede"}}}}}
            req = urllib.request.Request("https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-preview-tts:generateContent",
                                         data=j.dumps(body).encode(), headers={"content-type": "application/json", "x-goog-api-key": key})
            r = j.load(urllib.request.urlopen(req, timeout=120))
            pcm = base64.b64decode(r["candidates"][0]["content"]["parts"][0]["inlineData"]["data"])
            import wave
            with wave.open(str(path), "wb") as w:
                w.setnchannels(1); w.setsampwidth(2); w.setframerate(24000); w.writeframes(pcm)
            return len(pcm) / 2 / 24000
        return f
    return make

def edge(dialects):
    def make(out):
        def f(text, dialect, path):
            v = "ar-EG-SalmaNeural" if dialect == "eg" else "ar-SA-HamedNeural"
            subprocess.run([sys.executable, "-m", "edge_tts", "--voice", v, "--text", text, "--write-media", str(path) + ".mp3"], check=True)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(path) + ".mp3", "-ar", "24000", "-ac", "1", str(path)], check=True)
            os.remove(str(path) + ".mp3")
            with wave.open(str(path)) as w: return w.getnframes() / w.getframerate()
        return f
    return make

EG, SA, BOTH = ["eg"], ["sa"], ["eg", "sa"]
MODELS = {
    "voicetut": (EG, voicetut(EG)),
    "nilettts": (EG, xtts("KickItLikeShika/NileTTS", EG)),
    "egtts": (EG, xtts("OmarSamir/EGTTS-V0.1", EG)),
    "3arab-voicedesign": (EG, hf_pipeline("sherif1313/3arab-TTS-500M-v2-VoiceDesign", EG)),
    "namaa-saudi": (SA, hf_pipeline("NAMAA-Space/NAMAA-Saudi-TTS-V2", SA)),
    "saudi-xtts": (SA, xtts("Rabe3/saudi-xtts-v2", SA)),
    "saudi-moss": (SA, hf_pipeline("Rabe3/Saudi-tts-full-finetune-1", SA)),
    "habibi-sau": (SA, habibi(SA)),
    "silma": (BOTH, hf_pipeline("harfby/silma-tts", BOTH)),
    "edge-baseline": (BOTH, edge(BOTH)),
    "gemini-current": (BOTH, gemini(BOTH)),
}
if __name__ == "__main__":
    mid, outdir = sys.argv[1], sys.argv[2]
    d, mk = MODELS[mid]
    run(mid, d, mk, outdir)

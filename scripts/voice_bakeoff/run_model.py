"""Usage: python run_model.py <model_id> <outdir>. Best-effort; errors land in timing.json, exit code always 0."""
import os, sys, time, json
from pathlib import Path
sys.path.insert(0, os.path.dirname(__file__))
from common import *

def xtts(repo, dialects, single_file=False):
    def make(out):
        from huggingface_hub import snapshot_download
        from TTS.tts.configs.xtts_config import XttsConfig
        from TTS.tts.models.xtts import Xtts
        d = snapshot_download(repo)
        cfg = XttsConfig(); cfg.load_json(os.path.join(d, "config.json"))
        m = Xtts.init_from_config(cfg)
        vocab = os.path.join(d, "vocab.json")
        vocab = vocab if os.path.exists(vocab) else None
        if single_file:  # NileTTS-XTTS card: checkpoint_path="model.pth", vocab_path="vocab.json"
            m.load_checkpoint(cfg, checkpoint_path=os.path.join(d, "model.pth"), vocab_path=vocab, use_deepspeed=False)
        else:
            m.load_checkpoint(cfg, checkpoint_dir=d, vocab_path=vocab, use_deepspeed=False)
        m.eval()
        refs = {k: edge_ref(k, out / f"ref_{k}.wav") for k in dialects}
        def f(text, dialect, path):
            r = m.synthesize(text, cfg, speaker_wav=refs[dialect], language="ar")
            return write_wav(path, r["wav"], 24000)
        return f
    return make

def habibi_cli(dialects, dialect_id="SAU"):
    """habibi-tts CLI (F5 based): habibi-tts_infer-cli -d SAU -r ref -s ref_text -t text -o dir -w file."""
    def make(out):
        ref = edge_ref("sa", out / "ref_sa.wav")
        def f(text, dialect, path):
            subprocess.run(["habibi-tts_infer-cli", "--dialect", dialect_id, "--ref_audio", ref, "--ref_text", ref_text("sa"),
                            "--gen_text", text, "--output_dir", str(path.parent), "--output_file", path.name], check=True)
            return wav_seconds(path)
        return f
    return make

def namaa(dialects):
    """NAMAA-Saudi-TTS-V2 card quick start (f5_tts + habibi_tts infer_process), CPU."""
    def make(out):
        import torch, soundfile as sf
        from huggingface_hub import hf_hub_download
        from f5_tts.model import DiT
        from f5_tts.infer.utils_infer import load_model, load_vocoder, preprocess_ref_audio_text
        from habibi_tts.infer.utils_infer import infer_process
        rid = "NAMAA-Space/NAMAA-Saudi-TTS-V2"
        ckpt = hf_hub_download(rid, "model_last.pt"); vocab = hf_hub_download(rid, "vocab.txt")
        cfg = dict(dim=1024, depth=22, heads=16, ff_mult=2, text_dim=512, conv_layers=4)
        model = load_model(DiT, cfg, ckpt, vocab_file=vocab, device="cpu").to(torch.float32).eval()
        vocoder = load_vocoder(device="cpu")
        ref = edge_ref("sa", out / "ref_sa.wav")
        ref_audio, ref_txt = preprocess_ref_audio_text(ref, ref_text("sa"))
        def f(text, dialect, path):
            wave_, sr, _ = infer_process(ref_audio, ref_txt, text, model, vocoder, nfe_step=32, speed=1.0, device="cpu")
            return write_wav(path, wave_, sr)
        return f
    return make

def voicetut(dialects):
    def make(out):
        from voicetut_tts import VoiceTutTTS
        t = VoiceTutTTS.from_pretrained("mohammedaly22/VoiceTut-TTS")
        def f(text, dialect, path):
            t.synthesize(text, speaker="Mohammed", output=str(path))
            return wav_seconds(path)
        return f
    return make

def silma(dialects):
    def make(out):
        from silma_tts.api import SilmaTTS
        t = SilmaTTS()
        refs = {k: edge_ref(k, out / f"ref_{k}.wav") for k in dialects}
        def f(text, dialect, path):
            t.infer(ref_file=refs[dialect], ref_text=ref_text(dialect), gen_text=text, file_wave=str(path), seed=None, speed=1)
            return wav_seconds(path)
        return f
    return make

def arab3(dialects):
    """3arab-TTS VoiceDesign: repo CLI infer.py --no-ref --caption (cloned in the workflow to ./3arab-TTS). Time includes model load per sentence."""
    CAP = {"eg": "صوت امرأة شابة. تتحدث بلهجة مصرية", "sa": "صوت امرأة شابة. تتحدث بنبرة هادئة"}
    def make(out):
        def f(text, dialect, path):
            subprocess.run([sys.executable, "infer.py", "--hf-checkpoint", "sherif1313/3arab-TTS-500M-v2-VoiceDesign", "--text", text,
                            "--caption", CAP[dialect], "--no-ref", "--model-device", "cpu", "--codec-device", "cpu",
                            "--output-wav", str(path.resolve())], check=True, cwd="3arab-TTS")
            return wav_seconds(path)
        return f
    return make

def chatterbox(dialects):
    """Chatterbox Multilingual (a Voicebox engine; Arabic is one of its 23 languages), cloning the Gemini reference clip."""
    def make(out):
        import torch
        from chatterbox.mtl_tts import ChatterboxMultilingualTTS
        try:
            m = ChatterboxMultilingualTTS.from_pretrained(device="cpu", t3_model="v3")
        except TypeError:
            m = ChatterboxMultilingualTTS.from_pretrained(device="cpu")
        refs = {k: edge_ref(k) for k in dialects}
        def f(text, dialect, path):
            wav = m.generate(text, language_id="ar", audio_prompt_path=refs[dialect])
            return write_wav(path, wav.squeeze().detach().cpu().numpy(), m.sr)
        return f
    return make

def omnivoice(dialects):
    """OmniVoice base (a Voicebox engine, 600+ languages, non-commercial weights), zero-shot cloning; 16 steps to keep CPU time sane."""
    def make(out):
        from omnivoice import OmniVoice
        m = OmniVoice.from_pretrained("k2-fsa/OmniVoice", device_map="cpu")
        refs = {k: edge_ref(k) for k in dialects}
        def f(text, dialect, path):
            audio = m.generate(text=text, ref_audio=refs[dialect], ref_text=ref_text(dialect), num_step=16)
            a = audio[0] if isinstance(audio, (list, tuple)) else audio
            a = a.squeeze().detach().cpu().numpy() if hasattr(a, "detach") else a
            return write_wav(path, a, 24000)
        return f
    return make

def unavailable(msg):
    def make(out):
        raise RuntimeError(msg)
    return make

def gemini(dialects):
    def make(out):
        keys = [k for k in (os.environ.get("GEMINI_KEY"), os.environ.get("GEMINI_KEY_2")) if k and not k.startswith("gsk_")]
        def f(text, dialect, path):
            time.sleep(20)  # the TTS preview model rate-limits hard
            for i, key in enumerate(keys):
                try:
                    return write_pcm(path, gemini_pcm(text, dialect, key))
                except Exception:
                    if i == len(keys) - 1: raise
        return f
    return make

def groq(dialects):
    """Groq orpheus-arabic-saudi (the only Groq Arabic TTS; Saudi dialect, also used for the Egyptian sentences). 10 req/min."""
    def make(out):
        import urllib.request
        # The promo workflows sometimes hold the Groq key (gsk_...) in the second Gemini secret.
        key = next(k for k in (os.environ.get("GROQ_KEY"), os.environ.get("GEMINI_KEY_2")) if k and k.startswith("gsk_"))
        def f(text, dialect, path):
            time.sleep(8)
            req = urllib.request.Request("https://api.groq.com/openai/v1/audio/speech",
                data=json.dumps({"model": "canopylabs/orpheus-arabic-saudi", "input": text, "voice": "lulwa", "response_format": "wav"}).encode(),
                headers={"content-type": "application/json", "authorization": "Bearer " + key, "user-agent": "voice-bakeoff/1.0"})
            Path(path).write_bytes(urllib.request.urlopen(req, timeout=120).read())
            return wav_seconds(path)
        return f
    return make

EG, SA, BOTH = ["eg"], ["sa"], ["eg", "sa"]
MODELS = {
    "voicetut": (EG, voicetut(EG)),
    "nilettts": (EG, xtts("KickItLikeShika/NileTTS-XTTS", EG, single_file=True)),
    "egtts": (EG, xtts("OmarSamir/EGTTS-V0.1", EG)),
    "3arab-voicedesign": (BOTH, arab3(BOTH)),
    "namaa-saudi": (SA, namaa(SA)),
    "saudi-xtts": (SA, xtts("Rabe3/saudi-xtts-v2", SA)),
    "saudi-moss": (SA, unavailable("HF repo Rabe3/Saudi-tts-full-finetune-1 does not exist or is private (401 on API and search); no MOSS-TTS Saudi repo found")),
    "habibi-sau": (SA, habibi_cli(SA)),
    "silma": (BOTH, silma(BOTH)),
    "chatterbox-mtl": (BOTH, chatterbox(BOTH)),
    "omnivoice": (BOTH, omnivoice(BOTH)),
    "groq-saudi": (BOTH, groq(BOTH)),
    "gemini-current": (BOTH, gemini(BOTH)),
}
if __name__ == "__main__":
    mid, outdir = sys.argv[1], sys.argv[2]
    d, mk = MODELS[mid]
    run(mid, d, mk, outdir)

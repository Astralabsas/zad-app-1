"""عينة VoiceTut-TTS: جمل من «الحماة جاية»، كل شخصية بصوت جاهز، من غير أي تعديل على الصوت."""
import os, subprocess, time

from voicetut_tts import VoiceTutTTS

LINES = [
    ("1-mona", "Yasmin", "إيه؟! مامتك جاية تتغدّى؟ النهارده؟!"),
    ("2-hossam", "Tareq", "ساعة وتبقى عندك.. وقالت «متتعبيش نفسك»."),
    ("3-hagga", "Hanan", "الأكل حلو يا منى.. بس الرز عايز ملح."),
    ("4-zado", "Mariam", "لحظة! صوّروا لي التلاجة."),
]
os.makedirs("out", exist_ok=True)
tts = VoiceTutTTS.from_pretrained("mohammedaly22/VoiceTut-TTS")
for name, speaker, text in LINES:
    start = time.time()
    tts.synthesize(text, speaker=speaker, output=f"out/{name}.wav")
    print(name, speaker, f"{time.time() - start:.0f}s", flush=True)

args = [a for name, _, _ in LINES for a in ("-i", f"out/{name}.wav")]
graph = "".join(f"[{i}:a]aresample=48000,apad=pad_dur=0.6[a{i}];" for i in range(len(LINES)))
graph += "".join(f"[a{i}]" for i in range(len(LINES))) + f"concat=n={len(LINES)}:v=0:a=1"
subprocess.run(["ffmpeg", "-v", "error", "-y", *args, "-filter_complex", graph, "out/voicetut.mp3"], check=True)

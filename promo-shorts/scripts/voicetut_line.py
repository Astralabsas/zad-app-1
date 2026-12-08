"""لقطة خام لجملة واحدة من «الحماة جاية» بصوت VoiceTut-TTS: python3 voicetut_line.py h01

بطيء على المعالج (حوالي ١٠ دقايق للجملة)، فكل جملة بتتسجل في job لوحدها.
"""
import json, os, sys

from voicetut_tts import VoiceTutTTS

SPEAKERS = {"mona": "Yasmin", "hossam": "Tareq", "youssef": "Youssef", "hagga": "Hanan", "zado": "Mariam"}
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
with open(os.path.join(root, "src", "eg", "lines.json"), encoding="utf-8") as f:
    line = {l["id"]: l for l in json.load(f)}[sys.argv[1]]
speaker = SPEAKERS[line["who"]]
os.makedirs("take", exist_ok=True)
tts = VoiceTutTTS.from_pretrained("mohammedaly22/VoiceTut-TTS")
tts.synthesize(line["text"], speaker=speaker, output=f"take/{line['id']}.wav")
with open(f"take/{line['id']}.txt", "w", encoding="utf-8") as f:
    f.write(f"voicetut|{speaker}|{line['text']}")

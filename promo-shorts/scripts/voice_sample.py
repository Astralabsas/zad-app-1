"""عينة مقارنة: نفس الجمل المصرية بصوت edge-tts وبصوت Groq (موديله سعودي)."""
import json, os, subprocess, tempfile

from voices3d import ROOT, ffmpeg, fit, groq

os.environ.setdefault("GROQ_API_KEY", "")
if not os.environ["GROQ_API_KEY"]:
    os.environ["GROQ_API_KEY"] = os.environ.get("GEMINI_API_KEY_2", "")

PICK = ["h01", "h11", "h06"]
AS = {"mona": ("sara", 1.0), "hagga": ("teta", 0.94), "zado": ("zado", 1.12)}
with open(os.path.join(ROOT, "src", "eg", "lines.json"), encoding="utf-8") as f:
    lines = {l["id"]: l for l in json.load(f)}
os.makedirs(os.path.join(ROOT, "out"), exist_ok=True)


def join(files, name):
    args = [a for f in files for a in ("-i", f)]
    graph = "".join(f"[{i}:a]apad=pad_dur=0.6[a{i}];" for i in range(len(files)))
    graph += "".join(f"[a{i}]" for i in range(len(files))) + f"concat=n={len(files)}:v=0:a=1"
    ffmpeg(*args, "-filter_complex", graph, os.path.join(ROOT, "out", name))


with tempfile.TemporaryDirectory() as tmp:
    made = []
    for i in PICK:
        who, pitch = AS[lines[i]["who"]]
        raw, out = os.path.join(tmp, i), os.path.join(tmp, i + ".mp3")
        with open(raw, "wb") as f:
            f.write(groq({"who": who, "text": lines[i]["text"]}))
        fit(raw, out, 100, pitch)
        made.append(out)
    join(made, "sample-groq.mp3")
join([os.path.join(ROOT, "public", "voice", "eg", "hama", i + ".mp3") for i in PICK], "sample-edge.mp3")

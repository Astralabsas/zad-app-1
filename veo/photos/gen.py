"""One photo per call: python3 gen.py ID. Reads prompts.json, writes out/ID.png. Runs in CI only."""
import json, os, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
d = json.load(open(here + "/prompts.json"))
i = sys.argv[1]
s = next(x for x in d["shots"] if x["id"] == i)
refs = [a for r in s.get("ref", ["zado_happy"]) for a in ("-r", f"{here}/ref/{r}.png")]
os.makedirs("out", exist_ok=True)
prompt = s["p"] + ("" if s.get("raw") else " " + d["look"]) if s.get("plain") else " ".join([s["p"], d["zado"], *(d["kin"][k] for k in s.get("kin", [])), d["look"]])
subprocess.run([os.environ["SD"], "--diffusion-model", "m/dit.gguf", "--vae", "m/vae.safetensors", "--llm", "m/llm.gguf",
    *refs, "-p", prompt, "--cfg-scale", "1.0", "--sampling-method", "euler", "--steps", str(s.get("steps", 4)),
    "-W", str(s.get("w", 1088)), "-H", str(s.get("h", 1360)), "-s", str(s.get("seed", 7)),
    "--diffusion-fa", "--vae-tiling", "-o", f"out/{i}.png"], check=True)
assert os.path.getsize(f"out/{i}.png") > 100_000

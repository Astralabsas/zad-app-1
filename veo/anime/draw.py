"""One key frame per call: python3 draw.py ID. Writes out/ID.png. Runs in CI only."""
import json, os, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)); d = json.load(open(here + "/shots.json"))
i = sys.argv[1]; s = next(x for x in d["shots"] if x["id"] == i)
refs = [a for r in s.get("ref", []) for a in ("-r", f"{here}/ref/{r}.png")]
prompt = " ".join([s["p"], *(d[k] for k, f in (("zado", "zado"), ("family", "fam")) if s.get(f)), d["look"]])
os.makedirs("out", exist_ok=True)
subprocess.run([os.environ["SD"], "--diffusion-model", "m/dit.gguf", "--vae", "m/vae.safetensors", "--llm", "m/llm.gguf",
    *refs, "-p", prompt, "--cfg-scale", "1.0", "--sampling-method", "euler", "--steps", "4", "-W", "704", "-H", "1280",
    "-s", str(s.get("seed", 7)), "--diffusion-fa", "--vae-tiling", "-o", f"out/{i}.png"], check=True)
assert os.path.getsize(f"out/{i}.png") > 100_000

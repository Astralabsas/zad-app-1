# Runs on Kaggle's free GPU: Index-AniSora V3.2 (Apache-2.0) moves the key frames. JOBS is filled in by the workflow.
import base64, glob, json, os, queue, subprocess, sys, threading, time, urllib.request as U
JOBS = json.loads(r"""@@JOBS@@""")
W, H, STEPS, HIGH = 480, 832, 8, 3   # official: 8 steps, shift 5, guidance 1; high-noise expert until sigma 0.9 = 3 steps
R, OUT = "/tmp/ComfyUI", "/kaggle/working"
sh = lambda c: subprocess.run(c, shell=True, check=True)
sh("nvidia-smi -L && free -g | head -2; df -h /tmp | tail -1")
sh(f"git clone -q --depth 1 https://github.com/comfyanonymous/ComfyUI {R} && git clone -q --depth 1 https://github.com/city96/ComfyUI-GGUF {R}/custom_nodes/ComfyUI-GGUF")
sh(f"grep -vE '^(torch|torchvision|torchaudio)([=<> ]|$)' {R}/requirements.txt > /tmp/r.txt; {sys.executable} -m pip install -q -r /tmp/r.txt gguf sentencepiece protobuf")
HF, G, C = "https://huggingface.co/", "youcef079/Index-Anisora-V3.2-GGUF/resolve/main/", "Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/"
files = {"unet/high.gguf": G + "High/Index-Anisora-V3.2-High-Q4_0.gguf", "unet/low.gguf": G + "Index-Anisora-V3.2-Low-Q4_K_M.gguf",
         "text_encoders/t5.safetensors": C + "text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors", "vae/vae.safetensors": C + "vae/wan_2.1_vae.safetensors"}
ps = [subprocess.Popen(["curl", "-sSfL", "--retry", "5", "--create-dirs", "-o", f"{R}/models/{k}", HF + v]) for k, v in files.items()]
assert not any([p.wait() for p in ps]), "model download failed"
def api(g, path, data=None):
    r = U.Request(f"http://127.0.0.1:{8188 + g}{path}", json.dumps(data).encode() if data else None, {"Content-Type": "application/json"})
    return json.load(U.urlopen(r, timeout=60))
def start(g, *extra):
    p = subprocess.Popen([sys.executable, "main.py", "--port", str(8188 + g), "--disable-auto-launch", *extra], cwd=R, env={**os.environ, "CUDA_VISIBLE_DEVICES": str(g)},
                         stdout=open(f"{OUT}/comfy{g}.log", "a"), stderr=subprocess.STDOUT)
    for _ in range(120):
        try: api(g, "/queue"); return p
        except Exception:
            if p.poll() is not None: break
            time.sleep(2)
    raise RuntimeError(open(f"{OUT}/comfy{g}.log").read()[-2000:])
def graph(j):
    n = lambda t, **i: {"class_type": t, "inputs": i}
    ks = lambda m, lat, a, b, add: n("KSamplerAdvanced", model=[m, 0], add_noise=add, noise_seed=j["seed"], steps=STEPS, cfg=1.0, sampler_name="euler", scheduler="simple",
        positive=["i2v", 0], negative=["i2v", 1], latent_image=lat, start_at_step=a, end_at_step=b, return_with_leftover_noise="enable" if add == "enable" else "disable")
    return {"h": n("UnetLoaderGGUF", unet_name="high.gguf"), "l": n("UnetLoaderGGUF", unet_name="low.gguf"),
        "hs": n("ModelSamplingSD3", model=["h", 0], shift=5.0), "ls": n("ModelSamplingSD3", model=["l", 0], shift=5.0),
        "clip": n("CLIPLoader", clip_name="t5.safetensors", type="wan"), "vae": n("VAELoader", vae_name="vae.safetensors"),
        "img": n("LoadImage", image=j["id"] + ".webp"), "pos": n("CLIPTextEncode", clip=["clip", 0], text=j["p"]), "neg": n("CLIPTextEncode", clip=["clip", 0], text=""),
        "i2v": n("WanImageToVideo", positive=["pos", 0], negative=["neg", 0], vae=["vae", 0], start_image=["img", 0], width=W, height=H, length=j["n"], batch_size=1),
        "k1": ks("hs", ["i2v", 2], 0, HIGH, "enable"), "k2": ks("ls", ["k1", 0], HIGH, 10000, "disable"),
        "dec": n("VAEDecodeTiled", samples=["k2", 0], vae=["vae", 0], tile_size=256, overlap=64, temporal_size=64, temporal_overlap=8),
        "save": n("SaveImage", images=["dec", 0], filename_prefix=j["id"])}
todo, tries, done = queue.Queue(), {}, []
for j in JOBS: todo.put(j)
def worker(g):  # one ComfyUI per GPU, both taking shots from the same list
    time.sleep(90 * g)  # let the first one fill the page cache
    srv = start(g)
    while True:
        try: j = todo.get_nowait()
        except queue.Empty: break
        t = time.time()
        try:
            open(f"{R}/input/{j['id']}.webp", "wb").write(base64.b64decode(j["img64"]))
            for f in glob.glob(f"{R}/output/{j['id']}_*.png"): os.remove(f)
            pid = api(g, "/prompt", {"prompt": graph(j)})["prompt_id"]
            while not (h := api(g, f"/history/{pid}")):
                assert srv.poll() is None, "ComfyUI died (memory?)"
                time.sleep(5)
            assert h[pid]["status"]["status_str"] == "success", json.dumps(h[pid]["status"])[-1500:]
            assert len(glob.glob(f"{R}/output/{j['id']}_*.png")) == j["n"], "missing frames"
            sh(f"ffmpeg -v error -y -framerate 16 -i {R}/output/{j['id']}_%05d_.png -c:v libx264 -crf 12 -pix_fmt yuv420p {OUT}/{j['id']}.mp4")
            done.append(j["id"]); print(j["id"], "ok", round(time.time() - t), "s on gpu", g, flush=True)
        except Exception as e:
            print(j["id"], "FAILED on gpu", g, getattr(e, "read", lambda: b"")()[-1500:], repr(e)[-1500:], flush=True)
            tries[j["id"]] = tries.get(j["id"], 0) + 1
            if tries[j["id"]] < 3: todo.put(j)
            srv.kill(); srv.wait()
            if g: return  # memory did not stretch to two: leave the rest to the first GPU
            srv = start(g, "--lowvram", "--cache-none")
    srv.terminate()
ts = [threading.Thread(target=worker, args=(g,)) for g in (0, 1)]
[t.start() for t in ts]; [t.join() for t in ts]
sh("free -g | head -2")
bad = [j["id"] for j in JOBS if j["id"] not in done]
if not todo.empty() and bad: worker(0)  # shots handed back after the first GPU had already finished
bad = [j["id"] for j in JOBS if j["id"] not in done]
sys.exit(f"failed: {bad}" if bad else 0)

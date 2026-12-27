"""Multi-view image -> textured GLB of Mini Zado via the TRELLIS Hugging Face space (ZeroGPU, free quota with HF_TOKEN).
python trellis_mv.py <views_dir> <out.glb>   views: front, threequarter, side_a, side_b, back (.png, white background)
"""
import os, shutil, sys
from gradio_client import Client, handle_file

views_dir, out = sys.argv[1], sys.argv[2]
c = Client("trellis-community/TRELLIS", token=os.environ.get("HF_TOKEN") or None, verbose=False)
c.predict(api_name="/start_session")
pre = []
for v in ("front", "threequarter", "side_a", "side_b", "back"):
    p = c.predict(image=handle_file(os.path.join(views_dir, f"{v}.png")), api_name="/preprocess_image")
    pre.append(p["path"] if isinstance(p, dict) else p)
r = c.predict(image=handle_file(pre[0]), multiimages=[{"image": handle_file(p), "caption": None} for p in pre],
              seed=7, ss_guidance_strength=7.5, ss_sampling_steps=12, slat_guidance_strength=3.0, slat_sampling_steps=12,
              multiimage_algo="stochastic", mesh_simplify=0.9, texture_size=2048, api_name="/generate_and_extract_glb")
shutil.copy(r[1], out)
assert os.path.getsize(out) > 100_000, "GLB too small"
print("GLB", out, os.path.getsize(out))

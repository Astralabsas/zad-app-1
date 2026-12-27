"""frames/*.png -> hf/assets/keys/<id>.jpg (background plate) + <id>_fg.png (rembg cutout). Runs in CI."""
import glob, os
from PIL import Image
from rembg import remove, new_session

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "zado-trend")
OUT = os.path.join(ROOT, "hf", "assets", "keys")
IDS = {"s1_eyes": "s1", "s2_pose": "s2", "s3_najd": "s3", "s4_jeddah": "s4",
       "s5_riyadh": "s5", "s6_storm": "s6", "s7_dawn": "s7"}
SIZE = (1080, 1920)
os.makedirs(OUT, exist_ok=True)
session = new_session("isnet-general-use")
done = []
for f in sorted(glob.glob(os.path.join(ROOT, "frames", "*.png"))):
    name = os.path.splitext(os.path.basename(f))[0]
    if name not in IDS:
        print("skip", name); continue
    sid = IDS[name]
    img = Image.open(f).convert("RGB").resize(SIZE, Image.LANCZOS)
    img.save(f"{OUT}/{sid}.jpg", quality=92)
    remove(img, session=session).save(f"{OUT}/{sid}_fg.png")
    done.append(sid)
assert done, "no frames processed"
for sid in done:
    assert Image.open(f"{OUT}/{sid}.jpg").size == SIZE, sid
    fg = Image.open(f"{OUT}/{sid}_fg.png")
    assert fg.size == SIZE and fg.mode == "RGBA" and fg.getchannel("A").getextrema()[1] > 0, sid
print("ok", done)

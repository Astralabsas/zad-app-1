"""check.py FILM [--frames N] [--size WxH] [--sheet OUT.png] [--ffmpeg PATH] : size, length, black, blown-out, frozen and one-frame glitches, loudness. Exit 1 on a hard failure. Needs numpy, pillow, ffmpeg."""
import argparse, re, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw
W, H = 108, 192
a = argparse.ArgumentParser(); a.add_argument("film"); a.add_argument("--frames", type=int); a.add_argument("--size"); a.add_argument("--sheet"); a.add_argument("--ffmpeg", default="ffmpeg"); a = a.parse_args()
snd = subprocess.Popen([a.ffmpeg, "-hide_banner", "-nostats", "-i", a.film, "-vn", "-af", "ebur128=peak=true", "-f", "null", "-"], stderr=subprocess.PIPE, text=True)
raw = subprocess.run([a.ffmpeg, "-v", "error", "-i", a.film, "-vf", f"scale={W}:{H}:flags=area", "-pix_fmt", "rgb24", "-fps_mode", "passthrough", "-f", "rawvideo", "-"], stdout=subprocess.PIPE, check=True).stdout
v = np.frombuffer(raw, "u1").reshape(-1, H, W, 3); info = snd.communicate()[1]; n = len(v); f = v.astype("f4") / 255; mean = f.mean((1, 2, 3)); d = np.r_[0, np.abs(f[1:] - f[:-1]).mean((1, 2, 3))]
size = re.search(r"Video:.*?(\d{3,5}x\d{3,5})", info); size = size and size.group(1); bad = []


def runs(m, k=1):   # stretches of at least k frames, 1-based
    o, s = [], None
    for i, x in enumerate([*m, False]):
        if x and s is None: s = i
        if not x and s is not None: o += [(s + 1, i)] if i - s >= k else []; s = None
    return o


if a.frames and n != a.frames: bad.append(f"{n} frames, expected {a.frames}")
if a.size and size != a.size: bad.append(f"size {size}, expected {a.size}")
if "Audio:" not in info: bad.append("no sound track")
back = np.r_[[0, 0], np.abs(f[2:] - f[:-2]).mean((1, 2, 3))]      # a glitch: one frame differs, the next is back
gl = [i + 1 for i in range(1, n - 1) if d[i] > .10 and d[i + 1] > .10 and back[i + 1] < .03]
print("size", size, "| frames", n); print("black", runs(mean < .012, 3)); print("blown out", runs(mean > .85, 2)); print("frozen", runs(d < .0004, 12)); print("one-frame glitches", gl)
if "Audio:" in info: print("loudness", re.findall(r"I:\s+(-?[\d.]+) LUFS", info)[-1], "LUFS, peak", re.findall(r"Peak:\s+(-?[\d.]+|-inf) dBFS", info)[-1], "dBFS")
if a.sheet:
    c = 12; idx = np.linspace(0, n - 1, 60).astype(int); s = Image.new("RGB", (c * W, 5 * H))
    for k, i in enumerate(idx): im = Image.fromarray(v[i]); ImageDraw.Draw(im).text((3, 2), str(i + 1), fill="yellow"); s.paste(im, (k % c * W, k // c * H))
    s.save(a.sheet)
print("FAIL " + "; ".join(bad) if bad else "PASS (hard checks only: look at the sheet, and listen)"); sys.exit(bool(bad))

"""Turn a small 16 fps Wan clip into 1080x1920 at 24 fps.

Real-ESRGAN's animation model (realesr-animevideov3, BSD-3) redraws the ink lines; motion between frames comes from ffmpeg.
usage: sharpen.py FFMPEG MODEL.pth IN.mp4 OUT.mp4 [first_frame count]
"""
import subprocess, sys
import numpy as np, torch
from torch import nn

OUT_W, OUT_H, FPS = 1080, 1920, 24


class Net(nn.Module):  # the SRVGGNetCompact layout the weights were trained with
    def __init__(self, nf=64, n=16, up=4):
        super().__init__()
        b = [nn.Conv2d(3, nf, 3, 1, 1), nn.PReLU(nf)]
        for _ in range(n):
            b += [nn.Conv2d(nf, nf, 3, 1, 1), nn.PReLU(nf)]
        self.body = nn.ModuleList(b + [nn.Conv2d(nf, 3 * up * up, 3, 1, 1)])
        self.up, self.shuffle = up, nn.PixelShuffle(up)

    def forward(self, x):
        y = x
        for m in self.body:
            y = m(y)
        return self.shuffle(y) + nn.functional.interpolate(x, scale_factor=self.up, mode="nearest")


def main(ff, model, src, dst, first=0, count=10**9):
    net = Net().eval()
    net.load_state_dict(torch.load(model, map_location="cpu", weights_only=True)["params"])
    info = subprocess.run([ff, "-hide_banner", "-i", src], capture_output=True, text=True).stderr
    w, h = map(int, next(p for p in info.replace(",", " ").split() if p.count("x") == 1 and p.replace("x", "").isdigit() and len(p) > 5).split("x"))
    rd = subprocess.Popen([ff, "-v", "error", "-i", src, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], stdout=subprocess.PIPE)
    wr = subprocess.Popen([ff, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w * 4}x{h * 4}", "-r", "16", "-i", "-",
                           "-vf", f"scale={OUT_W}:{OUT_H}:force_original_aspect_ratio=increase:flags=lanczos,crop={OUT_W}:{OUT_H}",
                           "-c:v", "libx264", "-crf", "12", "-preset", "veryfast", "-pix_fmt", "yuv420p", dst], stdin=subprocess.PIPE)
    n = 0
    with torch.inference_mode():
        while len(buf := rd.stdout.read(w * h * 3)) == w * h * 3:
            if first <= n < first + count:
                x = torch.from_numpy(np.frombuffer(buf, np.uint8).copy()).view(1, h, w, 3).permute(0, 3, 1, 2).float() / 255
                y = net(x).clamp(0, 1)[0].permute(1, 2, 0).mul(255).round().byte()
                wr.stdin.write(y.numpy().tobytes())
            n += 1
    wr.stdin.close()
    assert wr.wait() == 0 and rd.wait() == 0
    print(dst, "frames", min(n - first, count))


if __name__ == "__main__":
    main(*sys.argv[1:5], *map(int, sys.argv[5:7]))

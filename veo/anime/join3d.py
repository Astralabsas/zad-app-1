"""Frames of one or more 3D shots -> film: python3 join3d.py FRAMES_ROOT OUT.mp4 WIDTH shot[:impact,impact] ... An impact turns three frames into pure black and white ink, the way a studio draws the instant of a blow."""
import cv2, glob, numpy as np, subprocess, sys, imageio_ffmpeg
def ink(f, flip):
    k = f.shape[1] / 1080; g = cv2.GaussianBlur(cv2.cvtColor(f, cv2.COLOR_BGR2GRAY), (0, 0), 2.2 * k); b = np.where((g > cv2.GaussianBlur(g, (0, 0), 45 * k) + 4) | (g > 205), 255, 0).astype(np.uint8); b = cv2.medianBlur(b, max(3, int(7 * k) | 1)); b = 255 - b if flip else b
    return cv2.cvtColor(cv2.GaussianBlur(b, (0, 0), .8), cv2.COLOR_GRAY2BGR)
if __name__ == "__main__":
    root, out, W = sys.argv[1], sys.argv[2], int(sys.argv[3]); H = W * 16 // 9
    p = subprocess.Popen([imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "bgr24", "-s", f"{W}x{H}", "-r", "24", "-i", "-", "-c:v", "libx264", "-crf", "16", "-preset", "medium", "-pix_fmt", "yuv420p", "-movflags", "+faststart", out], stdin=subprocess.PIPE); n = 0
    for a in sys.argv[4:]:
        s, _, hit = a.partition(":"); hit = [int(x) for x in hit.split(",") if x]; fs = sorted(glob.glob(f"{root}/{s}/*.jpg")); assert fs, s; assert [int(f[-8:-4]) for f in fs] == list(range(1, len(fs) + 1)), f"{s}: frames missing"
        for i, x in enumerate(fs, 1):
            f = cv2.resize(cv2.imread(x), (W, H), interpolation=cv2.INTER_LANCZOS4)
            for h in hit:
                if h <= i < h + 3: f = ink(f, i < h + 2)
            p.stdin.write(f.tobytes()); n += 1
    p.stdin.close(); assert p.wait() == 0; print(n, "frames", n / 24, "s")

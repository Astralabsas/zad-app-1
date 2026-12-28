"""90s family-film colour: python film90.py IN OUT.jpg. Muted, warm brown, soft highlights, lamp glow, fine grain. 1080 wide."""
import sys
import cv2
import numpy as np

def grade(im, w=1080, seed=1):
    im = cv2.resize(im, (w, round(im.shape[0] * w / im.shape[1])), interpolation=cv2.INTER_LANCZOS4)
    f = cv2.GaussianBlur(im, (0, 0), w / 1500).astype(np.float32) / 255
    hot = np.clip(f.max(2, keepdims=True) - .72, 0, 1) * f                     # lamps bleed a warm halo into the film
    f = 1 - (1 - f) * (1 - np.clip(cv2.GaussianBlur(hot, (0, 0), w / 45) * np.float32([.5, .9, 1.5]), 0, 1))
    lab = cv2.cvtColor(np.clip(f, 0, 1).astype(np.float32), cv2.COLOR_BGR2LAB); L = lab[..., 0]
    med = float(np.median(L)); g = float(np.clip(np.log(.42) / np.log(max(med, 5) / 100), 1, 1.75))
    L2 = 4 + 74 * (L / 100) ** g                                              # lifted blacks, no pure white
    a, b = lab[..., 1], lab[..., 2]; cold = np.clip(-b / 40, 0, 1)            # blue skies lose the most colour
    k = .60 - .25 * cold; mid = np.sin(np.pi * np.clip(L2 / 80, 0, 1)) * .5 + .5
    out = cv2.cvtColor(np.dstack([L2, a * k * (1 - .7 * cold) + 4 * mid * (1 - cold), b * k + 6 * mid]).astype(np.float32), cv2.COLOR_LAB2BGR)
    r = np.random.default_rng(seed).standard_normal(out.shape[:2]).astype(np.float32)
    out += cv2.GaussianBlur(r, (0, 0), .9)[..., None] * .028
    return (np.clip(out, 0, 1) * 255).astype(np.uint8)

if __name__ == "__main__":
    cv2.imwrite(sys.argv[2], grade(cv2.imread(sys.argv[1])), [1, 95])

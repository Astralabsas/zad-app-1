"""Cut Zado poses out of ref/zado_sheet.jpg into transparent PNGs for the Hyperframes video.
Background = light, low-saturation pixels connected to the crop border; then keep the largest blob
(drops labels, arrows, sparkles)."""
import sys, numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

S = 1.04  # sheet was measured on a 2212px-wide preview of the 2304px original
BOX = {  # name: (x0, y0, x1, y1) in preview pixels
    "hero": (110, 300, 935, 1125), "front": (1100, 380, 1440, 762),
    "side": (1478, 380, 1732, 762), "back": (1768, 380, 2110, 762),
    "travel": (1118, 955, 1372, 1185), "agent": (1392, 945, 1680, 1205),
    "happy": (92, 1300, 312, 1532), "thinking": (348, 1300, 558, 1532),
    "idea": (578, 1295, 792, 1532), "helpful": (822, 1295, 1068, 1532),
    "kitchen": (1132, 1285, 1340, 1532), "sprout": (1392, 1308, 1487, 1405),
}

def cut(img, box):
    x0, y0, x1, y1 = (round(v * S) for v in box)
    a = np.asarray(img.crop((x0, y0, x1, y1)).convert("RGB")).astype(int)
    mx, mn = a.max(2), a.min(2)
    bg = (mn > 205) & (mx - mn < 22)
    lab, _ = ndimage.label(bg)
    edge = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])) - {0}
    fg = ~np.isin(lab, list(edge))
    # opening detaches the sheet's thin grid lines; regrow to the original edge afterwards
    core = ndimage.binary_opening(fg, np.ones((7, 7)))
    lab2, n = ndimage.label(core)
    if n:
        sizes = ndimage.sum(core, lab2, range(1, n + 1))
        fg = fg & ndimage.binary_dilation(lab2 == (1 + int(np.argmax(sizes))), iterations=4)
    fg = ndimage.binary_fill_holes(fg)
    alpha = Image.fromarray((fg * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.2))
    out = Image.fromarray(a.astype("uint8")).convert("RGBA")
    out.putalpha(alpha)
    return out.crop(out.getbbox())

if __name__ == "__main__":
    sheet, outdir = sys.argv[1], sys.argv[2]
    img = Image.open(sheet)
    assert img.size == (2304, 1728), img.size
    for name, box in BOX.items():
        p = cut(img, box)
        assert p.size[0] > 40 and p.size[1] > 40, name
        p.save(f"{outdir}/{name}.png", optimize=True)
        print(name, p.size)

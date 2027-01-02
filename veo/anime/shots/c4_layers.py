"""Cut key/k4.jpg into the layers that shots/c4.py moves: the ground and houses, Reem, the sprout, and Reem's closed eyes.

usage: NN=models python3 shots/c4_layers.py OUT_DIR
"""
import os, sys
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, here)
import cv2, numpy as np
import rig
from rig import H, W, step

O = sys.argv[1] + "/"; os.makedirs(O, exist_ok=True)
im = rig.read(f"{here}/key/k4.jpg")
up = rig.read(O + "up.png") if os.path.exists(O + "up.png") else rig.up4(im)  # the slow part (20 s), kept between runs
rig.save(O + "up.png", up); im = cv2.resize(up, (W, H), interpolation=cv2.INTER_AREA)
near, who = rig.near(im), rig.people(im)
disk = lambda r: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))
blur = lambda a, r: cv2.GaussianBlur(a.astype(np.float32), (0, 0), r)

# ---- the sprout: its green, plus the ink line around it
b = (0, 780, 290, 1225); g = up[b[1] * 4:b[3] * 4, b[0] * 4:b[2] * 4]; hsv = cv2.cvtColor(g, cv2.COLOR_RGB2HSV)


def largest(a):
    _, l, st, _ = cv2.connectedComponentsWithStats(a.astype(np.uint8)); return (l == 1 + st[1:, 4].argmax()).astype(np.uint8)


green = largest(cv2.morphologyEx(((hsv[..., 0] > 62) & (hsv[..., 0] < 140) & (hsv[..., 1] > .35)).astype(np.uint8), cv2.MORPH_CLOSE, disk(12)))
sp = largest(cv2.morphologyEx(cv2.morphologyEx(green | (cv2.dilate(green, disk(19)) & (g.max(-1) < .38)), cv2.MORPH_OPEN, disk(3)), cv2.MORPH_CLOSE, disk(5)))
sp[(1206 - b[1]) * 4:] = 0
a = step(.35, .75, blur(sp, 2.2)); np.save(O + "sprout.npy", np.concatenate([g * a[..., None], a[..., None]], -1).astype(np.float16))
plant = np.zeros((H * 4, W * 4), np.uint8); plant[b[1] * 4:b[3] * 4, b[0] * 4:b[2] * 4] = sp

# ---- Reem, three times the size of the drawing. First the water is painted out of the flask's mouth
r = up.copy(); c = (slice(600 * 4, 728 * 4), slice(146 * 4, 274 * 4)); f = r[c]
yy, xx = np.mgrid[600 * 4:728 * 4, 146 * 4:274 * 4] / 4
water = (f.min(-1) > .45) & (f.max(-1) - f.min(-1) < .3) & (abs(xx - 212) < 14) & (yy > 654)
r[c] = rig.fill(f, cv2.dilate(water.astype(np.uint8), disk(17)) > 0)
k = 3; r = cv2.resize(r, (W * k, H * k), interpolation=cv2.INTER_AREA); yy, xx = np.mgrid[0:H * k, 0:W * k] / k
m = (cv2.resize(who, (W * k, H * k), interpolation=cv2.INTER_CUBIC) > .5).astype(np.uint8)
cv2.fillPoly(m, [np.array([(289, 560), (295, 554), (302, 555), (314, 577), (306, 579)]) * k], 1)          # the finger behind the flask
m |= cv2.dilate(m, disk(4 * k)) & (r.max(-1) < .30) & ~((xx < 192) & (yy < 594))                            # take the whole ink line
m = cv2.morphologyEx(cv2.morphologyEx(m, cv2.MORPH_CLOSE, disk(4)), cv2.MORPH_OPEN, disk(3))
m[(xx > 188) & (xx < 262) & (yy > np.interp(xx, [188, 192, 223, 240, 262], [679, 681.5, 694.5, 699, 702]))] = 0          # no drop under the lip
m = largest(m); box = (146, 196, 740, 1216); cut = (slice(box[1] * k, box[3] * k), slice(box[0] * k, box[2] * k))
a = step(.4, .85, blur(m, 1.3))[cut]
solid = (a > .97).astype(np.float32); ink = blur(r[cut] * solid[..., None], 3) / (blur(solid, 3)[..., None] + 1e-4)
rgb = np.where(a[..., None] > .97, r[cut], ink).clip(0, 1); np.save(O + "reem.npy", np.concatenate([rgb * a[..., None], a[..., None]], -1).astype(np.float16))
who = cv2.resize(m.astype(np.float32), (W, H), interpolation=cv2.INTER_AREA)

# ---- her closed eyes: skin over the eye, one thick curved lash line, a thin crease
e = (364, 378, 484, 458); q = 6; E = cv2.resize(up[e[1] * 4:e[3] * 4, e[0] * 4:e[2] * 4], None, fx=q / 4, fy=q / 4, interpolation=cv2.INTER_CUBIC)
ey, ex = np.mgrid[0:E.shape[0], 0:E.shape[1]] / q; ex += e[0]; ey += e[1]
near_eye = ((((ex - 447) / 30) ** 2 + ((ey - 415) / 29) ** 2 < 1) | (abs(ex - 430) < 12)) & (ey > 384) & (ey < 446)
rim = np.interp(ey, [400, 412, 425, 437, 448], [374, 377.5, 382.5, 387, 393])            # her face ends here: the far eye sits right on the edge
far_eye = (ex < 400) & (ey > 399) & (ey < 449) & (ex > rim - 12)
eye = near_eye | far_eye; sk = (E[..., 0] > .72) & (E[..., 1] > .45) & (E[..., 2] < .55) & ~eye & (ex > 398)
skin = np.where(eye[..., None], blur(E * sk[..., None], 75) / (blur(sk, 75)[..., None] + 1e-6), E).astype(np.float32)
pen = np.zeros(E.shape[:2], np.uint8)


def stroke(pts, wide):
    """A pen line through pts, thin at both ends."""
    t = np.linspace(0, 1, 90); p = np.array(pts, float); n = len(p) - 1
    bez = sum(np.prod([(n - j) / (j + 1) for j in range(i)]) * t[:, None] ** i * (1 - t[:, None]) ** (n - i) * p[i] for i in range(n + 1))
    for (x, y), s in zip(bez, t):
        cv2.circle(skin, (round((x - e[0]) * q * 16), round((y - e[1]) * q * 16)), round(wide * (.25 + .75 * np.sin(np.pi * s) ** .6) * q * 8), (.07, .05, .04), -1, cv2.LINE_AA, 4)
        cv2.circle(pen, (round((x - e[0]) * q * 16), round((y - e[1]) * q * 16)), round(wide * (.25 + .75 * np.sin(np.pi * s) ** .6) * q * 8) + 8, 1, -1, cv2.LINE_8, 4)


stroke([(423, 424), (436, 439), (457, 440), (472, 423)], 5); stroke([(430, 408), (444, 403), (461, 407)], 1.6); stroke([(423, 424), (419, 427), (417, 431)], 2.6)
stroke([(374, 398), (379, 414), (386, 436), (394, 449)], 4); stroke([(381, 427), (388, 437), (397, 433)], 4); stroke([(381, 427), (377, 430), (374, 433)], 2.6)
al = np.clip(blur(eye, 6) * 1.6, 0, 1); al = np.maximum(al, blur((np.abs(skin - E).sum(-1) > .05), 2) > .2); al = blur(al, 2)
inside = cv2.resize(who[e[1]:e[3], e[0]:e[2]], (E.shape[1], E.shape[0])) > .5; al *= blur((inside & (ex > rim)) | (pen > 0), 1.5); np.save(O + "shut.npy", np.concatenate([skin * al[..., None], al[..., None]], -1).astype(np.float16))

# ---- and her smile, for when the ground lights up
e = (392, 476, 452, 528); E = cv2.resize(up[e[1] * 4:e[3] * 4, e[0] * 4:e[2] * 4], None, fx=q / 4, fy=q / 4, interpolation=cv2.INTER_CUBIC)
ey, ex = np.mgrid[0:E.shape[0], 0:E.shape[1]] / q; ex += e[0]; ey += e[1]; pen = np.zeros(E.shape[:2], np.uint8)
old = ((ex - 421) / 20) ** 2 + ((ey - 502) / 15) ** 2 < 1; sk = ~old & (E[..., 0] > .72) & (E[..., 2] < .55)
skin = np.where(old[..., None], blur(E * sk[..., None], 40) / (blur(sk, 40)[..., None] + 1e-6), E).astype(np.float32)
curve = lambda a, b, c: np.array([(1 - t) ** 2 * np.array(a) + 2 * t * (1 - t) * np.array(b) + t * t * np.array(c) for t in np.linspace(0, 1, 40)])
up_lip, low_lip = curve((407, 494), (419, 501.5), (435, 495)), curve((407, 494), (418, 521), (435, 495))
cv2.fillPoly(skin, [np.round((np.concatenate([up_lip, low_lip[::-1]]) - e[:2]) * q * 16).astype(np.int32)], (.43, .14, .12), cv2.LINE_AA, 4)
cv2.fillPoly(skin, [np.round((np.concatenate([curve((411, 503.5), (419, 502), (430, 503)), curve((411, 503.5), (418, 516.5), (430, 503))[::-1]]) - e[:2]) * q * 16).astype(np.int32)], (.86, .42, .36), cv2.LINE_AA, 4)
stroke([(405, 492.5), (419, 501.5), (437, 493)], 2.9); stroke([(407, 494), (418, 521), (435, 495)], 2.3); stroke([(415, 517), (420, 518.5), (425, 517)], 1.3)
al = blur(np.clip(blur(old, 6) * 1.6, 0, 1), 2); np.save(O + "smile.npy", np.concatenate([skin * al[..., None], al[..., None]], -1).astype(np.float16))

if os.environ.get("EYES"): sys.exit()
# ---- what is behind them
hole = (cv2.dilate((who > .05).astype(np.uint8), disk(8)) | cv2.dilate((cv2.resize(plant.astype(np.float32), (W, H), interpolation=cv2.INTER_AREA) > .05).astype(np.uint8), disk(6))) > 0
hole |= (abs(np.arange(W)[None] - 211) < 26) & (np.arange(H)[:, None] > 680) & (np.arange(H)[:, None] < 796)  # the old drop
back = rig.fill(im, hole); keep = np.minimum(blur(~hole, 2), ~hole)
K = cv2.resize(keep.astype(np.float32), (W * 2, H * 2))[..., None]
big = cv2.resize(up, (W * 2, H * 2), interpolation=cv2.INTER_AREA) * K + cv2.resize(back, (W * 2, H * 2), interpolation=cv2.INTER_CUBIC) * (1 - K)
np.save(O + "bg.npy", big.astype(np.float16))
d = rig.near(np.clip(back, 0, 1)); A = np.stack([d[~hole], np.ones((~hole).sum())], 1); s, o = np.linalg.lstsq(A, near[~hole], rcond=None)[0]  # the two depth maps on one scale
np.savez(O + "maps.npz", bg=(d * s + o).astype(np.float32), near=near, who=who, hole=hole, im=im)

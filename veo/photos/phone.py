"""phone.py PHOTO SCREEN TOPCUT OUT x1,y1 x2,y2 x3,y3 x4,y4 : a real app screen on the phone in Zado's hand (corners TL TR BR BL)."""
import sys, cv2, numpy as np
im = cv2.imread(sys.argv[1]); sc = cv2.imread(sys.argv[2])[int(sys.argv[3]):]
q = np.float32([list(map(float, a.split(","))) for a in sys.argv[5:9]])
w, h = 600, int(600 * np.linalg.norm(q[3] - q[0]) / np.linalg.norm(q[1] - q[0]))
s = w / sc.shape[1]; sc = cv2.resize(sc, None, fx=s, fy=s, interpolation=cv2.INTER_AREA)[:h]
assert sc.shape[0] == h, ("screen too short", sc.shape, h)
r = 62; m = np.zeros((h, w), np.uint8)
cv2.rectangle(m, (r, 0), (w - r, h), 255, -1); cv2.rectangle(m, (0, r), (w, h - r), 255, -1)
for c in ((r, r), (w - r, r), (r, h - r), (w - r, h - r)): cv2.circle(m, c, r, 255, -1)
M = cv2.getPerspectiveTransform(np.float32([[0, 0], [w, 0], [w, h], [0, h]]), q)
size = (im.shape[1], im.shape[0])
a = cv2.warpPerspective(m, M, size, flags=cv2.INTER_AREA)[..., None] / 255.
W = cv2.warpPerspective(sc, M, size, flags=cv2.INTER_AREA)
cv2.imwrite(sys.argv[4], (W * .96 * a + im * (1 - a)).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 95])

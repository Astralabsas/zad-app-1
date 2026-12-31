"""Over the storm city, down to the one lit window: a mother, her girl and the bills, 5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="120", HIT="999", B="0,40,0")
from cast import *
W = lambda *p: Vector(p)
night((9, 55), door=60, moon=120, neon=60); dk = shine("sil", "#2a1210", 1)
person(5.98, 8.71, 1.12, dk, "woman", 1.02, .55); person(6.45, 8.71, .72, dk, "girl", 1.02, .2); R = random.Random(3)
for i in range(7): block(f"pile{i}", (6.17 + R.uniform(-.02, .02), 8.69, 1.1 + i * .035), (6.33 + R.uniform(-.02, .02), 8.715, 1.13 + i * .035), pm, 0, 0)
BL = [(R.uniform(-1, 1), R.uniform(0, 1), R.uniform(0, 6.28)) for _ in range(16)]; fly = [obj(f"fly{i}", [(-.1, -.14, 0), (.1, -.14, .02), (.1, .14, 0), (-.1, .14, .03)], [(0, 1, 2, 3)], pm, [(0, 0), (1, 0), (1, 1), (0, 1)]) for i in range(16)]
def bills_in(q):   # they race the camera to the window
    for i, (o, (a, b, c)) in enumerate(zip(fly, BL)): u = min(1, max(0, (q - 30 - b * 30) / 62)); s = u * u * (3 - 2 * u); p = W(-9 + a * 3, -12 + b * 3, 9 + a * 2).lerp(W(6.2 + a * .45, 8.5 - b * .5, 1.65 + .45 * math.sin(c)), s); o.location = p + W(.5 * math.sin(q * .13 + c), 0, .4 * math.cos(q * .11 + c)) * (1 - s * .85); o.rotation_euler = (q * .17 + c, q * .11, c)
TICK.append(bills_in); lamp("glow", "POINT", (6.2, 7.6, 1.7), "#ffb35c", .5, [(1, 60), (120, 90)])
shoot([[(1, (-26, -34, 24), (2, 10, 4), 52, 40, 14), (46, (-9, -13, 9), (5, 8, 2.5), 56, 22, -12), (84, (4.4, 3.2, 2.3), (6.1, 8.7, 1.65), 46, 5.6, -3), (120, (5.7, 5.6, 1.7), (6.2, 8.7, 1.62), 36, 3.1, 0)]], 0, .015)
play()

"""Everything he has, straight through its heart, 5 s"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ.update(END="120", HIT="57", B="1.0,8.3,3.4")
from cast import *
W = lambda *p: Vector(p)
build_giant(True); night((3, 57, 63), door=120, moon=130); A = W(-1.0, 2.55, 1.1); G = [dict(f=1, at=(1.1, 10.0, 0.), turn=-6., L=(150., 20.), R=(40., 24.), tip=-8.), dict(f=40, L=(160., 14.), tip=-12.), dict(f=57, L=(120., 30.), tip=-4.), dict(f=64, tip=-13., L=(50., 60.), R=(50., 60.), at=(1.2, 10.5, 0.), e="out"), dict(f=120, tip=-17., L=(30., 74.), R=(30., 74.))]
T = cmat(57, G)["body"] @ W(0, -1.0, 3.55); Z = [dict(f=1, at=(-1.35, 1.7, 0.), turn=172., face="set", L=(.35, .35, .95), R=(.75, .3, .95), open=(1, 1), sq=.18, lean=-6., aura=1.), dict(f=40, sq=.26, face="grit"), dict(f=47, sq=-.02, L=(-.2, -.95, 1.12), R=(.2, -.95, 1.12), big=(1.35, 1.35), face="shout", lean=8., wind=.5, turn=166., e="in"), dict(f=120, at=(-1.4, 1.45, 0.), wind=.6)]
M = zmat(49, Z); A = M @ W(0, -1.15, 1.12); beam(A, T + (T - A).normalized() * 1.6, 47, 57, 125, .85); ball = smooth(egg("charge", (0, 0, 0), (1, 1, 1), hue("mint"), line=0)); ball.visible_shadow = False
def grow(q): g = max(0, min(1, (q - 7) / 36)); ball.hide_render = not 7 <= q < 47; ball.scale = ((.05 + .2 * g + .015 * math.sin(q * 1.9)),) * 3; ball.location = zmat(q, Z) @ W(.55, .3, 1.0)
TICK.append(grow); blast(T, 57, 3.2, "mint", tuple(A - T), 150, 2400, 10, 16); shatter(G, T, 57, 1.7, (.8, 3.0, 1.6), ("body",), 3.); stomp((-1.35, 1.7), 47, 2.6, "mint"); rocks((-1.35, 2.2, 0), 47, 16, 2., 3.4); dust((-1.35, 1.6, .05), 47, 14, 2.2, .18, .4, True); scar((-1.35, 1.8), 47, 1.4, "mint"); ring(T, 65, 3.6, "mint", tuple(A - T), .02); ring(T, 73, 4.4, "mint", tuple(A - T), .02)
keylight([(1, (.35, .75, .55)), (46, FRONT)]); lamp("gather", "POINT", (-1.3, .8, 1.2), "#4dffd0", .3, [(1, 10), (44, 130), (47, 0), (120, 0)])
shoot([[(1, (.7, 4.2, .7), (-1.3, 1.8, 1.0), 46, 3.1, -6), (45, (.0, 3.6, .7), (-1.25, 1.8, 1.0), 40, 2.2, 5)], [(46, (.5, -2.3, 1.5), (-.4, 6.0, 1.9), 60, 4.6, 7), (57, (.3, -2.6, 1.7), (-.2, 8.0, 2.6), 60, 5.0, 3), (78, (.0, -3.2, 1.9), (-.1, 8.0, 2.7), 60, 6.0, -2)], [(79, (4.6, 3.6, 1.2), (.5, 9.6, 3.1), 64, 6.4, -8), (120, (3.9, 2.8, 1.0), (.7, 9.8, 3.2), 66, 7.0, 3)]], [(47, .12), (57, .32), (79, .1)], .03)
play(z=Z, g=G)

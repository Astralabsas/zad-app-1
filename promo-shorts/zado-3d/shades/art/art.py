"""Textures for the Zad motion film. `python art.py` writes every PNG next to this file."""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, features
from scipy import ndimage

assert features.check("raqm"), "raqm needed for Arabic shaping"
HERE = os.path.dirname(os.path.abspath(__file__))
CAIRO = os.path.join(HERE, "../wt/promo-shorts/zado-3d/fonts/cairo.ttf")
LALE = os.path.join(HERE, "../fonts/Lalezar-Regular.ttf")
RNG = np.random.default_rng(42)
S = 2  # supersample

_fc = {}
def font(size, wght=600, face=CAIRO):
    k = (round(size), wght, face)
    if k not in _fc:
        f = ImageFont.truetype(face, k[0], layout_engine=ImageFont.Layout.RAQM)
        if face == CAIRO:
            f.set_variation_by_axes([wght if a["name"] in (b"Weight", "Weight") else a["default"] for a in f.get_variation_axes()])
        _fc[k] = f
    return _fc[k]

def ar(n):
    return str(n).translate(str.maketrans("0123456789.", "٠١٢٣٤٥٦٧٨٩٫"))

def is_ar(s):
    return any("\u0621" <= c <= "\u064a" or c == "٪" for c in s)

class Pen:
    """ImageDraw in design coordinates, rendered at S x."""
    def __init__(self, img):
        self.img, self.d = img, ImageDraw.Draw(img)
    def _p(self, pts):
        return [(x * S, y * S) for x, y in pts]
    def line(self, pts, fill, w=2, closed=False):
        p = self._p(pts)
        if closed: p += p[:2]
        self.d.line(p, fill=fill, width=max(1, round(w * S)), joint="curve")
    def poly(self, pts, fill):
        self.d.polygon(self._p(pts), fill=fill)
    def rect(self, x0, y0, x1, y1, fill=None, outline=None, w=2, r=0):
        self.d.rounded_rectangle([x0*S, y0*S, x1*S, y1*S], radius=r*S, fill=fill, outline=outline, width=max(1, round(w*S)))
    def circle(self, cx, cy, r, fill=None, outline=None, w=2):
        self.d.ellipse([(cx-r)*S, (cy-r)*S, (cx+r)*S, (cy+r)*S], fill=fill, outline=outline, width=max(1, round(w*S)))
    def arc(self, cx, cy, r, a0, a1, fill, w=2):
        self.d.arc([(cx-r)*S, (cy-r)*S, (cx+r)*S, (cy+r)*S], a0, a1, fill=fill, width=max(1, round(w*S)))
    def text(self, x, y, s, size, fill, anchor="mm", wght=600, face=CAIRO, maxw=None):
        if fill == (24,84,100): fill = (52,132,150)  # dim text stays legible after blur
        dr = "rtl" if is_ar(s) else "ltr"
        while True:
            f = font(size*S, wght, face)
            if not maxw or self.d.textlength(s, font=f, direction=dr) <= maxw*S or size < 8: break
            size *= 0.95
        self.d.text((x*S, y*S), s, font=f, fill=fill, anchor=anchor, direction=dr)

def new(w, h, c, mode="RGB"):
    return Image.new(mode, (w*S, h*S), c)

def down(img, w, h):
    return img.resize((w, h), Image.LANCZOS)

def save(img, name):
    img.save(os.path.join(HERE, name), optimize=True)
    print(name, img.size, img.mode, os.path.getsize(os.path.join(HERE, name))//1024, "KB")

def noise(h, w, scale):
    """smooth value noise, mean 0, std 1"""
    a = RNG.standard_normal((int(h/scale)+3, int(w/scale)+3)).astype(np.float32)
    a = ndimage.zoom(a, scale, order=3 if scale > 1 else 1)[:h, :w]
    return (a - a.mean()) / (a.std() + 1e-6)

# ---------------------------------------------------------------- sunglasses
def catmull(pts, n=10, closed=True):
    out, N = [], len(pts)
    for i in range(N if closed else N-1):
        p0, p1, p2, p3 = (np.array(pts[(i+k-1) % N if closed else min(max(i+k-1, 0), N-1)], float) for k in range(4))
        for t in np.linspace(0, 1, n, endpoint=False):
            q = 0.5*(2*p1 + (p2-p0)*t + (2*p0-5*p1+4*p2-p3)*t*t + (3*p1-p0-3*p2+p3)*t**3)
            out.append(tuple(q))
    if not closed: out.append(tuple(pts[-1]))
    return out

RIM = [(.040,-.135),(.075,-.155),(.250,-.170),(.440,-.185),(.500,-.170),(.495,-.130),(.465,-.090),(.445,.030),
       (.400,.140),(.320,.180),(.200,.180),(.125,.150),(.085,.070),(.065,-.030),(.040,-.075)]
LENS = [(.100,-.095),(.150,-.115),(.280,-.125),(.410,-.130),(.432,-.100),(.420,-.010),(.385,.095),(.315,.138),
        (.215,.138),(.155,.115),(.122,.050),(.102,-.030)]

def glasses(cx, cy, w, poly):
    return [(cx + x*w, cy + y*w) for x, y in poly]

def emblem(p, cx, cy, w, frame, lens, glint=None):
    for s in (1, -1):
        p.poly(glasses(cx, cy, w*s if s > 0 else w, [(x*s, y) for x, y in catmull(RIM)] if s < 0 else catmull(RIM)), frame)
    p.poly(glasses(cx, cy, w, catmull([(-.075,-.13),(0,-.145),(.075,-.13),(.07,-.075),(0,-.095),(-.07,-.075)], 8)), frame)
    for s in (1, -1):
        p.poly(glasses(cx, cy, w, [(x*s, y) for x, y in catmull(LENS)]), lens)
        if glint:
            gx = .15 if s > 0 else -.40
            p.poly(glasses(cx, cy, w, [(gx+.05,-.09),(gx+.085,-.092),(gx+.015,.04),(gx-.005,.01)]), glint)
        p.circle(cx + s*w*.462, cy - w*.145, w*.011, fill=lens)

# ---------------------------------------------------------------- HUD
BG = (2,8,11); CY = (70,200,225); DC = (24,84,100); FA = (13,46,57); AM = (255,160,60); MI = (90,230,170); PF = (4,15,20); TX = (150,215,228)

def grid(p, x0, y0, x1, y1, step=48):
    for x in np.arange(x0, x1+1, step): p.line([(x,y0),(x,y1)], FA, 1.5)
    for y in np.arange(y0, y1+1, step): p.line([(x0,y),(x1,y)], FA, 1.5)

def code_rows(p, x0, y0, x1, y1, lh=26):
    for i in range(int((y1-y0)//lh)):
        y = y0 + i*lh + lh/2
        x = x0 + [0,0,28,56,28][RNG.integers(5)]
        p.text(x0-4, y, f"{0x1A0+i*4:03X}", 17, DC, "lm", 500)
        x += 56
        while x < x1-40:
            L = min(RNG.integers(18, 100), x1-x)
            p.rect(x, y-4, x+L, y+4, fill=[DC,DC,DC,(40,128,148)][RNG.integers(4)], r=2)
            x += L + 14
            if RNG.random() < .28: break

def target(p, cx, cy, r, col=CY):
    p.circle(cx, cy, r, outline=DC, w=1.5); p.circle(cx, cy, r*.66, outline=col, w=3); p.circle(cx, cy, r*.3, outline=DC, w=1.5)
    for a in (0, 90, 180, 270):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        p.line([(cx+c*r*.45, cy+s*r*.45), (cx+c*r*1.15, cy+s*r*1.15)], col, 3)
    for a in (30, 210): p.arc(cx, cy, r*.83, a, a+60, col, 6)
    p.circle(cx, cy, 6, fill=AM)

def chart(p, x0, y0, x1, y1, col=CY, fill=True, n=26):
    grid(p, x0, y0, x1, y1, max(36, (y1-y0)/4))
    xs = np.linspace(x0, x1, n)
    for k, c in ((0, col), (1, DC)):
        v = np.cumsum(RNG.standard_normal(n)); v = (v-v.min())/(np.ptp(v)+1e-6)
        ys = y1 - (.12 + .76*v)*(y1-y0)
        pts = list(zip(xs, ys))
        if fill and k == 0:
            for x in np.arange(x0, x1, 9): p.line([(x, np.interp(x, xs, ys)+6), (x, y1)], FA, 1.5)
        p.line(pts, c, 4 if k == 0 else 2)
    i = int(n*.7); v = list(zip(xs, ys))
    p.line([(x0,y1),(x1,y1)], DC, 3)

def floorplan(p, x0, y0, x1, y1):
    grid(p, x0, y0, x1, y1, 40)
    X = lambda u: x0 + 30 + u*(x1-x0-60); Y = lambda v: y0 + 50 + v*(y1-y0-90)
    def wall(a, b): p.line([(X(a[0]),Y(a[1])),(X(b[0]),Y(b[1]))], CY, 6)
    for a, b in [((0,0),(1,0)),((1,0),(1,1)),((1,1),(0,1)),((0,1),(0,0)),((.44,0),(.44,.22)),((.44,.38),(.44,1)),
                 ((.44,.54),(.62,.54)),((.76,.54),(1,.54)),((0,.56),(.16,.56)),((.30,.56),(.44,.56))]: wall(a, b)
    for u, v, r, a0 in [(.44,.22,.16,0),(.62,.54,.14,0),(.16,.56,.14,0)]:
        R = r*(y1-y0-90); p.arc(X(u), Y(v), R, a0, a0+90, DC, 2)
    # furniture
    p.rect(X(.05),Y(.07),X(.30),Y(.18), outline=DC, w=3, r=8); p.rect(X(.05),Y(.18),X(.12),Y(.34), outline=DC, w=3, r=8)
    p.circle(X(.24),Y(.34), 40, outline=DC, w=3)
    p.rect(X(.58),Y(.07),X(.86),Y(.30), outline=DC, w=3, r=10); p.rect(X(.61),Y(.09),X(.70),Y(.14), outline=DC, w=2, r=6); p.rect(X(.74),Y(.09),X(.83),Y(.14), outline=DC, w=2, r=6)
    for i in range(4): p.circle(X(.07+i*.085), Y(.93), 18, outline=DC, w=2)
    p.rect(X(.02),Y(.88),X(.40),Y(.98), outline=DC, w=2)
    for s, u, v in [("الصالة",.24,.46),("غرفة النوم",.72,.42),("المطبخ",.22,.74)]:
        p.text(X(u), Y(v), s, 46, TX, wght=700)
    p.rect(X(.55),Y(.64),X(.93),Y(.91), outline=FA, w=2)
    p.text(X(.74), Y(.775), "المدخل", 34, DC)
    for u, v, c in [(.36,.12,MI),(.93,.46,MI),(.34,.67,AM),(.52,.93,MI)]:
        p.circle(X(u),Y(v), 9, fill=c); p.circle(X(u),Y(v), 22, outline=c, w=2)
    p.line([(X(0),y0+20),(X(1),y0+20)], DC, 1.5)
    for u in np.linspace(0,1,41): p.line([(X(u),y0+20),(X(u),y0+(32 if round(u*40)%5==0 else 26))], DC, 1.5)

def radar(p, x0, y0, x1, y1):
    cx, cy = (x0+x1)/2, (y0+y1)/2; r = min(x1-x0, y1-y0)/2 - 14
    for i in range(30): p.d.pieslice([(cx-r)*S,(cy-r)*S,(cx+r)*S,(cy+r)*S], 270+i*2, 272+i*2, fill=tuple(int(PF[k]+(CY[k]-PF[k])*(i/30)**2*.45) for k in range(3)))
    for k in (1, .75, .5, .25): p.circle(cx, cy, r*k, outline=DC if k < 1 else CY, w=2 if k < 1 else 3)
    for a in range(0, 360, 30): p.line([(cx,cy),(cx+r*math.cos(math.radians(a)), cy+r*math.sin(math.radians(a)))], FA, 1.5)
    for a in range(0, 360, 5):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        p.line([(cx+c*r*1.02, cy+s*r*1.02), (cx+c*r*(1.07 if a%30==0 else 1.045), cy+s*r*(1.07 if a%30==0 else 1.045))], DC, 1.5)
    p.line([(cx,cy),(cx+r*math.cos(math.radians(330)), cy+r*math.sin(math.radians(330)))], CY, 4)
    for u, v, c in [(.45,-.3,MI),(-.5,.2,CY),(.2,.55,AM)]:
        p.circle(cx+u*r, cy+v*r, 9, fill=c); p.circle(cx+u*r, cy+v*r, 20, outline=c, w=1.5)

def bars(p, x0, y0, x1, y1):
    base = y1 - 40; n = 12; step = (x1-x0-70)/n
    for i in range(5):
        y = base - i*(base-y0-20)/4
        p.line([(x0+60,y),(x1,y)], FA, 1.5); p.text(x0+44, y, ar(i*100), 24, DC, "rm")
    vals = [210,190,165,205,260,330,372,360,290,240,200,340]
    months = [ar(i) for i in range(1, 13)]
    for i, v in enumerate(vals):
        x = x0 + 70 + i*step; top = base - v/400*(base-y0-20); hi = i == 11
        for y in np.arange(base-8, top, -13): p.rect(x+step*.2, y-8, x+step*.75, y, fill=AM if hi else (30,112,132))
        p.rect(x+step*.2, top-12, x+step*.75, top-5, fill=AM if hi else CY)
        p.text(x+step*.48, base+22, months[i], 22, TX if hi else DC)
    p.line([(x0+60,base),(x1,base)], DC, 3)

def water(p, x0, y0, x1, y1):
    grid(p, x0, y0, x1, y1-54, 52)
    xs = np.linspace(x0, x1, 200); t = (xs-x0)/(x1-x0); h = y1-54-y0
    for off, amp, col, w in [(.52,.10,CY,4),(.62,.08,(40,130,150),2.5),(.72,.06,DC,2)]:
        ys = y0 + h*off + h*amp*np.sin(t*13+off*11) + h*amp*.35*np.sin(t*31)
        if w == 4:
            for x in np.arange(x0, x1, 11): p.line([(x, np.interp(x,xs,ys)+8),(x, y1-58)], FA, 2)
        p.line(list(zip(xs, ys)), col, w)
    p.text(x1-6, y0+38, ar(182)+" لتر اليوم", 46, TX, "rm", 800)
    p.line([(x0,y1-48),(x1,y1-48)], DC, 3)
    for i, d in enumerate(["السبت","الأحد","الاثنين","الثلاثاء","الأربعاء","الخميس","الجمعة"]):
        p.text(x1 - (i+.5)*(x1-x0)/7, y1-20, d, 25, DC, maxw=(x1-x0)/7-8)

def calendar(p, x0, y0, x1, y1):
    cw = (x1-x0)/7; ch = (y1-y0-40)/5
    for i, d in enumerate("ح ن ث ر خ ج س".split()):
        p.text(x1-(i+.5)*cw, y0+14, d, 24, DC)
    marks = {5: AM, 12: MI, 18: CY, 27: AM}
    for n in range(35):
        r, c = divmod(n, 7); x = x1-(c+1)*cw; y = y0+40+r*ch; day = n-1
        inm = 1 <= day <= 31; m = marks.get(day)
        p.rect(x+4, y+4, x+cw-4, y+ch-4, outline=m or FA, w=3 if m else 1.5, r=8, fill=(7,30,36) if m else None)
        p.text(x+cw-14, y+24, ar(day if inm else (30+day if day < 1 else day-31)), 26, (m or TX) if inm else FA, "rm")
        if m: p.rect(x+14, y+ch-18, x+cw*.6, y+ch-12, fill=m)

def donut(p, x0, y0, x1, y1):
    r = min((y1-y0)/2-8, (x1-x0)*.27); cx = x0+r+16; cy = (y0+y1)/2
    parts = [(.34,CY,"السكن"),(.24,(45,140,165),"البقالة"),(.19,DC,"الفواتير"),(.13,MI,"الادخار"),(.10,(20,62,76),"أخرى")]
    a = -90
    for f, c, _ in parts:
        p.arc(cx, cy, r, a+1.5, a+f*360-1.5, c, r*.26); a += f*360
    p.circle(cx, cy, r+16, outline=DC, w=1.5); p.circle(cx, cy, r*.62, outline=FA, w=2)
    p.text(cx, cy-14, ar(62)+"٪", 52, TX, wght=800, maxw=r); p.text(cx, cy+34, "مصروف", 26, DC)
    for i, (f, c, s) in enumerate(parts):
        y = cy - 2*56 + i*56
        p.rect(x1-22, y-10, x1-2, y+10, fill=c, r=3)
        p.text(x1-38, y, s, 30, TX, "rm"); p.text(cx+r+44, y, ar(round(f*100))+"٪", 28, DC, "lm")
        p.line([(cx+r+40, y+28),(x1, y+28)], FA, 1.5)

def checklist(p, x0, y0, x1, y1):
    items = "حليب طازج|خبز|أرز|دجاج|بيض|زيت زيتون|قهوة عربية|تمر|طماطم|منظف أطباق|مناديل|لبنة|زعفران|سكر|شاي".split("|")
    lh = 62
    for i, s in enumerate(items[:int((y1-y0-60)//lh)]):
        y = y0 + i*lh + lh/2; done = i in (0,1,3,6)
        p.rect(x1-38, y-17, x1-4, y+17, outline=MI if done else DC, w=3, r=8)
        if done: p.line([(x1-31,y),(x1-23,y+8),(x1-11,y-9)], MI, 4)
        p.text(x1-58, y, s, 34, DC if done else TX, "rm", maxw=x1-x0-150)
        p.text(x0+4, y, "×"+ar(1+(i*7)%4), 26, DC, "lm")
        p.line([(x0,y+lh/2),(x1,y+lh/2)], FA, 1.5)
    p.rect(x0, y1-30, x1, y1-12, outline=DC, w=2, r=9); p.rect(x1-(x1-x0)*.27, y1-27, x1-3, y1-15, fill=CY, r=6)

def pantry(p, x0, y0, x1, y1):
    rows = [("أرز","دقيق","سكر","عدس"),("قهوة","شاي","تمر","هيل"),("زيت","حليب","معكرونة","ملح")]
    rh = (y1-y0)/3; cw = (x1-x0-40)/4
    for r, names in enumerate(rows):
        base = y0 + (r+1)*rh - 48
        p.line([(x0,base),(x1,base)], CY, 4); p.line([(x0+14,base+9),(x1-14,base+9)], DC, 1.5)
        for i, s in enumerate(names):
            x = x1 - 20 - (i+1)*cw; lv = [.8,.55,.3,.9,.65,.18,.75,.45,.9,.4,.6,.85][r*4+i]
            jx0, jx1, top = x+cw*.17, x+cw*.83, base - (rh-90)
            p.rect(jx0+cw*.12, top-14, jx1-cw*.12, top, outline=DC, w=3, r=4)
            p.rect(jx0, top+2, jx1, base-4, outline=DC, w=3, r=16)
            ly = base-10 - lv*(base-top-22); c = AM if lv < .25 else (28,104,124)
            for y in np.arange(base-14, ly, -12): p.rect(jx0+9, y-7, jx1-9, y, fill=c)
            p.line([(jx0+9,ly-6),(jx1-9,ly-6)], AM if lv < .25 else CY, 3)
            p.text((jx0+jx1)/2, base+30, s, 27, AM if lv < .25 else TX, maxw=cw-8)

def lock(p, x0, y0, x1, y1):
    cy = (y0+y1)/2; w = (x1-x0)/2
    cx = x1 - w/2; s = min((y1-y0)/150, 1.6)
    p.arc(cx, cy-18*s, 28*s, 180, 360, CY, 6); p.line([(cx-28*s+3,cy-18*s),(cx-28*s+3,cy)], CY, 6); p.line([(cx+28*s-3,cy-18*s),(cx+28*s-3,cy)], CY, 6)
    p.rect(cx-44*s, cy-4*s, cx+44*s, cy+54*s, outline=CY, w=4, r=10); p.circle(cx, cy+18*s, 8*s, fill=MI); p.line([(cx,cy+22*s),(cx,cy+40*s)], MI, 4)
    cx = x0 + w/2
    p.rect(cx-52*s, cy-30*s, cx+30*s, cy+26*s, outline=CY, w=4, r=12); p.poly([(cx+34*s,cy-12*s),(cx+60*s,cy-28*s),(cx+60*s,cy+24*s),(cx+34*s,cy+8*s)], DC)
    p.circle(cx-12*s, cy-2*s, 17*s, outline=CY, w=3); p.circle(cx-12*s, cy-2*s, 6*s, fill=CY); p.circle(cx-40*s, cy-18*s, 5*s, fill=AM)
    p.line([(cx-12*s,cy+26*s),(cx-12*s,cy+50*s),(cx-36*s,cy+58*s),(cx+12*s,cy+58*s)], DC, 4)
    p.line([(x0+w,y0+10),(x0+w,y1-10)], FA, 2)

def thermostat(p, x0, y0, x1, y1):
    cx, cy = (x0+x1)/2, (y0+y1)/2 - 14; r = min(x1-x0, y1-y0)/2 - 40
    for a in range(135, 406, 6):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        p.line([(cx+c*r, cy+s*r),(cx+c*(r+26), cy+s*(r+26))], CY if a < 300 else DC, 4)
    p.arc(cx, cy, r-18, 135, 300, CY, 9); p.arc(cx, cy, r-18, 300, 405, FA, 9)
    p.circle(cx, cy, r*.68, outline=DC, w=2); p.circle(cx, cy, r*.62, outline=FA, w=6)
    c, s = math.cos(math.radians(300)), math.sin(math.radians(300)); p.circle(cx+c*(r-18), cy+s*(r-18), 14, fill=AM)
    p.text(cx, cy-8, ar(22)+"°", r*.55, TX, wght=800); p.text(cx, cy+r*.38, "تبريد", r*.18, DC)
    p.text(cx, cy+r+36, "الصالة  ·  وضع هادئ", 28, DC, maxw=x1-x0)

def camera(p, x0, y0, x1, y1):
    cx = (x0+x1)/2; hz = y0 + (y1-y0)*.38
    p.rect(x0, y0, x1, y1, outline=FA, w=2)
    for i in range(-7, 8): p.line([(cx+i*26, hz),(max(x0,min(x1,cx+i*130)), y1)], FA, 1.5)
    for k in (.12,.3,.55,.85): p.line([(x0, hz+k*(y1-hz)),(x1, hz+k*(y1-hz))], FA, 1.5)
    dw = min(90, (x1-x0)*.16); p.rect(cx-dw/2, y0+16, cx+dw/2, hz, outline=DC, w=3); p.circle(cx+dw*.28, (y0+16+hz)/2, 5, fill=CY)
    for sx, sy in [(x0+12,y0+12),(x1-12,y0+12),(x0+12,y1-12),(x1-12,y1-12)]:
        p.line([(sx+(30 if sx<cx else -30),sy),(sx,sy),(sx,sy+(30 if sy<hz else -30))], CY, 4)
    p.circle(x0+40, y0+38, 8, fill=AM); p.text(x0+58, y0+38, "REC", 22, TX, "lm")
    p.text(x1-30, y1-34, "الباب الأمامي", 27, TX, "rm")

def citymap(p, x0, y0, x1, y1):
    w, h = x1-x0, y1-y0
    def streets(n, horiz):
        t = [0]
        while t[-1] < 1: t.append(t[-1] + RNG.uniform(.6,1.4)/n)
        t[-1] = 1; return t
    xs, ys = streets(11, False), streets(6, True)
    sk = lambda u, v: (x0+u*w + (v-.5)*w*.05*(1-abs(2*u-1)), y0+v*h + (u-.5)*h*.09*(1-abs(2*v-1)))
    for a, b in zip(xs, xs[1:]):
        for c, d in zip(ys, ys[1:]):
            m, n = 7/w, 7/h
            if b-a < 2.5*m or d-c < 2.5*n: continue
            q = [sk(a+m,c+n), sk(b-m,c+n), sk(b-m,d-n), sk(a+m,d-n)]
            r = RNG.random()
            if r < .12: p.poly(q, (9,36,45))
            p.line(q, DC if r < .8 else FA, 2, closed=True)
    route = [sk(.08,ys[-3]), sk(xs[3],ys[-3]), sk(xs[3],ys[2]), sk(xs[-5],ys[2]), sk(xs[-5],ys[3]), sk(.74,ys[3])]
    p.line(route, AM, 5); p.circle(*route[0], 11, fill=AM)
    px, py = route[-1]
    for r in (30, 52): p.circle(px, py, r, outline=CY, w=2)
    p.poly([(px,py),(px-24,py-44),(px+24,py-44)], MI); p.circle(px, py-54, 28, fill=MI); p.circle(px, py-54, 11, fill=PF)
    p.rect(px+44, py-96, px+212, py-44, fill=PF, outline=CY, w=2, r=8); p.text(px+128, py-70, "البقالة", 32, TX)

def specs(p, x0, y0, x1, y1):
    w, h = x1-x0, y1-y0
    grid(p, x0, y0, x1, y1, 56)
    def dim(a, b, label, off=(0,-28)):
        p.line([a,b], DC, 2)
        dx, dy = b[0]-a[0], b[1]-a[1]; L = math.hypot(dx,dy); nx, ny = -dy/L*14, dx/L*14
        for q in (a, b): p.line([(q[0]-nx,q[1]-ny),(q[0]+nx,q[1]+ny)], CY, 2.5)
        p.text((a[0]+b[0])/2+off[0], (a[1]+b[1])/2+off[1], label, 28, TX)
    # front view
    fx, fy, fw = x0+w*.37, y0+h*.37, w*.60
    for s in (1,-1):
        rim = [(x*s,y) for x,y in catmull(RIM)]; lens = [(x*s,y) for x,y in catmull(LENS)]
        p.line(glasses(fx,fy,fw,rim), CY, 5, closed=True); p.line(glasses(fx,fy,fw,lens), CY, 3, closed=True)
        for k in (.8,.6,.4):
            p.line(glasses(fx,fy,fw,[(s*(.265+(x*s-.265)*k), y*k) for x,y in lens]), DC, 1.5, closed=True)
        for i in range(0, len(lens), 10):
            a = lens[i]; b = min(rim, key=lambda q: (q[0]-a[0])**2+(q[1]-a[1])**2)
            p.line(glasses(fx,fy,fw,[a,b]), DC, 1.5)
            p.circle(*glasses(fx,fy,fw,[a])[0], 4, fill=CY)
    p.line(glasses(fx,fy,fw,catmull([(-.07,-.13),(0,-.147),(.07,-.13)],8,False)), CY, 5)
    p.line(glasses(fx,fy,fw,catmull([(-.062,-.078),(0,-.102),(.062,-.078)],8,False)), CY, 3)
    p.line([(fx,fy-fw*.25),(fx,fy+fw*.23)], FA, 2); p.line([(x0+20,fy),(x0+w*.72,fy)], FA, 2)
    dim((fx-fw*.5,fy-fw*.245),(fx+fw*.5,fy-fw*.245), ar(146)+" مم")
    dim((fx+fw*.102,fy+fw*.228),(fx+fw*.432,fy+fw*.228), ar(52)+" مم", (0,30))
    target(p, fx+fw*.27, fy+fw*.005, 30)
    # side view
    ox, oy, sw = x0+w*.07, y0+h*.875, w*.58
    front = [(.022,-.165),(.055,-.163),(.052,-.02),(.034,.15),(.014,.148),(.012,-.03)]
    arm = catmull([(.05,-.150),(.13,-.135),(.40,-.118),(.70,-.110),(.82,-.095),(.91,-.030),(.975,.060),(1.0,.085),(.985,.100),(.945,.075),(.875,-.010),(.79,-.060),(.55,-.072),(.20,-.078),(.05,-.085)], 8)
    tr = lambda pts: [(ox+a*sw, oy+b*sw*.62) for a,b in pts]
    p.line(tr(front), CY, 4, closed=True); p.line(tr(arm), CY, 3.5, closed=True)
    p.line(tr([(.09,-.112),(.70,-.091)]), DC, 2)
    for u in (.075,.095): p.circle(*tr([(u,-.112)])[0], 6, outline=CY, w=2)
    dim(tr([(.05,-.235)])[0], tr([(1.0,-.235)])[0], ar(145)+" مم")
    # readout column
    rx0, rx1 = x0+w*.755, x1-6
    p.line([(rx0-26,y0),(rx0-26,y1)], DC, 2)
    for i, (k, v) in enumerate([("الإطار","أسيتات"),("العدسة","UV400"),("المقاس",ar("52-22")),("الوزن",ar(34)+" جم"),("التطابق",ar("98.6")+"٪")]):
        y = y0 + 40 + i*(h-60)/5
        p.text(rx1, y, k, 27, DC, "rm"); p.text(rx1, y+48, v, 40, AM if i == 4 else TX, "rm", 700, maxw=rx1-rx0)
        p.line([(rx0,y+84),(rx1,y+84)], FA, 2)
        p.rect(rx0, y-8, rx0+10, y+8, fill=MI if i == 4 else DC)

def house3d(p, x0, y0, x1, y1):
    a, b = math.radians(33), math.radians(26)
    s = min((x1-x0)/3.55, (y1-y0)/2.5); cx, cy = (x0+x1)/2, y0+(y1-y0)*.64
    def P(x,y,z):
        u = x*math.cos(a)-z*math.sin(a); d = x*math.sin(a)+z*math.cos(a)
        return (cx+u*s, cy - (y*math.cos(b) - d*math.sin(b))*s)
    def L(pts, c=CY, w=3, cl=False): p.line([P(*q) for q in pts], c, w, closed=cl)
    for i in np.linspace(-1.3,1.3,11):
        L([(i,0,-1.1),(i,0,1.1)], FA, 1.5); 
    for i in np.linspace(-1.1,1.1,9): L([(-1.3,0,i),(1.3,0,i)], FA, 1.5)
    X, Z, H, R = .85, .6, .75, 1.3
    for y in (0, H): L([(-X,y,-Z),(X,y,-Z),(X,y,Z),(-X,y,Z)], CY if y else DC, 3, True)
    for x in (-X,X):
        for z in (-Z,Z): L([(x,0,z),(x,H,z)])
        L([(x,H,-Z),(x,R,0),(x,H,Z)])
    L([(-X,R,0),(X,R,0)], CY, 5)
    for i in np.linspace(-X,X,9)[1:-1]: L([(i,H,Z),(i,R,0)], DC, 1.5); L([(i,H,-Z),(i,R,0)], DC, 1.5)
    for u in (-.62,.28): 
        L([(u,.25,Z),(u+.34,.25,Z),(u+.34,.56,Z),(u,.56,Z)], CY, 2.5, True); L([(u+.17,.25,Z),(u+.17,.56,Z)], DC, 1.5); L([(u,.405,Z),(u+.34,.405,Z)], DC, 1.5)
    L([(-.12,0,Z),(-.12,.5,Z),(.12,.5,Z),(.12,0,Z)], MI, 3)
    for z in (-.32,.06): L([(X,.25,z),(X,.25,z+.27),(X,.55,z+.27),(X,.55,z)], DC, 2.5, True)
    for q in [(x,y,z) for x in (-X,X) for y in (0,H) for z in (-Z,Z)]: p.circle(*P(*q), 6, fill=CY)
    p.line([P(X,R,0), (x1-40, y0+60), (x1-10, y0+60)], DC, 2); p.text(x1-10, y0+32, "البيت", 32, TX, "rm")

def mini_gauge(p, x0, y0, x1, y1):
    cx, cy = (x0+x1)/2, (y0+y1)/2; r = min(x1-x0,y1-y0)/2-8
    p.circle(cx,cy,r, outline=FA, w=14); p.arc(cx,cy,r,-90,170,CY,14); p.circle(cx,cy,r-24, outline=DC, w=1.5)
    p.text(cx, cy, ar(72)+"٪", r*.45, TX, wght=800)

def vbars(p, x0, y0, x1, y1):
    n = 4; w = (x1-x0)/n
    for i, lv in enumerate([.7,.45,.85,.3]):
        x = x0+i*w+w*.18
        for k in range(int((y1-y0)//20)):
            y = y1-k*20; on = k < lv*(y1-y0)/20
            p.rect(x, y-12, x+w*.64, y, fill=(34,120,142) if on else (8,28,35))
        p.line([(x, y1-lv*(y1-y0)-8),(x+w*.64, y1-lv*(y1-y0)-8)], CY, 3)

def reticle(p, x0, y0, x1, y1):
    cx, cy = (x0+x1)/2, (y0+y1)/2-10; r = min(x1-x0,y1-y0)/2-50
    grid(p, x0, y0, x1, y1, 44); p.circle(cx,cy,r*1.15, fill=PF)
    target(p, cx, cy, r)
    for k in range(-8,9): p.line([(cx+k*r/8, y1-22),(cx+k*r/8, y1-(8 if k%4 else 2))], DC, 2)
    p.text(x0+4, y0+16, "X " + "041.7", 22, DC, "lm"); p.text(x1-4, y0+16, "Y 118.2", 22, DC, "rm")

def status(p, x0, y0, x1, y1):
    for i, (s, v, c) in enumerate([("الباب","مقفل",MI),("النوافذ","مغلقة",MI),("الكراج","مفتوح",AM)]):
        y = y0 + (i+.5)*(y1-y0)/3
        p.circle(x1-14, y, 9, fill=c); p.text(x1-38, y, s, 32, TX, "rm"); p.text(x0+4, y, v, 30, c if c == AM else DC, "lm")
        if i < 2: p.line([(x0,y+(y1-y0)/6),(x1,y+(y1-y0)/6)], FA, 1.5)

def eq(p, x0, y0, x1, y1):
    for i, x in enumerate(np.arange(x0, x1-10, 22)):
        h = (y1-y0)*(.18+.75*abs(math.sin(i*.7)*math.cos(i*.23)))
        p.rect(x, y1-h, x+12, y1, fill=(30,108,128)); p.rect(x, y1-h-12, x+12, y1-h-6, fill=CY)

def ministats(p, x0, y0, x1, y1):
    p.text(x1-4, (y0+y1)/2-22, ar("1,240").replace(",", "٬")+" ريال", 52, TX, "rm", 800, maxw=(x1-x0)*.7)
    p.text(x1-4, (y0+y1)/2+40, "المتبقي هذا الشهر", 28, DC, "rm")
    for i in range(3):
        y = y0+30+i*48; p.poly([(x0+10,y+10),(x0+28,y-14),(x0+46,y+10)], MI if i == 0 else DC)

def wave_small(p, x0, y0, x1, y1):
    grid(p, x0, y0, x1, y1, 40)
    xs = np.linspace(x0,x1,300); t = (xs-x0)/(x1-x0); m = (y0+y1)/2
    p.line(list(zip(xs, m + (y1-y0)*.4*np.sin(t*60)*np.exp(-((t-.55)*3)**2))), CY, 2.5)
    p.line([(x0,m),(x1,m)], DC, 1.5)

def hud():
    W = 4096; img = new(W, W, BG); p = Pen(img)
    for y in range(16, W, 48):
        for x in range(16, W, 48): p.circle(x, y, 1.6, fill=(8,30,38))
    layout = [
        (0,0,4,3,floorplan,"خريطة المنزل"),(4,0,2,2,radar,"رادار الحي"),(4,2,2,1,eq,"الشبكة"),(6,0,4,2,bars,"الكهرباء"),
        (6,2,2,1,lock,"الأمان"),(8,2,2,1,wave_small,"الإشارة"),(10,0,2,3,checklist,"قائمة البيت"),
        (0,3,2,2,thermostat,"التكييف"),(2,3,2,1,camera,"الكاميرا"),(2,4,2,1,code_rows,"SYS.LOG"),(4,3,5,3,specs,"تحليل النظارة"),
        (9,3,3,2,calendar,"مواعيد الفواتير"),(0,5,4,2,citymap,"الحي"),(9,5,3,2,donut,"الميزانية"),
        (4,6,3,2,water,"الماء"),(7,6,2,2,reticle,"تتبع"),(0,7,3,3,house3d,"نموذج البيت"),(3,7,1,1,mini_gauge,"البطارية"),
        (3,8,1,2,vbars,"الخزانات"),(9,7,3,3,pantry,"المخزون"),(4,8,3,2,chart,"استهلاك الأسبوع"),(7,8,2,1,code_rows,"DATA"),
        (7,9,2,1,status,"المداخل"),(0,10,2,2,radar,"المحيط"),(2,10,4,2,chart,"المصروف الشهري"),(6,10,2,1,ministats,"الرصيد"),
        (6,11,2,1,code_rows,"SYNC"),(8,10,2,2,camera,"الحديقة"),(10,10,2,1,eq,"الأحمال"),(10,11,2,1,wave_small,"المضخة"),
    ]
    cover = np.zeros((12,12), int)
    for gx, gy, gw, gh, *_ in layout: cover[gy:gy+gh, gx:gx+gw] += 1
    assert (cover == 1).all(), cover
    u = (W-48)/12
    for n, (gx, gy, gw, gh, fn, title) in enumerate(layout):
        x0, y0 = 24+gx*u+11, 24+gy*u+11; x1, y1 = 24+(gx+gw)*u-11, 24+(gy+gh)*u-11
        p.rect(x0, y0, x1, y1, fill=PF, outline=DC, w=3, r=20)
        for cx, cy, sx, sy in [(x0,y0,1,1),(x1,y0,-1,1),(x0,y1,1,-1),(x1,y1,-1,-1)]:
            p.line([(cx+sx*46,cy),(cx+sx*18,cy)], CY, 6); p.line([(cx,cy+sy*46),(cx,cy+sy*18)], CY, 6)
            p.arc(cx+sx*20, cy+sy*20, 20, {(1,1):180,(-1,1):270,(1,-1):90,(-1,-1):0}[(sx,sy)], {(1,1):270,(-1,1):360,(1,-1):180,(-1,-1):90}[(sx,sy)], CY, 6)
        p.line([(x0+18,y0+60),(x1-18,y0+60)], DC, 1.5)
        p.rect(x1-30, y0+20, x1-22, y0+44, fill=CY)
        p.text(x1-44, y0+32, title, 34, TX, "rm", 700, maxw=(x1-x0)-100)
        if x1-x0 > 400:
            p.text(x0+26, y0+32, f"ZD-{n*7+11:03d}", 20, DC, "lm", 600)
            for i in range(5): p.rect(x0+124+i*15, y0+27, x0+132+i*15, y0+37, fill=CY if i < 1+n%4 else FA)
        fn(p, x0+24, y0+78, x1-24, y1-22)
    a = np.asarray(down(img, W, W), np.float32)
    drawn = a.max(axis=2) > 45
    acc = (((a[...,0] > 130) & (a[...,2] < 120)) | ((a[...,1] > 150) & (a[...,0] < 140) & (a[...,2] < a[...,1]*.85))) & drawn
    print("accent share of drawn pixels: %.1f%%" % (100*acc.sum()/drawn.sum()))
    # bloom, slight defocus, dim, vignette
    bloom = ndimage.gaussian_filter(np.clip(a-25, 0, None), (9,9,0))
    a = ndimage.gaussian_filter(a, (1.3,1.3,0)) + bloom*.55
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)/(W/2) - 1
    vig = 1 - .28*np.clip((xx*xx+yy*yy)-.15, 0, 1.4)
    a = np.array(BG, np.float32) + (a - np.array(BG, np.float32))*(.82*vig)[...,None]
    a += RNG.uniform(-.5,.5,(W,W,1))
    save(Image.fromarray(np.clip(a+.5,0,255).astype(np.uint8)), "hud.png")

# ---------------------------------------------------------------- bills
INK = (32,38,34); MUTED = (128,116,96); CREAM = (255,243,220); TAN = (217,119,43); FOREST = (14,58,42); OUT = (10,30,20)

def grain(img, amp=3.0):
    a = np.asarray(img, np.float32); h, w = a.shape[:2]
    n = noise(h,w,1)*.55 + noise(h,w,4)*.45 + noise(h,w,90)*.55
    return Image.fromarray(np.clip(a + (n*amp)[...,None], 0, 255).astype(np.uint8))

def rounded(img, r, w, h):
    m = new(w, h, 0, "L"); Pen(m).rect(0, 0, w-1/S, h-1/S, fill=255, r=r)
    return Image.composite(img, Image.new("RGB", (w,h), OUT), down(m, w, h))

def bolt(p, cx, cy, s, c):
    p.poly([(cx+x*s, cy+y*s) for x,y in [(.12,-.62),(-.38,.10),(-.05,.10),(-.16,.62),(.38,-.12),(.04,-.12)]], c)

def invoice():
    W, H = 1024, 1640; img = new(W, H, CREAM); p = Pen(img)
    L, R = 74, W-74
    p.rect(0,0,W,22, fill=TAN)
    p.circle(R-62, 140, 62, fill=FOREST); bolt(p, R-62, 140, 118, (255,196,92))
    p.text(R-150, 118, "فاتورة الكهرباء", 74, FOREST, "rm", face=LALE)
    p.text(R-150, 184, "خدمة المنازل  ·  دورة شهرية", 30, MUTED, "rm")
    emblem(p, L+84, 140, 168, INK, (70,84,76), CREAM)
    p.line([(L,240),(R,240)], FOREST, 4); p.line([(L,250),(R,250)], FOREST, 1.5)
    def field(x, y, k, v):
        p.text(x, y, k, 27, MUTED, "rm"); p.text(x, y+48, v, 36, INK, "rm", 700)
    field(R, 292, "رقم الفاتورة", ar("20481-7736")); field(R-350, 292, "تاريخ الإصدار", ar("2026/12/01")); field(L+200, 292, "تاريخ الاستحقاق", ar("2026/12/27"))
    p.rect(L, 400, R, 470, fill=(244,226,192), r=14)
    p.text(R-28, 434, "البيان", 30, FOREST, "rm", 800); p.text(L+28, 434, "المبلغ (ريال)", 30, FOREST, "lm", 800)
    items = [("استهلاك الشريحة الأولى","180.00"),("استهلاك الشريحة الثانية","72.00"),("خدمة العدّاد","25.00"),
             ("رسوم التوصيل","12.00"),("رسوم الصيانة","6.65"),("ضريبة القيمة المضافة "+"(١٥٪)","44.35")]
    assert abs(sum(float(v) for _,v in items)-340) < 1e-6
    for i, (k, v) in enumerate(items):
        y = 524 + i*98
        p.text(R-28, y, k, 38, INK, "rm", 600); p.text(L+28, y, ar(v), 40, INK, "lm", 700)
        p.line([(L,y+49),(R,y+49)], (219,203,170), 2)
    p.rect(L, 1130, R, 1276, fill=TAN, r=26)
    p.text(R-42, 1201, "الإجمالي", 66, CREAM, "rm", face=LALE)
    p.text(L+42, 1199, "٣٤٠ ريال", 82, (255,250,240), "lm", face=LALE)
    p.text(W/2, 1334, "شكرًا لكم، ونتمنى لبيتكم نورًا دائمًا", 32, MUTED)
    for x in range(L, R, 22): p.line([(x,1386),(x+11,1386)], (196,178,142), 2.5)
    x = 222
    while x < W-222:
        w = int(RNG.choice([3,3,5,8,11])); w = min(w, W-222-x); p.rect(x, 1424, x+w-1/S, 1536, fill=INK); x += w + int(RNG.choice([4,5,7]))
    p.text(W/2, 1574, " ".join(ar("9260481773600340")[i:i+4] for i in range(0,16,4)), 28, INK)
    return grain(down(img, W, H), 2.4)

def bills():
    front = invoice(); save(rounded(front, 56, 1024, 1640), "bill_front.png")
    # stamp
    G = (15,150,95)
    st = new(960, 520, 0, "L"); p = Pen(st)
    p.rect(20,20,940,500, outline=255, w=22, r=62); p.rect(54,54,906,466, outline=255, w=8, r=38)
    p.text(575, 252, "مدفوعة", 230, 255, face=LALE, maxw=580)
    p.circle(168, 260, 82, outline=255, w=14)
    p.line([(124,262),(156,296),(218,224)], 255, 26)
    m = np.asarray(down(st, 960, 520), np.float32)/255
    h, w = m.shape
    yy, xx = np.mgrid[0:h,0:w].astype(np.float32)
    m = ndimage.map_coordinates(m, [yy + noise(h,w,9)*.8, xx + noise(h,w,9)*.8], order=1)
    wear = np.clip(.93 + .09*noise(h,w,60) + .06*noise(h,w,16), .72, 1)
    holes = np.clip((noise(h,w,3)*.6 + noise(h,w,11)*.55 - 1.35)*2.2, 0, 1)
    speck = np.clip((noise(h,w,1.6) - 2.0)*1.5, 0, 1)
    ink = m*wear*(1-.85*holes)*(1-.7*speck)
    ink = Image.fromarray((np.clip(ink,0,1)*255).astype(np.uint8)).rotate(12, Image.BICUBIC, expand=True)
    ink = ink.resize((int(ink.width*.93), int(ink.height*.93)), Image.LANCZOS)
    paid = np.asarray(front, np.float32)
    A = Image.new("L", (1024,1640), 0); A.paste(ink, ((1024-ink.width)//2, 800-ink.height//2)); A = np.asarray(A, np.float32)[...,None]/255
    # ink multiplies the paper, with an opaque share so it stays emerald on the tangerine bar
    col = np.array(G, np.float32)
    mixed = paid*col/np.array(CREAM, np.float32)*.45 + col*.55
    paid = paid*(1-A*.96) + mixed*A*.96
    save(rounded(Image.fromarray(np.clip(paid,0,255).astype(np.uint8)), 56, 1024, 1640), "bill_paid.png")

def sprout(p, cx, cy, s, c, up=True):
    k = -1 if up else 1
    P = lambda pts: [(cx+x*s, cy+y*s*(-k)) for x,y in pts]
    p.line(P(catmull([(0,.5),(0,.1),(0,-.15)],8,False)), c, 5)
    for m in (1,-1):
        leaf = catmull([(0,-.12),(.12*m,-.42),(.40*m,-.56),(.62*m,-.55),(.50*m,-.30),(.24*m,-.14)], 10)
        p.poly(P(leaf), c); p.line(P([(0,-.12),(.45*m,-.45)]), (12,18,15), 2.5)

def back():
    W, H = 1024, 1640; BK = (12,18,15); GOLD = (217,162,58); DIM = (78,62,32); FAINT = (48,42,24)
    img = new(W, H, BK); p = Pen(img)
    cx, cy = W/2, H/2
    for k in range(-40, 70):
        for sgn in (1,-1):
            y = np.linspace(90, H-90, 260)
            x = k*44 + sgn*(y-cy)*.62 + 9*np.sin(y/26 + k)
            run = []
            for a, b in zip(x, y):
                if 92 < a < W-92: run.append((a,b))
                else:
                    if len(run) > 1: p.line(run, FAINT, 1.5)
                    run = []
            if len(run) > 1: p.line(run, FAINT, 1.5)
    def rosette(R, amp, lobes, n, col, w=1.5, sy=1.0):
        t = np.linspace(0, 2*math.pi, 1200)
        for i in range(n):
            r = R + amp*np.sin(lobes*t + i*2*math.pi/n)
            p.line(list(zip(cx+r*np.cos(t), cy+r*np.sin(t)*sy)), col, w, closed=True)
    p.circle(cx, cy, 420, fill=BK)
    rosette(352, 56, 24, 7, DIM); rosette(276, 24, 36, 4, DIM)
    p.circle(cx, cy, 418, outline=GOLD, w=3); p.circle(cx, cy, 436, outline=DIM, w=1.5)
    p.circle(cx, cy, 246, fill=BK, outline=GOLD, w=10); p.circle(cx, cy, 226, outline=GOLD, w=2.5)
    p.circle(cx, cy, 190, outline=DIM, w=2)
    for i in range(60):
        a = i*math.pi/30; p.circle(cx+208*math.cos(a), cy+208*math.sin(a), 4.5 if i%5 == 0 else 2.6, fill=GOLD)
    emblem(p, cx, cy+4, 332, GOLD, BK, (150,112,42))
    for yy, up in ((cy-600, True), (cy+600, False)):
        p.circle(cx, yy, 108, fill=BK, outline=GOLD, w=3); p.circle(cx, yy, 94, outline=DIM, w=1.5)
        sprout(p, cx, yy+6, 115, GOLD)
        for m in (1,-1):
            p.line([(cx+m*130,yy),(cx+m*300,yy)], GOLD, 2.5); p.circle(cx+m*316, yy, 7, fill=GOLD)
            p.line([(cx+m*150,yy-14),(cx+m*250,yy-14)], DIM, 2); p.line([(cx+m*150,yy+14),(cx+m*250,yy+14)], DIM, 2)
    for inset, w, r in ((34,10,44),(56,3,28),(84,2,14)):
        p.rect(inset, inset, W-inset, H-inset, outline=GOLD if inset < 80 else DIM, w=w, r=r)
    for x in range(100, W-99, 33):
        for y in (70, H-70): p.poly([(x,y-6),(x+6,y),(x,y+6),(x-6,y)], DIM)
    for y in range(103, H-99, 33):
        for x in (70, W-70): p.poly([(x,y-6),(x+6,y),(x,y+6),(x-6,y)], DIM)
    for x in (70, W-70):
        for y in (70, H-70): p.circle(x, y, 13, fill=BK, outline=GOLD, w=3); p.circle(x, y, 4, fill=GOLD)
    a = np.asarray(down(img, W, H), np.float32)
    yy, xx = np.mgrid[0:H,0:W].astype(np.float32)
    sheen = 1 + .16*np.sin((xx*.8+yy*.5)/230)
    a = a*np.where(a[...,0:1] > 60, sheen[...,None], 1)
    save(rounded(grain(Image.fromarray(np.clip(a,0,255).astype(np.uint8)), 1.6), 56, W, H), "bill_back.png")

def rings():
    W, H = 512, 820
    def finish(img, name): save(rounded(grain(down(img,W,H), 1.5), 40, W, H), name)
    def rows(p, c, a, y0=452):
        for i, w in enumerate((1.0,.72,.88)):
            y = y0+i*68
            p.rect(448-250*w, y, 448, y+26, fill=c, r=13); p.rect(64, y, 148, y+26, fill=a, r=13)
    # a: water
    img = new(W,H,(196,240,216)); p = Pen(img); g = (12,66,48)
    p.rect(0,0,W,250, fill=g); p.text(256,128,"الماء",150,(226,255,240), face=LALE)
    drop = [(256+62*math.cos(t), 370+62*math.sin(t)) for t in np.linspace(-.5, math.pi+.5, 60)] + [(256,268)]
    p.poly(drop, (38,170,150))
    rows(p, g, (38,170,150)); p.rect(48,676,464,762, fill=g, r=24); p.text(256,718,"٨٥ ريال",54,(226,255,240), face=LALE)
    finish(img, "ring_a.png")
    # b: internet
    img = new(W,H,CREAM); p = Pen(img)
    p.rect(0,0,W,250, fill=(36,34,32)); p.text(256,126,"الإنترنت",132,CREAM, face=LALE, maxw=440)
    for r in (132,92,52): p.arc(256, 418, r, 225, 315, (36,34,32), 25)
    p.circle(256, 406, 19, fill=TAN)
    rows(p, (36,34,32), TAN); p.rect(48,676,464,762, fill=TAN, r=24); p.text(256,718,"٢٣٠ ريال",54,(255,250,240), face=LALE)
    finish(img, "ring_b.png")
    # c: black and gold
    GOLD = (226,170,62); BK = (12,18,15)
    img = new(W,H,BK); p = Pen(img)
    p.rect(24,24,W-24,H-24, outline=GOLD, w=16, r=30); p.rect(56,56,W-56,H-56, outline=GOLD, w=5, r=16)
    p.circle(256,410,170, outline=GOLD, w=14); emblem(p, 256, 412, 286, GOLD, BK)
    for y, up in ((158,True),(662,False)): sprout(p, 256, y, 92, GOLD)
    finish(img, "ring_c.png")
    # d: groceries
    img = new(W,H,TAN); p = Pen(img); k = (86,40,10)
    p.rect(0,0,W,250, fill=CREAM); p.text(256,126,"البقالة",142,k, face=LALE)
    p.arc(256, 374, 66, 180, 360, CREAM, 22)
    p.poly([(132,368),(380,368),(350,500),(162,500)], CREAM)
    for x in (200,256,312): p.line([(x,398),(x,470)], TAN, 17)
    p.rect(116,354,396,386, fill=CREAM, r=16)
    for i, w in enumerate((1.0,.7)):
        y = 540+i*58; p.rect(448-250*w,y,448,y+26, fill=CREAM, r=13); p.rect(64,y,148,y+26, fill=k, r=13)
    p.rect(48,676,464,762, fill=k, r=24); p.text(256,718,"٤١٥ ريال",54,CREAM, face=LALE)
    finish(img, "ring_d.png")

# ---------------------------------------------------------------- dial
def dial():
    N = 2048; C = N/2
    mk = Image.new("L", (N*S,N*S), 0); d = ImageDraw.Draw(mk); c = C*S
    def pol(r, th): return (c + r*C*S*math.sin(th), c - r*C*S*math.cos(th))
    for i in range(100):
        th = i*2*math.pi/100
        r0, w = (.830,.0100) if i%10 == 0 else (.868,.0066) if i%5 == 0 else (.905,.0040)
        half = w/2
        pts = [pol(.958, th - half/.958), pol(.958, th + half/.958), pol(r0, th + half/r0), pol(r0, th - half/r0)]
        d.polygon(pts, fill=255)
    f = font(130*S, 900)
    for i in range(10):
        t = Image.new("L", (300*S,200*S), 0)
        ImageDraw.Draw(t).text((150*S,100*S), ar(i*10), font=f, fill=255, anchor="mm", stroke_width=S, stroke_fill=255)
        t = t.crop(t.getbbox())
        sq = int(math.hypot(*t.size))+4; q = Image.new("L", (sq,sq), 0); q.paste(t, ((sq-t.width)//2, (sq-t.height)//2))
        q = q.rotate(-36*i, Image.BICUBIC)
        x, y = pol(.720, 2*math.pi*i/10)
        mk.paste(255, (round(x-sq/2), round(y-sq/2)), q)
    ink = np.asarray(mk.resize((N,N), Image.LANCZOS), np.float32)/255
    yy, xx = np.mgrid[0:N,0:N].astype(np.float32) + .5 - C
    rp = np.hypot(xx,yy); r = rp/C; th = np.arctan2(xx,-yy)
    # concentric brushing: noise that is fine across the radius and long along the angle
    def streak(rs, arc):
        nr, na = int(1500/rs)+3, arc
        a = RNG.standard_normal((nr, na+1)).astype(np.float32); a[:,-1] = a[:,0]
        return ndimage.map_coordinates(a, [rp/rs, (th+math.pi)/(2*math.pi)*na], order=1, mode="nearest")
    brush = .55*streak(1.6, 90) + .35*streak(4, 40) + .3*streak(1.0, 520) + .25*streak(16, 7)
    brush /= brush.std()
    def lobe(a0, k): return np.abs(np.cos(th-a0))**k
    def shade(a0, amp): return 148 + amp*np.clip(r/.22, 0, 1)**1.5*(78*lobe(a0, 7) + 24*lobe(a0+1.15, 20) - 46*lobe(a0+math.pi/2, 3))
    inner = r < .5
    lum = np.where(inner, shade(-.95, .95) - 6, shade(-.70, 1.0))
    lum = lum + brush*(7 + 5*lobe(-.8, 4))*np.clip(r/.06, 0, 1)
    for rr, w, v in [(.5,.004,-80),(.5065,.0025,60),(.4935,.0025,45),(.975,.006,70),(.9665,.0022,-55),(.985,.004,-75)]:
        lum += v*np.clip(1-np.abs(r-rr)/w, 0, 1)
    # engraving: black fill with a lit lower lip
    lip = np.clip(ndimage.shift(ink, (3,3), order=1) - ink, 0, 1)
    lum = lum*(1-ink) + (16 + brush*2)*ink + lip*85
    edge = np.clip((.98*C - rp) + .5, 0, 1)
    rgb = np.clip(lum,0,255)[...,None]*np.array([.975,.995,1.02], np.float32)*edge[...,None]
    save(Image.fromarray(np.clip(rgb,0,255).astype(np.uint8)), "dial.png")
    hm = 170 + brush*5
    for rr, w, v in [(.5,.005,-70),(.975,.006,35),(.985,.004,-60)]:
        hm += v*np.clip(1-np.abs(r-rr)/w, 0, 1)
    soft = ndimage.gaussian_filter(ink, 1.1)
    hm = (hm*(1-soft) + 35*soft)*edge
    save(Image.fromarray(np.clip(hm,0,255).astype(np.uint8), "L"), "dial_bump.png")

# ---------------------------------------------------------------- crate
def crate():
    W = 1024; N = W*S
    yy, xx = (np.mgrid[0:N,0:N].astype(np.float32)+.5)/S
    def box(cx, cy, hw, hh, r):
        qx, qy = np.abs(xx-cx)-hw+r, np.abs(yy-cy)-hh+r
        return np.hypot(np.maximum(qx,0), np.maximum(qy,0)) + np.minimum(np.maximum(qx,qy),0) - r
    def circ(cx, cy, r): return np.hypot(xx-cx, yy-cy) - r
    def cov(sd): return np.clip(.5 - sd*S, 0, 1)
    def step(sd, bevel): return np.clip(-sd/bevel, 0, 1)
    def dome(cx, cy, r): return np.sqrt(np.clip(1-((xx-cx)**2+(yy-cy)**2)/r**2, 0, 1))
    def brushed(sx, sy):
        a = RNG.standard_normal((int(N/sy)+2, int(N/sx)+2)).astype(np.float32)
        a = ndimage.zoom(a, (sy, sx), order=1)[:N,:N]
        return a/a.std()
    br = .6*brushed(140, 2) + .4*brushed(420, 3) + .35*brushed(30, 1.5)
    col = np.empty((N,N,3), np.float32); col[:] = (52,66,88)
    h = np.zeros((N,N), np.float32)
    def paint(mask, rgb):
        col[:] = col*(1-mask[...,None]) + np.array(rgb, np.float32)*mask[...,None]
    # door: outer lip, groove, raised inset panel
    h += 10*step(box(512,512,506,506,30), 16)
    paint(cov(-box(512,512,506,506,30)), (8,11,16))
    h -= 7*cov(box(512,512,446,446,30))
    paint(cov(box(512,512,446,446,30))*(1-cov(box(512,512,424,424,22))), (30,40,56))
    h += 17*step(box(512,512,424,424,22), 30)
    paint(cov(box(512,512,424,424,22)), (58,73,97))
    # number plate
    pl = box(512,250,132,70,16); h += 8*step(pl, 7) - 4*step(box(512,250,112,52,8), 5)
    paint(cov(pl), (170,178,188)); paint(cov(box(512,250,112,52,8)), (196,201,208))
    t = Image.new("L", (N,N), 0); ImageDraw.Draw(t).text((512*S,246*S), "٤٢", font=font(92*S, 900), fill=255, anchor="mm")
    t = np.asarray(t, np.float32)/255
    paint(t, (24,30,42)); h -= 3*t
    for sx in (-1,1):
        paint(cov(circ(512+sx*122, 250, 5)), (60,66,78))
    # keyholes
    for kx in (338, 686):
        ky = 600
        e = circ(kx,ky,108); h += 12*step(e, 14) - 5*step(circ(kx,ky,78), 4) + 9*step(circ(kx,ky,70), 10)
        paint(cov(circ(kx,ky,116))*(1-cov(e)), (20,27,39))
        paint(cov(e), (150,160,174)); paint(cov(circ(kx,ky,78))*(1-cov(circ(kx,ky,70))), (48,56,70)); paint(cov(circ(kx,ky,70)), (176,184,196))
        slot = np.minimum(circ(kx,ky-16,19), box(kx,ky+18,9,30,4))
        h -= 16*step(slot, 3); paint(cov(slot), (6,8,12))
        for a in (45,135,225,315):
            sx, sy = kx+93*math.cos(math.radians(a)), ky+93*math.sin(math.radians(a))
            paint(cov(circ(sx,sy,8)), (110,118,132)); h += 4*dome(sx,sy,8) - 5*cov(box(sx,sy,6,1.6,1)); paint(cov(box(sx,sy,6,1.6,1)), (30,34,44))
    # corner rivets
    for rx in (138, 886):
        for ry in (138, 886):
            h += 3*step(circ(rx,ry,33), 3) + 14*dome(rx,ry,25)
            paint(cov(circ(rx,ry,33)), (44,54,72)); paint(cov(circ(rx,ry,25)), (146,156,172))
    # wear and scratches
    sc = Image.new("L", (N,N), 0); d = ImageDraw.Draw(sc)
    for _ in range(170):
        x, y = RNG.uniform(60, 964, 2); a = RNG.normal(.15, .5); L = RNG.gamma(2, 16)
        d.line([(x*S,y*S), ((x+L*math.cos(a))*S, (y+L*math.sin(a))*S)], fill=int(RNG.uniform(40,170)), width=1 if RNG.random() < .9 else 3)
    sc = np.asarray(sc, np.float32)/255
    edges = np.zeros((N,N), np.float32)
    for sd in (box(512,512,424,424,22), box(512,512,506,506,30), box(512,250,132,70,16)):
        edges = np.maximum(edges, np.clip(1-np.abs(sd+4)/7, 0, 1))
    chips = np.clip(noise(N,N,9)*.7 + noise(N,N,70)*.8 - .8, 0, 1)
    col += (edges*chips*55 + sc*62)[...,None]
    grime = noise(N,N,260)*3.5 + noise(N,N,60)*2
    col += (br*5.5 + grime + noise(N,N,2)*1.5)[...,None]
    # light from the upper left
    gy, gx = np.gradient(ndimage.gaussian_filter(h, 2.2))
    gx *= S*1.1; gy *= S*1.1
    nz = 1/np.sqrt(gx*gx+gy*gy+1); nx, ny = -gx*nz, -gy*nz
    lx, ly, lz = -.45, -.62, .64
    dif = np.clip(nx*lx+ny*ly+nz*lz, 0, 1)
    spec = np.clip(nx*(lx*.55)+ny*(ly*.55)+nz*.91, 0, 1)**24
    ao = 1 - np.clip((ndimage.gaussian_filter(h, 16)-h)/26, 0, .5)
    sheen = 1 + .20*np.exp(-(((xx-yy*.35)-300)/190)**2) + .09*np.exp(-(((xx-yy*.35)-640)/60)**2) - .12*(yy/W)
    out = col*((.38+.97*dif)*ao*sheen)[...,None] + (spec*44*(1+.3*br))[...,None]*np.clip(np.hypot(gx,gy)*3,.12,1)[...,None]
    save(down(Image.fromarray(np.clip(out,0,255).astype(np.uint8)), W, W), "crate.png")

if __name__ == "__main__":
    import sys
    steps = dict(hud=hud, bills=bills, back=back, rings=rings, dial=dial, crate=crate)
    for n in sys.argv[1:] or steps:
        RNG = np.random.default_rng(42 + list(steps).index(n))  # each step reproducible on its own
        steps[n]()
    print("total MB: %.1f" % (sum(os.path.getsize(os.path.join(HERE,f)) for f in os.listdir(HERE) if f.endswith(".png"))/1e6))

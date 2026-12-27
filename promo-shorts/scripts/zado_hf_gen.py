import os, json
D = "/workspaces/zad-ep4-voice/promo-shorts/zado-trend/hf"
W, H = 1080, 1920
# (id, start, duration) on a 96 BPM grid: one beat = 0.625 s
SHOTS = [("s1", 0, 1.875), ("s2", 1.875, 2.5), ("s3", 4.375, 3.125), ("s4", 7.5, 5.0),
         ("s5", 12.5, 7.5), ("s6", 20.0, 4.375), ("s7", 24.375, 5.625)]

BASE = """
  @font-face { font-family: "Cairo"; src: url("assets/fonts/Cairo.ttf"); font-weight: 200 1000; }
  #root { position: absolute; inset: 0; overflow: hidden; background: BG; }
  #root .full { position: absolute; inset: 0; }
  #root .zado { position: absolute; left: 50%; transform-origin: 50% 100%; }
  #root .w3d { position: absolute; left: 120px; width: 768px; text-align: center; direction: rtl; }
  #root .word { display: inline-block; font-family: "Cairo"; font-weight: 900; line-height: 1.1; color: #FFFDF8;
    text-shadow: EXTRUDE, 0 34px 50px rgba(0,0,0,.45); }
  #root .flash { background: #FFFDF8; }
"""
def extrude(c1, c2, n=12):
    return ", ".join(f"0 {2*i}px 0 {c1 if i < n-2 else c2}" for i in range(1, n+1))

def scene(sid, dur, bg, css, body, js, ex=("#1B4332", "#143225")):
    style = BASE.replace("BG", bg).replace("EXTRUDE", extrude(*ex)) + css
    html = f"""<template>
<style>{style}</style>
<div id="root" data-composition-id="{sid}" data-width="{W}" data-height="{H}" data-layout-allow-overflow data-layout-allow-overlap>
{body}
  <div id="{sid}-flash" class="full flash"></div>
</div>
<script>
(function () {{
  const tl = gsap.timeline({{ paused: true }});
  const q = (s) => "#{sid}-" + s;
  tl.fromTo(q("flash"), {{ opacity: 0.9 }}, {{ opacity: 0, duration: 0.14, ease: "power2.out" }}, 0);
{js}
  window.__timelines["{sid}"] = tl;
}})();
</script>
</template>
"""
    open(f"{D}/compositions/{sid}.html", "w").write(html)

def fg(sid, origin):
    """Cutout layer wrapper (punch) + img (parallax), only if the _fg.png exists at generation time."""
    ok = os.path.exists(f"{D}/assets/keys/{sid}_fg.png")
    css = f"  #{sid}-fw {{ transform-origin: {origin}; }}\n  #{sid}-f {{ width: 100%; height: 100%; object-fit: cover; transform-origin: {origin}; }}\n" if ok else ""
    html = f'\n  <div id="{sid}-fw" class="full"><img id="{sid}-f" class="full" src="assets/keys/{sid}_fg.png" alt=""></div>' if ok else ""
    return ok, css, html

def slam(sel, at, frm="rotationX: -75, z: -400, scale: 1.6"):
    return (f'  tl.fromTo({sel}, {{ opacity: 0, {frm}, transformPerspective: 900 }}, '
            f'{{ opacity: 1, rotationX: 0, rotationY: 0, z: 0, scale: 1, duration: 0.32, ease: "back.out(2.2)" }}, {at});\n')

def bob(sel, dur, amp=18, cyc=0.625):
    reps = max(0, int(dur / cyc) - 1)
    return (f'  tl.fromTo({sel}, {{ y: 0 }}, {{ y: -{amp}, duration: {cyc/2}, ease: "sine.inOut", yoyo: true, '
            f'repeat: {reps*2+1} }}, 0);\n')

# s1 — keyframe: Zado lowers his shades; push-in to the eyes, heartbeat shake
f1, f1css, f1html = fg("s1", "50% 45%")
scene("s1", 1.875, "#030a07", f1css + """
  #s1-k { width: 100%; height: 100%; object-fit: cover; transform-origin: 50% 45%; }
  #s1-vig { background: radial-gradient(circle at 50% 45%, transparent 45%, rgba(0,0,0,.75)); }
""", """  <img id="s1-k" class="full" src="assets/keys/s1.jpg" alt="">""" + f1html + """
  <div id="s1-vig" class="full"></div>""",
(f'  tl.fromTo(q("k"), {{ scale: 1.0, opacity: 0.45 }}, {{ scale: {1.18 if f1 else 1.3}, opacity: 1, duration: 1.875, ease: "power2.in" }}, 0);\n'
'  tl.fromTo(q("k"), { x: 0 }, { x: -14, duration: 0.06, yoyo: true, repeat: 3 }, 1.25);\n')
+ ('  tl.fromTo(q("f"), { scale: 1.0, y: 20, opacity: 0.45 }, { scale: 1.12, y: 0, opacity: 1, duration: 1.875, ease: "power2.in" }, 0);\n'
'  tl.fromTo(q("fw"), { scale: 1 }, { scale: 1.06, duration: 0.15, ease: "power2.out", yoyo: true, repeat: 1 }, 1.25);\n' if f1 else ""))

# s2 — beat montage, one pose per beat, colour block swaps, «بذرة وحدة»
poses = [("happy", "#7AE3B6"), ("idea", "#1B4332"), ("travel", "#FF8D9A"), ("kitchen", "#A6F5D9")]
body = ""
for i, (p, c) in enumerate(poses):
    body += f'  <div id="s2-bg{i}" class="full clip" data-start="{i*0.625}" data-duration="0.625" style="background:{c}"></div>\n'
    body += f'  <img id="s2-p{i}" class="zado clip" data-start="{i*0.625}" data-duration="0.625" src="assets/zado/{p}.png" alt="">\n'
body += '  <div id="s2-t" class="w3d" style="top:390px"><span id="s2-w" class="word" style="font-size:150px" data-var-text="w_seed">بذرة وحدة</span></div>\n'
js = "".join(f'  tl.fromTo(q("p{i}"), {{ scale: 1.25, rotation: {(-1)**i*8} }}, {{ scale: 1, rotation: 0, duration: 0.3, ease: "back.out(3)" }}, {i*0.625});\n' for i in range(4))
js += slam('q("w")', 0.0)
js += "".join(f'  tl.fromTo(q("w"), {{ scale: 1.12 }}, {{ scale: 1, duration: 0.2, ease: "power2.out" }}, {i*0.625});\n' for i in range(1, 4))
scene("s2", 2.5, "#7AE3B6", """
  #root .zado { width: 820px; bottom: 260px; margin-left: -410px; }
""", body, js)

# s3 — keyframe: suited Zado in a rainy Najd alley, «أربع عوالم»
f3, f3css, f3html = fg("s3", "50% 60%")
scene("s3", 3.125, "#05070f", f3css + """
  #s3-k { width: 100%; height: 100%; object-fit: cover; transform-origin: 50% 60%; }
  #s3-rain { inset: -400px 0 0 0; opacity: .35;
    background: repeating-linear-gradient(105deg, transparent 0 22px, rgba(166,245,217,.55) 22px 24px, transparent 24px 61px); }
  #s3-shade { background: linear-gradient(rgba(5,7,15,.55), transparent 35%, transparent 75%, rgba(5,7,15,.6)); }
  #s3-tag { position: absolute; top: 300px; left: 120px; width: 768px; text-align: center; font: 900 52px "Cairo"; color: #A6F5D9; letter-spacing: 4px; }
""", """  <img id="s3-k" class="full" src="assets/keys/s3.jpg" alt="">""" + f3html + """
  <div id="s3-rain" class="full"></div>
  <div id="s3-shade" class="full"></div>
  <div id="s3-t" class="w3d" style="top:390px"><span id="s3-w" class="word" style="font-size:150px" data-var-text="w_worlds">أربع عوالم</span></div>
  <div id="s3-tag" data-var-text="tag_najd">١ · نجد</div>""",
'  tl.fromTo(q("k"), { scale: 1.18, x: 40 }, { scale: 1.0, x: 0, duration: 3.125, ease: "power2.out" }, 0);\n'
+ ('  tl.fromTo(q("f"), { scale: 1.0, y: 20 }, { scale: 1.08, y: 0, duration: 3.125, ease: "power2.out" }, 0);\n'
'  tl.fromTo(q("fw"), { scale: 1 }, { scale: 1.07, duration: 0.15, ease: "power2.out", yoyo: true, repeat: 1 }, 0.625);\n' if f3 else "") +
'  tl.fromTo(q("rain"), { y: 0 }, { y: 400, duration: 3.125, ease: "none" }, 0);\n'
+ slam('q("w")', 0.625) +
'  tl.fromTo(q("tag"), { opacity: 0, y: 30 }, { opacity: 1, y: 0, duration: 0.25 }, 1.25);\n',
ex=("#4d5a8a", "#1d2340"))

# s4 — Jeddah al-Balad gold, flying bills, travel pose
import random
r = random.Random(4)
bills = ""; bjs = ""
for i in range(10):
    x, rot, d = r.randint(40, 900), r.randint(-40, 40), r.uniform(2.2, 4.0)
    bills += f'  <div id="s4-b{i}" class="bill" style="left:{x}px">﷼ {r.choice([120, 340, 75, 960, 48])}</div>\n'
    bjs += (f'  tl.fromTo(q("b{i}"), {{ y: 2100, rotation: {rot} }}, {{ y: -300, rotation: {rot+r.choice([-200,200])}, '
            f'duration: {d:.2f}, ease: "none" }}, {r.uniform(0, 1.6):.2f});\n')
scene("s4", 5.0, "radial-gradient(circle at 50% 35%, #ffe6a8, #c98a1d 55%, #4a2a07)", """
  #s4-rays { inset: -50%; background: repeating-conic-gradient(from 0deg, rgba(255,253,248,.18) 0 6deg, transparent 6deg 18deg); }
  #root .bill { position: absolute; top: 0; padding: 18px 34px; border-radius: 14px; background: #FFFDF8; color: #1B4332;
    font: 900 56px "Cairo"; box-shadow: 0 14px 30px rgba(0,0,0,.3); }
  #s4-z { width: 760px; bottom: 300px; margin-left: -380px; }
  #s4-t { z-index: 5; }
  #s4-tag { position: absolute; top: 300px; left: 120px; width: 768px; text-align: center; font: 900 52px "Cairo"; color: #4a2a07; }
""", f"""  <div id="s4-rays" class="full"></div>
{bills}  <img id="s4-z" class="zado" src="assets/zado/travel.png" alt="">
  <div id="s4-t" class="w3d" style="top:390px"><span id="s4-w" class="word" style="font-size:150px" data-var-text="w_bills">الفواتير طايرة</span></div>
  <div id="s4-tag" data-var-text="tag_jeddah">٢ · جدة</div>""",
'  tl.fromTo(q("rays"), { rotation: 0 }, { rotation: 40, duration: 5, ease: "none" }, 0);\n'
+ bjs + bob('q("z")', 5.0, 22) + slam('q("w")', 0.3, 'rotationY: 80, z: -300, scale: 1.4') +
'  tl.fromTo(q("tag"), { opacity: 0 }, { opacity: 1, duration: 0.25 }, 0.9);\n'
'  tl.fromTo(q("z"), { scale: 1 }, { scale: 1.18, duration: 0.3, ease: "back.out(3)" }, 3.75);\n',
ex=("#8a5a12", "#4a2a07"))

# s5 — sprout macro (first 3.125 s, breakdown) then Riyadh hologram + terminal «> زادو»
scene("s5", 7.5, "linear-gradient(#02110d, #04271f 55%, #021a14)", """
  #s5-grid { left: -50%; right: -50%; top: 50%; bottom: -40%; transform-origin: 50% 0;
    background-image: linear-gradient(rgba(122,227,182,.45) 2px, transparent 2px), linear-gradient(90deg, rgba(122,227,182,.45) 2px, transparent 2px);
    background-size: 120px 120px; }
  #s5-sprout { position: absolute; width: 900px; left: 90px; top: 500px; }
  #s5-z { width: 640px; bottom: 520px; margin-left: -320px; filter: drop-shadow(0 0 60px rgba(166,245,217,.7)) hue-rotate(10deg); }
  #s5-scan { background: repeating-linear-gradient(transparent 0 6px, rgba(166,245,217,.08) 6px 8px); }
  #s5-term { position: absolute; left: 150px; width: 600px; top: 410px; padding: 34px 44px; border: 3px solid #7AE3B6; border-radius: 22px;
    background: rgba(2,17,13,.75); direction: rtl; font: 900 150px "Cairo"; color: #A6F5D9; text-shadow: 0 0 30px rgba(122,227,182,.9); }
  #s5-cmd { display: inline-block; }
  #s5-tag { position: absolute; top: 300px; left: 120px; width: 768px; text-align: center; font: 900 52px "Cairo"; color: #7AE3B6; }
""", """  <div id="s5-grid" class="full"></div>
  <div id="s5-sp" class="full clip" data-start="0" data-duration="3.125"><img id="s5-sprout" src="assets/zado/sprout.png" alt=""></div>
  <div id="s5-holo" class="full clip" data-start="3.125" data-duration="4.375">
    <img id="s5-z" class="zado" src="assets/zado/agent.png" alt="">
    <div id="s5-term"><span id="s5-cmd" data-var-text="w_cmd">&lt; زادو</span></div>
    <div id="s5-tag" data-var-text="tag_riyadh">٣ · الرياض</div>
  </div>
  <div id="s5-scan" class="full"></div>""",
'  tl.fromTo(q("grid"), { rotationX: 72, transformPerspective: 700, backgroundPositionY: "0px" }, { rotationX: 72, backgroundPositionY: "960px", duration: 7.5, ease: "none" }, 0);\n'
'  tl.fromTo(q("sprout"), { scale: 0.6, rotation: -12, opacity: 0 }, { scale: 1.15, rotation: 6, opacity: 1, duration: 3.0, ease: "power1.inOut" }, 0);\n'
'  tl.fromTo(q("z"), { scale: 0.2, opacity: 0 }, { scale: 1, opacity: 1, duration: 0.45, ease: "back.out(2)" }, 3.125);\n'
+ bob('q("z")', 4.0, 16).replace(", 0);", ", 3.6);") +
'  tl.fromTo(q("term"), { opacity: 0, scaleY: 0.05 }, { opacity: 1, scaleY: 1, duration: 0.2 }, 3.4);\n'
'  tl.fromTo(q("cmd"), { clipPath: "inset(0 0 0 100%)" }, { clipPath: "inset(0 0 0 0%)", duration: 0.9, ease: "steps(5)" }, 3.6);\n'
'  tl.fromTo(q("tag"), { opacity: 0 }, { opacity: 1, duration: 0.25 }, 4.4);\n'
'  tl.fromTo(q("term"), { x: 0 }, { x: 10, duration: 0.05, yoyo: true, repeat: 3 }, 5.0);\n')

# s6 — storm, lightning on beats, «مدبّر البيت»
light = "".join(f'  tl.fromTo(q("bolt"), {{ opacity: 0.85 }}, {{ opacity: 0, duration: 0.18 }}, {t});\n' for t in (0.625, 1.875, 2.5, 3.75))
scene("s6", 4.375, "linear-gradient(#0d0a1f, #2a1f4d 60%, #120c24)", """
  #s6-rain { inset: -500px 0 0 0; opacity: .6;
    background: repeating-linear-gradient(100deg, transparent 0 14px, rgba(255,253,248,.4) 14px 16px, transparent 16px 40px); }
  #s6-bolt { background: radial-gradient(circle at 70% 10%, #fffdf8, rgba(166,245,217,.4) 40%, transparent 70%); opacity: 0; }
  #s6-z { width: 700px; bottom: 320px; margin-left: -350px; }
  #s6-tag { position: absolute; top: 300px; left: 120px; width: 768px; text-align: center; font: 900 52px "Cairo"; color: #FF8D9A; }
""", """  <div id="s6-rain" class="full"></div>
  <div id="s6-bolt" class="full"></div>
  <img id="s6-z" class="zado" src="assets/zado/helpful.png" alt="">
  <div id="s6-t" class="w3d" style="top:390px"><span id="s6-w" class="word" style="font-size:150px" data-var-text="w_manager">مدبّر البيت</span></div>
  <div id="s6-tag" data-var-text="tag_storm">٤ · العاصفة</div>""",
'  tl.fromTo(q("rain"), { y: 0, x: 0 }, { y: 500, x: -80, duration: 4.375, ease: "none" }, 0);\n' + light +
'  tl.fromTo(q("z"), { rotation: -4 }, { rotation: 4, duration: 0.3125, ease: "sine.inOut", yoyo: true, repeat: 13 }, 0);\n'
+ slam('q("w")', 0.625, 'rotationX: 90, z: -500, scale: 2') +
'  tl.fromTo(q("tag"), { opacity: 0 }, { opacity: 1, duration: 0.25 }, 1.25);\n'
'  tl.fromTo(q("z"), { scale: 1 }, { scale: 1.12, duration: 0.25, ease: "back.out(3)" }, 3.125);\n',
ex=("#5b2a5e", "#2a1030"))

# s7 — dawn: giant sprout grows behind the hero, «النبتة ثابتة» then «زاد»
scene("s7", 5.625, "linear-gradient(#FFFDF8, #c9f4e0 55%, #7AE3B6)", """
  #s7-sun { position: absolute; width: 1400px; height: 1400px; left: -160px; top: 300px; border-radius: 50%;
    background: radial-gradient(circle, rgba(255,253,248,1), rgba(166,245,217,.0) 65%); }
  #s7-big { position: absolute; width: 1500px; left: -210px; top: 120px; transform-origin: 50% 100%; opacity: .9; }
  #s7-z { width: 820px; bottom: 250px; margin-left: -410px; }
  #s7-logo { position: absolute; left: 120px; width: 660px; top: 480px; text-align: center; font: 900 300px/1 "Cairo"; color: #1B4332;
    text-shadow: 0 6px 0 #143225, 0 12px 0 #143225, 0 18px 0 #143225, 0 40px 60px rgba(20,50,37,.35); }
  #s7-veil { background: #FFFDF8; }
  #s7-mark { position: absolute; width: 170px; left: 365px; top: 300px; }
  #s7-slogan { position: absolute; left: 120px; width: 660px; top: 850px; text-align: center; direction: rtl; font: 900 70px/1.3 "Cairo"; color: #1B4332; }
  #s7-cta { position: absolute; left: 120px; width: 660px; top: 1090px; text-align: center; direction: rtl; }
  #s7-btn { display: inline-block; padding: 22px 50px; border-radius: 999px; background: #C68216; color: #FFFDF8; font: 900 46px "Cairo";
    box-shadow: 0 10px 0 #A5680E, 0 30px 50px rgba(20,50,37,.35); }
""", """  <div id="s7-sun"></div>
  <img id="s7-big" src="assets/zado/sprout.png" alt="">
  <img id="s7-z" class="zado" src="assets/zado/hero.png" alt="">
  <div id="s7-t" class="w3d clip" data-start="0" data-duration="2.5" style="top:390px"><span id="s7-w" class="word" style="font-size:135px" data-var-text="w_steady">النبتة ثابتة</span></div>
  <div id="s7-veil" class="full clip" data-start="2.5" data-duration="3.125"></div>
  <div id="s7-l" class="full clip" data-start="2.5" data-duration="3.125">
    <img id="s7-mark" src="assets/zad_logo.svg" alt="">
    <div id="s7-logo" data-var-text="w_logo">زاد</div>
    <div id="s7-slogan" data-var-text="w_slogan">بيت واحد،<br>على نفس الصفحة</div>
    <div id="s7-cta"><span id="s7-btn" data-var-text="w_cta">حمّل زاد من Google Play</span></div>
  </div>""",
'  tl.fromTo(q("big"), { scale: 0.1, opacity: 0 }, { scale: 1, opacity: 0.35, duration: 2.6, ease: "power2.out" }, 0);\n'
'  tl.fromTo(q("sun"), { scale: 0.6 }, { scale: 1.1, duration: 3.1, ease: "sine.out" }, 0);\n'
'  tl.fromTo(q("z"), { y: 900 }, { y: 0, duration: 0.5, ease: "back.out(1.6)" }, 0);\n'
+ bob('q("z")', 2.5, 14).replace(", 0);", ", 0.6);") + slam('q("w")', 0.625) +
'  tl.fromTo(q("veil"), { opacity: 0 }, { opacity: 1, duration: 0.12 }, 2.5);\n'
'  tl.fromTo(q("logo"), { scale: 2.4, opacity: 0, rotationX: -60, transformPerspective: 900 }, { scale: 1, opacity: 1, rotationX: 0, duration: 0.45, ease: "back.out(2)" }, 2.5);\n'
'  tl.fromTo(q("mark"), { scale: 0, rotation: -30 }, { scale: 1, rotation: 0, duration: 0.4, ease: "back.out(2.5)" }, 2.6);\n'
'  tl.fromTo(q("slogan"), { opacity: 0, y: 40 }, { opacity: 1, y: 0, duration: 0.3, ease: "power3.out" }, 2.85);\n'
'  tl.fromTo(q("btn"), { scale: 0, opacity: 0 }, { scale: 1, opacity: 1, duration: 0.35, ease: "back.out(2.5)" }, 3.2);\n'
'  tl.fromTo(q("btn"), { scale: 1 }, { scale: 1.06, duration: 0.3125, ease: "sine.inOut", yoyo: true, repeat: 5 }, 3.55);\n')

hosts = "\n".join(
    f'      <div id="{s}" data-composition-id="{s}" data-composition-src="compositions/{s}.html" class="clip" '
    f'data-start="{st}" data-duration="{d}" data-track-index="1" data-track-kind="graphics" data-width="{W}" data-height="{H}"></div>'
    for s, st, d in SHOTS)
open(f"{D}/index.html", "w").write(f"""<!DOCTYPE html>
<html lang="ar">
  <head>
    <meta charset="utf-8">
    <title>زادو · بذرة وحدة… أربع عوالم</title>
    <script src="https://cdn.jsdelivr.net/npm/gsap@3.14.2/dist/gsap.min.js"></script>
    <style>html, body {{ margin: 0; background: #000; }}</style>
  </head>
  <body>
    <div id="root" data-composition-id="main" data-start="0" data-duration="30" data-width="{W}" data-height="{H}" data-fps="30">
{hosts}
      <audio id="beat" class="clip" src="assets/beat.m4a" data-start="0" data-duration="30" data-track-index="2" data-volume="1"></audio>
    </div>
    <script>
      window.__timelines = window.__timelines || {{}};
      window.__timelines["main"] = gsap.timeline({{ paused: true }});
    </script>
  </body>
</html>
""")
print("written")

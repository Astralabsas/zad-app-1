"""posts.json -> OUT/<id>/1.jpg ... (1080x1350; TikTok refuses PNG). Usage: render.py CHROME FFMPEG OUT [id ...]

One tall screenshot per post, cut by ffmpeg: starting Chrome per slide is slow."""
import html, json, subprocess, sys
from pathlib import Path
H = Path(__file__).resolve().parent
PUB = H.parent / 'ep4/project/public'
chrome, ffmpeg, out, only = sys.argv[1], sys.argv[2], Path(sys.argv[3]).resolve(), sys.argv[4:]
POS = {'e7_offer': 45, 'e9_carry': 10, 's6_bread': 25, 'e7_cart': 10, 'e4_payday': 45, 's5_items': 22, 'n_happy': 55, 'n_end': 62, 'e3_night': 45, 'e3_family': 35, 'e9_sofa': 55, 'dad_calc': 30}
CSS = f'''@font-face{{font-family:Alex;src:url({(PUB / "f/alex.ttf").as_uri()});font-weight:100 900}}
*{{margin:0;box-sizing:border-box}}section{{position:relative;width:1080px;height:1350px;overflow:hidden;font-family:Alex;direction:rtl;background:#0f5a38}}
img.p{{position:absolute;top:0;left:0;width:1080px;height:900px;object-fit:cover}}
.b{{position:absolute;top:880px;left:0;right:0;bottom:0;background:#fcf9f0;border-top:14px solid #7ae3b6;text-align:center;padding:0 70px;display:flex;flex-direction:column;justify-content:center;gap:28px;padding-bottom:70px;color:#0c3b2a}}
h1{{font-size:88px;font-weight:900;line-height:1.2;text-wrap:balance}}p{{font-size:52px;font-weight:700;line-height:1.35;color:#c9241f;text-wrap:balance}}
.c .b,.cta .b{{background:#0f5a38;color:#dbe78b}}.c p,.cta p{{color:#fcf9f0}}.c h1{{font-size:90px}}
.f{{position:absolute;bottom:26px;left:60px;right:60px;display:flex;justify-content:space-between;align-items:center;font-size:34px;font-weight:700;opacity:.85}}
.f span:first-child{{display:flex;gap:10px;align-items:center}}.t{{position:absolute;top:36px;left:40px;background:#071c15b0;color:#fff;font-size:32px;font-weight:700;padding:6px 18px;border-radius:8px}}'''
AR = str.maketrans('0123456789', '٠١٢٣٤٥٦٧٨٩')
for post in json.loads((H / 'posts.json').read_text()):
    if only and post['id'] not in only: continue
    d = out / post['id']; d.mkdir(parents=True, exist_ok=True)
    n = len(post['slides'])
    body = ''
    for i, s in enumerate(post['slides'], 1):
        photo, head, sub = s[:3]
        cls = 'c' if i == 1 else 'cta' if s[3:] else ''
        src = PUB / f'ph/{photo}.jpg'
        assert src.exists(), src
        tag = post.get('note', 'مشهد تمثيلي')
        foot = 'زاد على Google Play' if cls == 'cta' else 'زاد'
        body += f'''<section class="{cls}"><img class=p src="{src.as_uri()}" style="object-position:50% {POS.get(photo, 15)}%">
{'' if photo.startswith('n_') else f'<div class=t>{tag}</div>'}<div class=b><h1>{html.escape(head)}</h1><p>{html.escape(sub)}</p><div class=f><span><img src="{(PUB / 'i/logo.svg').as_uri()}" width=52>{foot}</span><span>{f'{i} من {n}'.translate(AR)}</span></div></div></section>'''
    page, tall = d / 'all.html', d / 'all.png'
    page.write_text(f'<!doctype html><meta charset=utf-8><style>{CSS}</style>{body}')
    subprocess.run([chrome, '--headless', '--no-sandbox', '--disable-gpu', '--disable-dev-shm-usage', '--hide-scrollbars', '--allow-file-access-from-files', f'--window-size=1080,{1350 * n}', '--virtual-time-budget=3000', f'--screenshot={tall}', page.as_uri()], check=True, capture_output=True, timeout=60)
    subprocess.run([ffmpeg, '-v', 'error', '-y', '-i', tall, '-vf', 'untile=1x%d' % n, '-q:v', '2', d / '%d.jpg'], check=True)
    assert len(list(d.glob('[1-9].jpg'))) == n
    print(post['id'], n)

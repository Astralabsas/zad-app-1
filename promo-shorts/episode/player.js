// مخرج الحلقة: كل لقطة مدتها من طول صوتها (timeline.json اللي بيكتبه build.py).
const D = new URLSearchParams(location.search).get('d') || 'eg';
const CAP = {
  eg: {hook: ['محكمة!', 'المرتب', '*اتقتل!'], who: ['مين', 'آخر', 'واحد', '*شافه؟'], sara: ['المتهم:', '*طارق!'],
    tarek: ['دي', 'طلبات', '*صغيرة!'], malak: ['عندي', '*دليل!'], receipt: ['صوّر', '*الفاتورة', 'وأكّد'],
    spend: ['الحكم', '*بالأرقام'], shock: ['الصغيرة', 'طلعت', '*كبيرة!'], money: ['وفاضل', '*كام؟', 'باين'],
    cta: ['تدبير', 'ذكي', 'لبيت', '*هادي'], teta: ['مين', '*المتهم', 'في', 'بيتكم؟']},
  sa: {hook: ['محكمة!', 'الراتب', '*راح', '*فيها!'], who: ['مين', 'آخر', 'واحد', '*شافه؟'], sara: ['المتهم:', '*طارق!'],
    tarek: ['والله', 'طلبات', '*صغيرة!'], malak: ['عندي', '*دليل!'], receipt: ['صوّر', '*الفاتورة', 'وأكّد'],
    spend: ['الحكم', '*بالأرقام'], shock: ['الصغيرة', 'طلعت', '*مرة', '*كبيرة!'], money: ['والباقي؟', '*واضح', 'قدامك'],
    cta: ['تدبير', 'ذكي', 'لبيت', '*هادئ'], teta: ['مين', '*المتهم', 'في', 'بيتكم؟']},
};
const cl = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const spr = t => (t <= 0 ? 0 : 1 - Math.exp(-7 * t) * Math.cos(13 * t));
const layer = document.getElementById('layer'), cap = document.getElementById('cap'), note = document.getElementById('note');
const gl = () => document.getElementById('gl');
let T, BG, ZADO, scene = null;

const ch = (name, h, left, extra = '') => `<img class="ch" data-ch src="assets/cut/${D}/char_${name}.png" style="height:${h}px;left:${left}px;${extra}">`;
const bg = () => `<img class="full" data-bg src="${BG}">`;
const zado = (w, left, top) => `<img data-z src="${ZADO}" style="position:absolute;width:${w}px;left:${left}px;top:${top}px">`;
const phone = file => bg() + `<div class="phone" data-pop><img src="assets/app/${file}"></div>`;

// السعودي: كروت توضيحية بالريال (الشاشات الحقيقية المتاحة بالجنيه)
const SA = {
  receipt: () => bg() + `<div class="card" data-pop><div class="mid">فاتورة السوبرماركت</div>
    <div class="row"><span>حليب وأجبان</span><span>٤٨ ر.س</span></div><div class="row"><span>خضار</span><span>٣٥ ر.س</span></div>
    <div class="row"><span>سناكس</span><span>٦٢ ر.س</span></div><div class="mid" style="margin-top:50px;background:#064e3b;color:#fff;border-radius:40px">أكّد وسجّل</div></div>`,
  spend: () => bg() + `<div class="card" data-pop><div class="mid">مصاريف الشهر</div>${[['أكل وبقالة', '٢٬٤٠٠', 62, '#37c98e'], ['بنزين ومشاوير', '٩٠٠', 24, '#37c98e'], ['طلبات «صغيرة»', '٣٬٨٥٠', 100, '#d95726']]
    .map(([n, v, p, c]) => `<div class="row"><span>${n}</span><span>${v} ر.س</span></div><div class="bar"><i data-bar="${p}" style="background:${c}"></i></div>`).join('')}</div>`,
  money: () => bg() + `<div class="card" data-pop><div class="mid">الباقي لآخر الشهر</div><div class="big" data-count="1800">٠</div><div class="mid">ر.س</div></div>`,
};
const EG = {
  receipt: () => phone('069_receipt_scan.png'),
  spend: () => phone('j_brain_05_the-distribution-totals-the-expenses.png'),
  money: () => phone('010_money.png'),
};

const HTML = {
  sara: () => bg() + ch('sara', 1330, 43),
  tarek: () => bg() + ch('tarek', 1330, 43),
  malak: () => bg() + ch('malak', 1330, 43) + Array.from({length: 12}, (_, i) => `<div class="paper" data-paper="${i}"></div>`).join(''),
  shock: () => bg() + ch('sara', 1050, -190) + ch('tarek', 1180, 330) + ch('malak', 820, 210),
  teta: () => bg() + ch('teta', 1310, 20) + zado(380, 690, 1380),
  cta: () => `<div class="full" style="background:radial-gradient(circle at 50% 35%,#0f7a5a,#063c2d)"></div>
    <div data-pop style="position:absolute;left:390px;top:300px;width:300px;height:300px;border-radius:84px;background:#fbfaf8;display:flex;align-items:center;justify-content:center"><img src="assets/logo.svg" style="width:240px"></div>
    <div style="position:absolute;top:620px;width:1080px;text-align:center;font-size:190px;font-weight:900;color:#fff;line-height:1.4">زاد</div>
    ${zado(520, 280, 980)}
    <div dir="rtl" style="position:absolute;top:1700px;width:1080px;text-align:center;font-size:50px;font-weight:800;color:#fff">حمّل زاد من <bdi>Google Play</bdi></div>`,
};

function build(key) {
  scene = key;
  const three = key === 'hook' || key === 'who';
  gl().style.visibility = three ? 'visible' : 'hidden';
  const f = HTML[key] || (D === 'sa' ? SA[key] : EG[key]);
  layer.innerHTML = three ? '' : f();
  note.style.display = ['receipt', 'spend', 'money'].includes(key) ? 'block' : 'none';
  cap.style.top = key === 'cta' ? '850px' : '240px';
  return Promise.all([...layer.querySelectorAll('img')].map(i => i.decode().catch(() => {})));
}

window.frame = async t => {
  const s = T.segments.find(x => t < x.start + x.dur) || T.segments[T.segments.length - 1];
  if (s.key !== scene) await build(s.key);
  const k = t - s.start, u = cl(k / s.dur), mouth = s.mouth[Math.floor(k * T.fps)] || 0;
  if (s.key === 'hook' || s.key === 'who') {
    window.stage.zado(t, u, s.key, {mouth, hits: T.hits, money: s.key === 'hook' ? s.start + s.dur * .45 : -1});
  }
  const q = sel => layer.querySelectorAll(sel);
  q('[data-bg]').forEach(e => (e.style.transform = `scale(${1.06 + u * .07})`));
  q('[data-ch]').forEach((e, i) => {
    const p = spr(k - i * .1), talk = 1 + mouth * .018, breathe = 1 + Math.sin(t * 3 + i) * .006;
    e.style.transform = `translateY(${(1 - p) * 700 - Math.abs(Math.sin(t * 7)) * mouth * 16}px) scale(${(1 + u * .03) * breathe},${(1 + u * .03) * talk}) rotate(${Math.sin(t * 2 + i) * .5}deg)`;
  });
  q('[data-pop]').forEach(e => (e.style.transform = `scale(${spr(k) * (1 + u * .04)}) rotate(${(1 - spr(k)) * -6 + Math.sin(t * 1.6) * .6}deg)`));
  q('[data-z]').forEach(e => (e.style.transform = `translateY(${(1 - spr(k - .15)) * 600 - Math.abs(Math.sin(t * 6)) * (8 + mouth * 22)}px)`));
  q('[data-bar]').forEach(e => (e.style.width = `${e.dataset.bar * cl((k - .2) / .8)}%`));
  q('[data-count]').forEach(e => (e.textContent = Math.round(e.dataset.count * cl((k - .15) / .9)).toLocaleString('ar-EG')));
  q('[data-paper]').forEach(e => {
    const i = +e.dataset.paper, f = k * (1 + (i % 4) * .15) - i * .05;
    e.style.left = `${(i * 263) % 950}px`;
    e.style.top = `${-300 + Math.max(0, f) * 1250}px`;
    e.style.transform = `rotate(${i * 47 + f * 160}deg)`;
  });
  cap.innerHTML = CAP[D][s.key].map((w, j) => {
    const p = spr(k - j * .12), gold = w.startsWith('*');
    return `<${gold ? 'b' : 'span'} style="display:inline-block;margin:0 12px;transform:scale(${p});opacity:${cl(p * 3)}">${gold ? w.slice(1) : w}</${gold ? 'b' : 'span'}>`;
  }).join(' ');
};

window.addEventListener('stage', async () => {
  T = await (await fetch(`work/timeline-${D}.json`)).json();
  await document.fonts.load('900 100px Cairo');
  BG = window.stage.background();
  ZADO = window.stage.portrait();
  await window.frame(0);
  window.ready = true;
});

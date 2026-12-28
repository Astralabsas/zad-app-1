// عالم ورق ستوب موشن: كل حاجة بتتحرك ١٢ خطوة في الثانية، وكل قصاصة بترتعش سنّة زي ما إيد بتحركها.
import React from 'react';
import {AbsoluteFill, Img, staticFile, useCurrentFrame, Easing} from 'remotion';
import {lerp} from '../ep4/kit4';

export const P = {ink: '#17382c', em: '#12633f', deep: '#0d3b2c', mint: '#a9dcbf', lime: '#dfe88f', cream: '#fbf4e2', sand: '#e6c993', clay: '#cf7a4c', clayD: '#a9552f', red: '#cf2f24', sun: '#f6b93b', night: '#17324a', nightL: '#2a5470', sky: '#bfe3dd', white: '#fffdf6'};
const STEP = 12;
export const useS = () => Math.floor((useCurrentFrame() / 30) * STEP + 1e-6) / STEP;
export const rnd = (n) => { const x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); };
const boil = (t, seed, amp) => (rnd(Math.floor(t * 6) * 13.7 + seed) - 0.5) * 2 * amp;
export const back = Easing.out(Easing.back(1.7));
export const TEX = `url(${staticFile('pw/paper.jpg')})`;

export const Defs = () => (
  <svg width="0" height="0" style={{position: 'absolute'}}>
    <defs><pattern id="pp" width="700" height="700" patternUnits="userSpaceOnUse"><image href={staticFile('pw/paper.jpg')} width="700" height="700" /></pattern></defs>
  </svg>
);

// قصاصة مرسومة: لون + حافة فاتحة + ملمس ورق
export const Cut = ({d, c, edge = '#ffffff66', w = 5}) => (
  <g>
    <path d={d} fill={c} stroke={edge} strokeWidth={w} strokeLinejoin="round" />
    <path d={d} fill="url(#pp)" style={{mixBlendMode: 'multiply'}} />
  </g>
);
export const Layer = ({x = 0, y = 0, k = 1, r = 0, o = '540px 1100px', seed = 1, sh = 14, amp = 1, children}) => {
  const t = useS();
  return (
    <svg width="1080" height="1920" style={{position: 'absolute', left: 0, top: 0, overflow: 'visible', transformOrigin: o, transform: `translate(${x + boil(t, seed, amp)}px,${y + boil(t, seed + 5, amp)}px) rotate(${r + boil(t, seed + 9, amp * 0.12)}deg) scale(${k})`, filter: `drop-shadow(0 ${sh}px ${sh * 0.8}px #0a1c1a77)`}}>
      {children}
    </svg>
  );
};

// حافة مقصوصة بالمقص
const ragged = (seed, a = 5) => {
  const pts = [];
  const side = (n, f) => { for (let i = 0; i < n; i++) pts.push(f(i / n, rnd(seed + pts.length * 3.1) * a)); };
  side(7, (u, j) => `${u * 100}% ${j}px`);
  side(5, (u, j) => `calc(100% - ${j}px) ${u * 100}%`);
  side(7, (u, j) => `${100 - u * 100}% calc(100% - ${j}px)`);
  side(5, (u, j) => `${j}px ${100 - u * 100}%`);
  return `polygon(${pts.join(',')})`;
};
export const font = (size, color = P.ink, weight = 900) => ({fontFamily: 'Alex', fontWeight: weight, fontSize: size, color, direction: 'rtl', textAlign: 'center', lineHeight: 1.36, whiteSpace: 'nowrap'});

// كارت ورق: بيقع على المشهد ويثبت. x/y مركزه
export const Card = ({x = 540, y, s = 0, out, w, h, bg = P.cream, rot = 0, seed = 1, size = 80, color, pad = '6px 38px 16px', from = [0, -260], thread, style, children}) => {
  const t = useS();
  if (t < s - 0.01 || (out !== undefined && t >= out + 0.34)) return null;
  const p = lerp(t, s - 0.08, s + 0.34, 0, 1, back);
  const q = out === undefined ? 0 : lerp(t, out, out + 0.34, 0, 1, Easing.in(Easing.quad));
  const sw = thread ? Math.sin(t * 2.3 + seed) * 1.6 : 0;
  return (
    <div style={{position: 'absolute', left: x, top: y, transformOrigin: thread ? `50% ${-thread}px` : '50% 50%', transform: `translate(-50%,-50%) translate(${(1 - p) * from[0] + boil(t, seed, 1.4)}px,${(1 - p) * from[1] - q * 1500 + boil(t, seed + 3, 1.4)}px) rotate(${rot + sw + (1 - p) * 14 + q * 18 + boil(t, seed + 7, 0.35)}deg)`, opacity: Math.min(1, p * 4), filter: `drop-shadow(0 ${10 + (1 - p) * 26}px ${9 + (1 - p) * 16}px #0a1c1a88)`}}>
      {thread ? <div style={{position: 'absolute', left: '50%', bottom: '98%', width: 4, height: thread, background: '#fff9', boxShadow: '1px 0 #0003'}} /> : null}
      <div style={{width: w, height: h, boxSizing: 'border-box', clipPath: ragged(seed), background: `${TEX}, ${bg}`, backgroundSize: '620px', backgroundColor: bg, backgroundBlendMode: 'multiply', padding: pad, ...font(size, color), ...style}}>{children}</div>
    </div>
  );
};
export const Note = ({y = 1368, children}) => (
  <div style={{position: 'absolute', left: 0, width: 1080, top: y, display: 'flex', justifyContent: 'center'}}>
    <div style={{...font(27, '#fff', 600), background: '#0d2a22d9', padding: '4px 20px 9px', borderRadius: 6}}>{children}</div>
  </div>
);

const dune = (y, a, k, ph) => {
  let d = `M -260 2300 L -260 ${y}`;
  for (let x = -260; x <= 1340; x += 40) d += ` L ${x} ${(y + Math.sin(x * k + ph) * a + rnd(x + y) * 7).toFixed(1)}`;
  return d + ' L 1340 2300 Z';
};
const DUNES = [dune(1130, 40, 0.006, 1), dune(1270, 50, 0.0052, 3.4), dune(1560, 46, 0.0045, 0.4)];
const TOWERS = 'M -40 1300 V 930 H 60 V 850 H 150 V 1000 H 205 V 780 L 255 610 L 305 780 V 960 H 400 V 890 H 470 V 1010 H 620 V 900 H 700 V 700 L 730 560 L 742 700 C 752 760 802 760 812 700 L 824 560 L 854 700 V 980 H 930 V 860 H 1010 V 940 H 1120 V 1300 Z';
const crown = (x, y, w, n) => { const s = w / n; let d = ''; for (let i = 0; i < n; i++) d += ` L ${x + i * s + s / 2} ${y - 34} L ${x + (i + 1) * s} ${y}`; return d; };
const HOUSE = `M 250 1420 V 860 ${crown(250, 860, 340, 7)} V 960 ${crown(590, 960, 260, 5)} V 1420 Z`;
const WIN = [[320, 930], [480, 930], [320, 1090], [480, 1090], [660, 1050], [760, 1050]];
const win = (x, y) => `M ${x - 34} ${y + 90} V ${y + 26} Q ${x - 34} ${y - 14} ${x} ${y - 26} Q ${x + 34} ${y - 14} ${x + 34} ${y + 26} V ${y + 90} Z`;

const Palm = ({x, y, k = 1, r = 0}) => (
  <g transform={`translate(${x} ${y}) scale(${k})`}>
    <Cut d="M -14 0 L -6 -300 L 8 -300 L 18 0 Z" c={P.clayD} w={4} />
    <g transform={`translate(0 -300) rotate(${r})`}>
      {[-160, -125, -90, -55, -20, 12, 168].map((a, i) => <g key={a} transform={`rotate(${a})`}><Cut d="M 0 -10 Q 90 -56 182 6 Q 90 -8 0 12 Z" c={i % 2 ? P.em : '#2c8a5c'} w={3} /></g>)}
    </g>
  </g>
);

// الحي كله من ورق. lit: عدد الشبابيك المنوّرة
export const World = ({night = false, lit = 1, k = 1, x = 0, y = 0, house = true}) => {
  const t = useS();
  const cam = (z) => ({x: x * z, y: y * z, k: 1 + (k - 1) * z, o: '540px 1150px'});
  return (
    <AbsoluteFill style={{background: `${TEX}, ${night ? P.night : P.sky}`, backgroundColor: night ? P.night : P.sky, backgroundBlendMode: 'multiply', backgroundSize: '900px'}}>
      <Layer {...cam(0.25)} seed={2} sh={8}>
        {night
          ? [[130, 330], [300, 560], [930, 610], [690, 260], [450, 180]].map(([a, b], i) => (
            <g key={i} transform={`translate(${a} ${b}) rotate(${Math.sin(t * 2 + i) * 9})`}><path d={`M 0 -20 V -${b + 200}`} stroke="#ffffff55" strokeWidth="3" /><Cut d="M 0 -26 L 8 -8 L 27 -7 L 12 5 L 17 24 L 0 13 L -17 24 L -12 5 L -27 -7 L -8 -8 Z" c={P.sun} w={3} /></g>))
          : [[200, 420, 1], [860, 620, 0.8]].map(([a, b, s], i) => (
            <g key={i} transform={`translate(${a + Math.sin(t * 0.7 + i) * 26} ${b}) scale(${s})`}><Cut d="M -150 40 Q -170 -20 -100 -26 Q -80 -90 -10 -72 Q 50 -110 86 -44 Q 160 -44 150 40 Z" c={P.white} /></g>))}
        <g transform={`translate(${night ? 930 : 840} ${night ? 690 : 330}) rotate(${t * (night ? 0 : 9)})`}>
          {night ? <Cut d="M 0 -96 A 96 96 0 1 0 90 40 A 78 78 0 1 1 0 -96 Z" c="#fdeec0" /> : <><Cut d={Array.from({length: 24}, (_, i) => { const R = i % 2 ? 104 : 146; const a = (i * Math.PI) / 12; return `${i ? 'L' : 'M'} ${(Math.cos(a) * R).toFixed(1)} ${(Math.sin(a) * R).toFixed(1)}`; }).join(' ') + ' Z'} c={P.sun} /><circle r="78" fill="#fbd36d" /></>}
        </g>
      </Layer>
      <Layer {...cam(0.45)} seed={3}><Cut d={TOWERS} c={night ? P.nightL : '#8cc7b9'} /></Layer>
      <Layer {...cam(0.65)} seed={4}><Cut d={DUNES[0]} c={night ? '#3f6b72' : '#efd6a4'} /></Layer>
      <Layer {...cam(0.8)} seed={5}><Cut d={DUNES[1]} c={night ? '#6c7f72' : P.sand} /></Layer>
      {house ? (
        <Layer {...cam(1)} seed={6} sh={20}>
          <Palm x={170} y={1440} k={1.15} r={Math.sin(t * 1.7) * 4} />
          <Cut d={HOUSE} c={night ? '#c98a5c' : '#e9b883'} />
          <path d="M 590 960 V 1420" stroke="#0002" strokeWidth="8" />
          <path d="M 262 884 H 580 M 602 984 H 840" stroke="#fff6" strokeWidth="9" strokeDasharray="22 16" />
          {WIN.map(([a, b], i) => {
            const on = i < lit;
            return <g key={i}><path d={win(a, b)} fill={on ? '#ffd667' : '#24403f'} stroke="#fff3dc" strokeWidth="9" style={on ? {filter: 'drop-shadow(0 0 22px #ffcf4d)'} : null} /><path d={`M ${a} ${b - 20} V ${b + 88} M ${a - 32} ${b + 34} H ${a + 32}`} stroke={on ? '#b9782a' : '#122a2a'} strokeWidth="6" /></g>;
          })}
          <Cut d="M 350 1420 V 1290 Q 350 1236 400 1222 Q 450 1236 450 1290 V 1420 Z" c={P.em} />
          <circle cx="430" cy="1330" r="7" fill={P.sun} />
        </Layer>
      ) : null}
      <Layer {...cam(1.35)} seed={8} sh={22}><Cut d={DUNES[2]} c={night ? '#8a6a4a' : '#d9a868'} />{house ? <Palm x={960} y={1610} k={1.4} r={Math.sin(t * 1.5 + 1) * 4} /> : null}</Layer>
    </AbsoluteFill>
  );
};

// فاتورة ورق بتتفرد لتحت: h طولها دلوقتي
export const Bill = ({x, y, w = 420, h, s = 0, out, title, sub, amount, bg = P.white, color = P.ink, rot = 0, seed = 20, numSize = 130}) => {
  const lines = Math.max(0, Math.floor((h - (numSize * 1.4 + 190)) / 46));
  return (
    <Card x={x} y={y + h / 2} w={w} h={h} s={s} out={out} bg={bg} rot={rot} seed={seed} pad="0" color={color}>
      <div style={{background: color, color: bg, ...font(46, bg), paddingBottom: 8}}>{title}</div>
      <div style={{...font(36, color, 700), marginTop: 6}}>{sub}</div>
      <div style={{...font(numSize, color), lineHeight: 1.2}}>{amount}<div style={{...font(44, color, 800), lineHeight: 1.1}}>ريال</div></div>
      {Array.from({length: lines}, (_, i) => <div key={i} style={{height: 12, margin: '34px 44px 0', background: `linear-gradient(270deg,${color}40 ${40 + rnd(i + seed) * 25}%,#0000 0 78%,${color}40 0)`}} />)}
      <div style={{position: 'absolute', left: 0, right: 0, bottom: 0, height: 34, background: 'linear-gradient(#0000,#0003 30%,#fff9 62%,#0004)'}} />
    </Card>
  );
};

// ورقتين بيعدّوا على الشاشة بين المشاهد
export const Wipe = ({c = [P.em, P.lime]}) => {
  const t = useS();
  return c.map((q, i) => (
    <Layer key={i} seed={40 + i} x={lerp(t, i * 0.08, 0.5 + i * 0.08, 1500, -1900, Easing.inOut(Easing.quad))} r={-5}>
      <Cut d={`M 0 -200 ${Array.from({length: 24}, (_, n) => `L ${(rnd(n + i * 50) * 44).toFixed(0)} ${-200 + n * 100}`).join(' ')} L 1500 2200 ${Array.from({length: 24}, (_, n) => `L ${(1450 + rnd(n + 90 + i) * 44).toFixed(0)} ${2100 - n * 100}`).join(' ')} Z`} c={q} w={12} edge="#fffdf6" />
    </Layer>
  ));
};
export const Gran = ({s = 0}) => {
  const t = useS();
  const p = lerp(t, s, s + 0.5, 0, 1, back);
  return <Img src={staticFile('pw/gran.png')} style={{position: 'absolute', left: 60, top: 560, width: 960, transformOrigin: '50% 90%', transform: `translate(${boil(t, 61, 1.5)}px,${(1 - p) * 1400}px) rotate(${Math.sin(t * 2.6) * 1.6 + boil(t, 63, 0.3)}deg)`, filter: 'drop-shadow(0 22px 20px #0a1c1a99)'}} />;
};

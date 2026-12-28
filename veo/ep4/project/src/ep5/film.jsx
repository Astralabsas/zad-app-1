import React from 'react';
import {AbsoluteFill, Img, staticFile, Easing} from 'remotion';
import {useT, lerp, pop, txt, Flash, C, Rosette, Tag, Strip, Stamp, Big, Src, Act, Logo, EmeraldBg, Dust, MediaShot} from '../ep4/kit4';

const Dark = ({children}) => <AbsoluteFill style={{background: C.night}}>{children}</AbsoluteFill>;
const Shot = ({a = 0, b = 99, z0 = 1.04, z1 = 1.14, ...m}) => {
  const t = useT();
  return t >= a && t < b ? <MediaShot dur={Math.min(b, a + 6)} z0={z0} z1={z1} dim={0.16} {...m} /> : null;
};
const Paper = ({children}) => (
  <AbsoluteFill style={{background: 'radial-gradient(circle at 50% 38%,#efe2c4,#dcc9a3 70%,#bfa878)'}}>
    <AbsoluteFill style={{opacity: 0.35, backgroundImage: 'repeating-linear-gradient(0deg,#a98d5a22 0 2px,#0000 2px 9px),repeating-linear-gradient(90deg,#a98d5a1c 0 2px,#0000 2px 11px)'}} />
    {children}
    <AbsoluteFill style={{background: 'linear-gradient(#1d140800 69%,#1d1408d9 76%,#1d1408f2)'}} />
  </AbsoluteFill>
);

// صورة مقصوصة ومتعلقة بدبوس: x0/y0 مكان الوش في الصورة الأصلية (نسبة)، وk التكبير
const Pic = ({file, x, y, w = 400, h = 480, rot = 0, s = 0, px = 50, py = 40, k = 1, label, red}) => {
  const t = useT();
  if (t < s) return null;
  const p = lerp(t, s, s + 0.26, 0, 1, Easing.out(Easing.cubic));
  return (
    <div style={{position: 'absolute', left: x - w / 2, top: y - h / 2, width: w, background: '#fffdf6', padding: '18px 18px 14px', boxSizing: 'border-box', boxShadow: '0 22px 44px #0009', opacity: p, transform: `rotate(${rot + (1 - p) * 9 + Math.sin(t * 1.6 + x) * 0.5}deg) scale(${1.35 - 0.35 * p})`, transformOrigin: '50% 0'}}>
      <div style={{width: '100%', height: h - 100, overflow: 'hidden'}}>
        <Img src={staticFile('ph/' + file)} style={{width: '100%', height: '100%', objectFit: 'cover', objectPosition: `${px}% ${py}%`, transform: `scale(${k})`, transformOrigin: `${px}% ${py}%`}} />
      </div>
      <div style={{...txt(46, 900, red ? C.red : C.ink), lineHeight: 1.45}}>{label}</div>
      <div style={{position: 'absolute', left: w / 2 - 19, top: -16, width: 38, height: 38, borderRadius: 99, background: 'radial-gradient(circle at 35% 30%,#ff9a8f,#c9241f 55%,#7a120e)', boxShadow: '0 8px 10px #0007'}} />
    </div>
  );
};

// اللوحة: السهم بيوصف مين عليه، ولما الجدة تتكلم بيقلب
const Board = ({s = 0, flip = 99}) => {
  const t = useT();
  const d = lerp(t, s + 0.45, s + 0.9, 0, 1);
  const f = lerp(t, flip, flip + 0.45, 0, 1, Easing.bezier(0.5, 0, 0.2, 1.25));
  const late = f > 0.5;
  return (
    <Paper>
      <Pic file="e4_next_ep5.jpg" px={24} py={42} k={2.5} x={292} y={640} rot={-4} s={s} label="أبو فهد" red={late} />
      <Pic file="e4_next_ep5.jpg" px={78} py={42} k={2.5} x={788} y={640} rot={4} s={s + 0.2} label="الجار" red={!late} />
      <svg width="1080" height="1920" style={{position: 'absolute'}}>
        <g transform={`translate(540 1010) scale(${1 - 2 * f} 1)`} opacity={d ? 1 : 0}>
          <path d="M 270 -60 C 200 60 -120 90 -232 -22" fill="none" stroke={C.red} strokeWidth="17" strokeLinecap="round" pathLength="1" strokeDasharray="1 1" strokeDashoffset={1 - d} />
          {d > 0.95 ? <path d="M -176 -46 L -246 -36 L -230 36" fill="none" stroke={C.red} strokeWidth="17" strokeLinecap="round" strokeLinejoin="round" /> : null}
        </g>
      </svg>
      <div style={{position: 'absolute', top: 1060, left: 0, width: 1080, opacity: d, ...txt(104, 900, C.red)}}>{late ? 'أبو فهد' : 'الجار'} عليه 500!</div>
    </Paper>
  );
};

export const Hook = ({at}) => {
  const t = useT();
  const b = at('ماكل') - 0.05;
  return (
    <Dark>
      {t < b ? (
        <>
          <Shot file="e4_next_ep5.jpg" z0={1.95} z1={2.2} x0={0.42} x1={0.46} y0={0.12} y1={0.13} shake={9} />
          <Big y={250} s={-1} size={190} color={C.lime}>500 ريال!</Big>
          <Strip y={1130} s={-0.1} size={78} lines={[['زعلان من جاره', {t: ' أسبوعين', c: C.red}]]} />
          <Act />
        </>
      ) : (
        <>
          <Board s={b} />
          <Stamp text="مين عليه لمين؟" y={330} s={at('مين')} size={96} rot={-5} />
        </>
      )}
    </Dark>
  );
};

export const Who = ({at}) => {
  const q = at('قال');
  const t = useT();
  return (
    <Dark>
      <Shot file="e4_next_ep5.jpg" b={q - 0.05} z0={1.02} z1={1.18} y0={0.02} y1={-0.05} />
      <Shot file="e4_next_ep5.jpg" a={q - 0.05} z0={1.9} z1={2.15} x0={-0.4} x1={-0.44} y0={0.12} y1={0.13} />
      <Strip y={230} s={0.1} out={q - 0.05} size={80} lines={[['الجار جاه', {t: ' لين عنده!', c: C.red}]]} />
      {t >= q ? <Tag text="«بغيت أسألك عن الـ500...»" y={1200} s={at('بغيت')} size={64} /> : null}
      <Act />
    </Dark>
  );
};

export const Twist = ({at}) => {
  const t = useT();
  const you = at('أنت') - 0.05;
  return (
    <Dark>
      {t < you ? (
        <>
          <Shot file="e3_gran.mp4" isVideo z0={1.03} z1={1.2} />
          <Big y={1010} s={at('يا')} size={136}>يا وليدي...</Big>
          <Act />
        </>
      ) : (
        <>
          <Board s={you - 2} flip={at('متسلّف') - 0.1} />
          <Strip y={230} s={at('متسلّف')} size={78} bg={C.lime} lines={[['أنت اللي', {t: ' متسلّف منه!', c: C.red}]]} />
        </>
      )}
    </Dark>
  );
};

// ٥٥ من كل ١٠٠: شخص لكل واحد
export const Waste = ({at, d}) => {
  const t = useT();
  const n = at('أكثر');
  const ask = at('البنك');
  const fam = at('وأغلبهم') - 0.05;
  const on = Math.round(lerp(t, n, n + 1.3, 0, 55));
  return (
    <Paper>
      {t < fam ? (
        <>
          <Strip y={190} s={0.05} size={76} bg={C.mintSoft} lines={[['ومو أبو فهد لحاله...']]} />
          <div style={{position: 'absolute', top: 360, width: 1080, ...txt(230, 900, C.red), lineHeight: 1.1, opacity: lerp(t, n - 0.1, n + 0.1, 0, 1), direction: 'ltr'}}>{on}</div>
          <div style={{position: 'absolute', top: 610, width: 1080, ...txt(56, 900), whiteSpace: 'nowrap', opacity: lerp(t, n - 0.1, n + 0.1, 0, 1)}}>من كل 100 بالغ تسلّفوا في سنة</div>
          {t < ask ? <Pic file="e4_next_ep5.jpg" px={24} py={42} k={2.5} x={540} y={760} rot={-4} s={0.05} w={560} h={680} label="أبو فهد" red /> : null}
          <svg width="1080" height="1920" style={{position: 'absolute'}}>
            {Array.from({length: 100}, (_, i) => {
              const x = 902 - (i % 20) * 38;
              const y = 778 + Math.floor(i / 20) * 96;
              const p = lerp(t, ask + i * 0.008, ask + 0.2 + i * 0.008, 0, 1);
              return (
                <g key={i} transform={`translate(${x} ${y})`} opacity={p} fill={i < on ? C.red : '#8f7c55'}>
                  <circle r="11" cy="-16" />
                  <path d="M -14 34 v -22 a 14 14 0 0 1 28 0 v 22 z" />
                </g>
              );
            })}
          </svg>
        </>
      ) : (
        <>
          <Strip y={190} s={fam} size={66} bg={C.lime} lines={[['أغلبهم من', {t: ' الأهل والأصحاب', c: C.red}]]} />
          <Pic file="e3_gran.jpg" px={55} py={25} k={1.5} x={300} y={620} rot={-6} s={fam + 0.1} w={420} h={500} label="الأهل" />
          <Pic file="e4_next_ep5.jpg" px={78} py={42} k={2.3} x={770} y={760} rot={5} s={at('والأصحاب') - 0.1} w={420} h={500} label="الأصحاب" />
        </>
      )}
      <Src y={1330}>البنك الدولي، بيانات 2024 · دول عربية متوسطة ومنخفضة الدخل</Src>
    </Paper>
  );
};

export const Reveal = ({at}) => {
  const z = at('زادو');
  return (
    <Dark>
      <Shot file="n_shadow.jpg" b={z - 0.04} z1={1.2} />
      <Shot file="n_open.mp4" isVideo a={z - 0.04} />
      <Flash s={z} />
      <Big y={210} s={z + 0.05} size={235} color={C.lime}>زادو!</Big>
    </Dark>
  );
};

const W = 700;
export const Features = ({at}) => {
  const t = useT();
  const paid = at('سدّدت');
  const p = lerp(t, 0, 0.6, 0, 1, Easing.out(Easing.cubic));
  return (
    <EmeraldBg>
      <Dust seed={5} />
      <AbsoluteFill style={{perspective: 2200}}>
        <div style={{position: 'absolute', left: 540 - W / 2, top: 400 + (1 - p) * 420, width: W, height: 860, opacity: p, borderRadius: 64, overflow: 'hidden', border: '14px solid #071c15', boxShadow: '0 0 0 8px #7ae3b6, 0 60px 120px #000c', transform: `rotateY(${lerp(t, 0, 6, -11, 7)}deg) rotateX(4deg) scale(${lerp(t, 0.4, 4, 0.96, 1.05)})`, background: '#fff'}}>
          <Img src={staticFile('app/debts_500.png')} style={{width: W - 28}} />
          <Img src={staticFile('app/debts_300.png')} style={{position: 'absolute', left: 0, top: 0, width: W - 28, opacity: lerp(t, paid + 0.25, paid + 0.5, 0, 1)}} />
        </div>
      </AbsoluteFill>
      <Strip y={200} s={at('يوم')} out={paid - 0.05} size={82} lines={[['سجّلها يوم تاخذها']]} />
      <Stamp text="سدّد 200" y={270} s={paid} size={92} c={C.em} rot={-5} />
      <Tag text="باقي عليك: 300 ريال" y={1240} s={at('باقي') - 0.4} size={72} bg={C.lime} c={C.ink} />
      <Src>شاشة الديون من تطبيق زاد، والأرقام للتوضيح</Src>
    </EmeraldBg>
  );
};

export const Cta = ({at}) => {
  const t = useT();
  const z = at('زاد') - 0.05;
  const h = at('حمّله');
  const q = at('من');
  return (
    <Dark>
      {t < z ? (
        <>
          <Shot file="dad_happy2.jpg" />
          <Tag text="رجّع السلفة... ورجعت القهوة" y={1210} s={at('ورجعت')} size={62} />
          <Act />
        </>
      ) : (
        <>
          <Shot file="n_end.jpg" a={z} z0={1.01} z1={1.06} />
          <div style={{position: 'absolute', left: 20, top: -190, rotate: `${t * 10}deg`}}><Rosette r={520} n={14} c="#dbe78b38" turn={t * 0.5} /></div>
          <div style={{position: 'absolute', left: 540, top: 270, transform: `translate(-50%,-50%) scale(${pop(t, z)})`, display: 'flex', alignItems: 'center', gap: 22, direction: 'rtl'}}>
            <div style={{width: 210, height: 210, borderRadius: 54, background: C.cream, display: 'grid', placeItems: 'center', boxShadow: '0 22px 54px #0007'}}><Logo w={182} /></div>
            <div style={txt(230, 900, C.cream)}>زاد</div>
          </div>
          {t < h ? <div style={{position: 'absolute', top: 452, width: 1080, ...txt(64, 700, C.lime)}}>تدبير ذكي لبيت هادئ</div> : null}
          <Strip y={465} s={h} out={q} size={78} lines={[['حمّله من Google Play']]} />
          <Strip y={430} s={q} size={72} bg={C.cream} lines={[['من آخر واحد ', {t: 'تسلّفت منه؟', c: C.red}], ['اكتبوها في التعليقات']]} />
        </>
      )}
    </Dark>
  );
};

const Can = ({x, s, tag, c}) => {
  const t = useT();
  return (
    <div style={{position: 'absolute', left: x - 150, top: 560, width: 300, transform: `scale(${pop(t, s)}) rotate(${Math.sin(t * 3 + x) * 1.5}deg)`, transformOrigin: '50% 100%'}}>
      <div style={{height: 400, borderRadius: '50% / 9%', background: 'linear-gradient(90deg,#8d1a14,#e0463a 30%,#ff8d7e 42%,#c9241f 70%,#7a120e)', border: '10px solid #e9e4d6', boxShadow: '0 40px 60px #000a', display: 'grid', placeItems: 'center'}}>
        <div style={{background: C.cream, width: '100%', padding: '26px 0', ...txt(60, 900)}}>صلصة</div>
      </div>
      <div style={{margin: '26px auto 0', background: c, padding: '4px 10px 14px', ...txt(48, 900), whiteSpace: 'nowrap'}}>{tag}</div>
    </div>
  );
};
export const Outro = ({at}) => (
  <EmeraldBg>
    <Dust seed={9} />
    <Strip y={200} s={0.05} size={84} lines={[['الحلقة الجاية']]} />
    <Can x={310} s={at('نفس')} tag="بسعر" c={C.mintSoft} />
    <Can x={770} s={at('نفس') + 0.25} tag="وسعر ثاني!" c={C.redSoft} />
    <Stamp text="بسعرين؟!" y={1270} s={at('بسعرين')} size={98} />
  </EmeraldBg>
);

import React from 'react';
import {AbsoluteFill, Img, staticFile, Easing} from 'remotion';
import {lerp} from '../ep4/kit4';
import {P, useS, Card, Note, World, Bill, Gran, Layer, Cut, font, back, TEX} from './paper';

const Red = ({children}) => <span style={{color: P.red}}>{children}</span>;

export const Hook = ({at}) => {
  const t = useS();
  const u = at('وأنت') - 0.1;
  const n = Math.round(lerp(t, 0.1, 1.5, 220, 322));
  const push = lerp(t, u, u + 0.7, 0, 1);
  const drop = lerp(t, at('شغّلت') - 0.3, at('شغّلت') + 0.2, -900, 0, back);
  return (
    <AbsoluteFill>
      <World night lit={1} k={1.06 + push * 0.24} y={push * 60} />
      {t >= at('شغّلت') - 0.3 ? (
        <Layer y={drop} r={Math.sin(t * 3.2) * 5} o="540px 0px" seed={12}>
          <g transform="translate(790 0)">
            <path d="M 0 -900 V 600" stroke="#fffb" strokeWidth="5" />
            <Cut d="M -34 600 H 34 V 670 H -34 Z" c={P.clayD} />
            <Cut d="M -34 670 Q -100 720 -100 790 A 100 100 0 0 0 100 790 Q 100 720 34 670 Z" c="#8fa3a3" />
            <path d="M -30 720 L -14 780 L 0 740 L 14 780 L 30 720" fill="none" stroke="#33484a" strokeWidth="6" />
          </g>
        </Layer>
      ) : null}
      <Bill x={540} y={660} w={560} h={lerp(t, 0, 1.6, 400, 700)} s={-1} out={u} title="فاتورة الكهرباء" sub="يناير 2027" amount={n} color={n > 270 ? P.red : P.ink} numSize={190} rot={-2} />
      <Card y={330} s={-1} out={u} size={112} bg={P.lime} seed={3} rot={-2}>فاتورة يناير</Card>
      <Card y={510} s={at('أغلى') - 0.1} out={u} size={128} bg={P.red} color={P.white} seed={4} rot={3}>أغلى!</Card>
      <Card y={300} s={u + 0.1} size={92} bg={P.cream} seed={5} rot={-1.5}>وأنت ما شغّلت</Card>
      <Card y={470} s={at('لمبة') - 0.1} size={112} bg={P.sun} seed={6} rot={2}>لمبة زيادة!</Card>
    </AbsoluteFill>
  );
};

const Meter = ({t}) => {
  const v = String(Math.round(lerp(t, 0.1, 1.7, 0, 1000) / 5) * 5).padStart(4, '0');
  return (
    <Card y={860} s={-1} out={2.45} w={620} h={620} bg="#cfd8cf" seed={8} pad="0" rot={1.5}>
      <div style={{...font(46), marginTop: 26}}>عدّاد الكهرباء</div>
      <div style={{display: 'flex', direction: 'ltr', justifyContent: 'center', gap: 12, marginTop: 18}}>
        {v.split('').map((c, i) => <div key={i} style={{width: 112, height: 160, background: `${TEX},${P.ink}`, backgroundColor: P.ink, backgroundBlendMode: 'multiply', ...font(120, P.white), lineHeight: '150px'}}>{c}</div>)}
      </div>
      <div style={{...font(48, P.em), marginTop: 10}}>كيلوواط</div>
      <svg width="420" height="190" viewBox="-210 -95 420 190">
        <ellipse rx="190" ry="60" fill="#8f9f96" stroke="#fff" strokeWidth="6" />
        {[0, 1, 2, 3, 4, 5].map((i) => { const a = t * 5 + (i * Math.PI) / 3; return <path key={i} d={`M 0 0 L ${Math.cos(a) * 180} ${Math.sin(a) * 55} L ${Math.cos(a + 0.35) * 180} ${Math.sin(a + 0.35) * 55} Z`} fill={i ? '#6f8077' : P.red} />; })}
      </svg>
    </Card>
  );
};

export const Same = ({at}) => {
  const t = useS();
  const a = at('كانت');
  const b = at('وصارت');
  return (
    <AbsoluteFill>
      <World k={1.15} y={60} lit={0} />
      <Card y={310} s={0} size={68} bg={P.lime} seed={3} rot={-2}>بيت يصرف <Red>1000</Red> كيلوواط</Card>
      <Meter t={t} />
      <Bill x={800} y={520} h={lerp(t, a, a + 0.9, 330, 480)} s={a - 0.1} title="قبل" sub="ديسمبر" amount="220" rot={2} seed={21} />
      <Bill x={290} y={520} h={lerp(t, b, b + 1.5, 330, 705)} s={b - 0.1} title="من يناير" sub="نفس الاستهلاك" amount={Math.round(lerp(t, b, b + 1.3, 220, 322))} color={P.red} rot={-2} seed={22} />
      <Card x={790} y={1140} s={at('وعشرين!', 1)} size={62} bg={P.red} color={P.white} rot={-5} seed={9}><bdi dir="ltr">+100</bdi> ريال تقريباً</Card>
      {t >= a ? <Note>مثال شامل الضريبة، وقاطع البيت أقل من 100 أمبير</Note> : null}
    </AbsoluteFill>
  );
};

export const Why = ({at}) => {
  const t = useS();
  const f = at('واحد');
  const r = at('ورسم');
  const q = lerp(t, f - 0.15, f + 0.2, 0, 1);
  const now = q >= 0.5;
  return (
    <AbsoluteFill>
      <World house={false} k={1.1} y={40} />
      <Card y={290} s={-0.05} out={at('سعر') - 0.1} size={104} bg={P.lime} seed={3} rot={-2}>وش اللي تغيّر؟</Card>
      <Card y={520} s={at('شيئين') - 0.1} out={at('سعر') - 0.1} size={150} bg={P.red} color={P.white} seed={4} rot={3}>شيئين</Card>
      <Card x={540} y={470} w={800} h={370} s={at('سعر') - 0.15} seed={14} thread={700} pad="8px 0">
        <div style={font(58)}>1. سعر الكيلوواط</div>
        <div style={{display: 'flex', direction: 'rtl', justifyContent: 'center', alignItems: 'center', gap: 34}}>
          <div style={{...font(now ? 110 : 200, now ? '#7d8a80' : P.ink), textDecoration: now ? `line-through 10px ${P.red}` : 'none', lineHeight: 1.2}}>18</div>
          {now ? <div style={{...font(230, P.red), lineHeight: 1.15, transform: `scaleY(${Math.abs(2 * q - 1)})`}}>21</div> : null}
          <div style={font(62)}>هللة</div>
        </div>
      </Card>
      <Card x={540} y={960} w={800} h={410} s={r - 0.1} seed={15} thread={105} bg={P.lime} pad="8px 0">
        <div style={font(58)}>2. رسم ثابت كل شهر</div>
        <div style={{...font(170, P.red), lineHeight: 1.2, opacity: t >= at('يبدأ') - 0.1 ? 1 : 0}}><span style={{fontSize: 70, color: P.ink}}>من </span>70<span style={{fontSize: 70}}> ريال</span></div>
        <div style={{...font(38, P.ink, 700), opacity: t >= at('سبعين') ? 1 : 0}}>70 · 80 · 90 · 100 حسب قاطع البيت</div>
      </Card>
      <Note>التعرفة السكنية من 1 يناير 2027، حتى 6000 كيلوواط، قبل الضريبة</Note>
    </AbsoluteFill>
  );
};

const Rays = ({a, b}) => {
  const t = useS();
  return <Layer seed={70} sh={10}><g transform={`translate(540 860) rotate(${t * 14})`}>{Array.from({length: 12}, (_, i) => <g key={i} transform={`rotate(${i * 30})`}><Cut d="M -50 -200 L -150 -1300 L 150 -1300 L 50 -200 Z" c={i % 2 ? a : b} w={0} /></g>)}</g></Layer>;
};
export const Calc = ({at}) => {
  const row = (y, s, bg, seed, rot, x) => <Card y={y} s={s} w={860} bg={bg} seed={seed} rot={rot} size={84} from={[seed % 2 ? 900 : -900, 0]}>{x}</Card>;
  return (
    <AbsoluteFill style={{background: `${TEX},${P.em}`, backgroundColor: P.em, backgroundBlendMode: 'multiply', backgroundSize: '900px'}}>
      <Rays a="#0f5636" b="#1d7a50" />
      <Card y={300} s={-0.05} size={100} bg={P.sun} seed={3} rot={-2}>احسبها بنفسك</Card>
      {row(530, at('استهلاكك،') - 0.1, P.white, 31, 1, <>استهلاكك × <Red>0.21</Red></>)}
      {row(715, at('زائد') - 0.1, P.cream, 32, -1, <>+ <Red>70</Red> ريال ثابتة</>)}
      {row(900, at('وفوقها') - 0.1, P.white, 33, 1.2, <>× <Red>1.15</Red> الضريبة</>)}
      <Card y={1140} s={at('الضريبة') + 0.25} size={72} bg={P.lime} seed={34} rot={-1.5}>مثال: 1000 كيلوواط<div style={font(104, P.red)}>= 322 ريال</div></Card>
      <Note>للاستهلاك حتى 6000 كيلوواط. الرسم 70 لقاطع أقل من 100 أمبير</Note>
    </AbsoluteFill>
  );
};

export const Granny = ({at}) => {
  const b = at('المشكلة', 1) - 0.1;
  return (
    <AbsoluteFill>
      <World night lit={6} k={1.1} y={-40} house={false} />
      <Gran s={-0.1} />
      <Card y={290} s={at('المشكلة') - 0.1} out={b} size={70} seed={3} rot={-1.5}>المشكلة مو في الفاتورة</Card>
      <Card y={270} s={b} size={78} seed={4} rot={1.5}>المشكلة إنك</Card>
      <Card y={430} s={at('حسبت') - 0.3} size={90} bg={P.red} color={P.white} seed={6} rot={-2}>ما حسبت حسابها!</Card>
      <Note y={545}>مشهد تمثيلي</Note>
    </AbsoluteFill>
  );
};

export const Zad = ({at}) => {
  const t = useS();
  const go = lerp(t, 0.05, 0.75, 0, 1, Easing.in(Easing.quad));
  const ring = lerp(t, at('وتدخل'), at('وتدخل') + 0.5, 0, 1);
  return (
    <AbsoluteFill style={{background: `${TEX},${P.mint}`, backgroundColor: P.mint, backgroundBlendMode: 'multiply', backgroundSize: '900px'}}>
      <Rays a="#8fcfab" b="#c6ead2" />
      <Card y={905} s={-1} w={640} h={940} seed={51} bg={P.ink} pad="22px" rot={-1.5} style={{borderRadius: 60, clipPath: 'none'}}>
        <div style={{width: '100%', height: '100%', borderRadius: 42, overflow: 'hidden', position: 'relative', background: '#fff'}}>
          <Img src={staticFile('app/bills.png')} style={{position: 'absolute', left: 0, top: SHOT.top, width: 596}} />
          <svg width="596" height="896" style={{position: 'absolute', left: 0, top: 0}}><ellipse cx="298" cy={SHOT.row} rx="286" ry="112" fill="none" stroke={P.red} strokeWidth="10" pathLength="1" strokeDasharray="1 1" strokeDashoffset={1 - ring} strokeLinecap="round" /></svg>
        </div>
      </Card>
      <Card y={300} s={-1} size={100} bg={P.lime} seed={3} rot={-2}>سجّلها في زاد</Card>
      {go < 1 ? <div style={{position: 'absolute', inset: 0, transformOrigin: `540px ${470 + SHOT.row}px`, transform: `translateY(${-(1 - go) * 80}px) scale(${1 - go * 0.85}) rotate(${go * 25}deg)`}}><Bill x={540} y={560} w={500} h={600} s={-1} title="فاتورة الكهرباء" sub="يناير 2027" amount="322" color={P.red} seed={23} /></div> : null}
    </AbsoluteFill>
  );
};
// مكان صف فاتورة الكهرباء في صورة الشاشة الحقيقية (عرضها هنا ٥٩٦)
const SHOT = {top: -430, row: 627};

export const Cta = ({at}) => {
  const t = useS();
  return (
    <AbsoluteFill>
      <World night lit={Math.min(6, Math.floor(t * 5))} k={1.2 - lerp(t, 0, 3, 0, 0.12)} y={40} />
      <Card y={300} s={at('كم') - 0.15} size={100} bg={P.lime} seed={3} rot={-2}>كم كانت آخر</Card>
      <Card y={470} s={at('فاتورة') - 0.15} size={116} bg={P.red} color={P.white} seed={4} rot={2}>فاتورة عندكم؟</Card>
      <Card y={650} s={at('عندكم') + 0.2} size={62} seed={5} rot={-1} from={[0, 300]}>
        <span style={{display: 'inline-flex', alignItems: 'center', gap: 16}}><Img src={staticFile('i/logo.svg')} style={{width: 74}} />زاد على Google Play</span>
      </Card>
    </AbsoluteFill>
  );
};

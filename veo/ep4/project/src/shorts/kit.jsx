// مشاهد مشتركة لفيديوهات عالم الورق القصيرة
import React from 'react';
import {AbsoluteFill, Img, staticFile, Easing} from 'remotion';
import {lerp} from '../ep4/kit4';
import {P, useS, Card, Note, World, Gran, Layer, Cut, TEX, font, rnd, back} from '../bill/paper';

export const Bg = ({c, children}) => <AbsoluteFill style={{background: `${TEX},${c}`, backgroundColor: c, backgroundBlendMode: 'multiply', backgroundSize: '900px'}}>{children}</AbsoluteFill>;
export const Rays = ({a, b, y = 860}) => {
  const t = useS();
  return <Layer seed={70} sh={10}><g transform={`translate(540 ${y}) rotate(${t * 14})`}>{Array.from({length: 12}, (_, i) => <g key={i} transform={`rotate(${i * 30})`}><Cut d="M -50 -200 L -150 -1300 L 150 -1300 L 50 -200 Z" c={i % 2 ? a : b} w={0} /></g>)}</g></Layer>;
};
// بطاقات فوق بعض: [كلام، ميعاد، مقاس، لون الورق، لون الكلام]
export const Titles = ({rows, y = 300, gap = 170}) => rows.map(([x, s, size, bg = P.cream, color = P.ink], i) => <Card key={i} y={y + i * gap} s={s} size={size} bg={bg} color={color} seed={3 + i} rot={i % 2 ? 2 : -2}>{x}</Card>);
export const Granny = ({rows}) => <AbsoluteFill><World night k={1.1} y={-40} house={false} /><Gran s={-0.1} /><Titles rows={rows} y={270} gap={155} /><Note y={545}>مشهد تمثيلي</Note></AbsoluteFill>;
// موبايل ورق جواه صورة شاشة حقيقية. top مكان الصورة، row وry الدايرة الحمرا
export const Phone = ({img, title, top, row, ry = 70, ring}) => {
  const t = useS();
  const up = lerp(t, 0, 0.5, 1100, 0, back);
  return (
    <Bg c={P.mint}>
      <Rays a="#8fcfab" b="#c6ead2" />
      <div style={{position: 'absolute', inset: 0, transform: `translateY(${up}px)`}}>
        <Card y={905} s={-1} w={640} h={940} seed={51} bg={P.ink} pad="22px" rot={-1.5} style={{borderRadius: 60, clipPath: 'none'}}>
          <div style={{width: '100%', height: '100%', borderRadius: 42, overflow: 'hidden', position: 'relative', background: '#fff'}}>
            <Img src={staticFile(`app/${img}.png`)} style={{position: 'absolute', left: 0, top, width: 596}} />
            <svg width="596" height="896" style={{position: 'absolute', left: 0, top: 0}}><ellipse cx="298" cy={row} rx="286" ry={ry} fill="none" stroke={P.red} strokeWidth="10" pathLength="1" strokeDasharray="1 1" strokeDashoffset={1 - lerp(t, ring, ring + 0.5, 0, 1)} strokeLinecap="round" /></svg>
          </div>
        </Card>
      </div>
      <Card y={300} s={-1} size={88} bg={P.lime} seed={3} rot={-2}>{title}</Card>
    </Bg>
  );
};
export const Store = ({y, s}) => (
  <Card y={y} s={s} size={62} seed={5} rot={-1} from={[0, 300]}>
    <span style={{display: 'inline-flex', alignItems: 'center', gap: 16}}><Img src={staticFile('i/logo.svg')} style={{width: 74}} />زاد على Google Play</span>
  </Card>
);
// ورقة فلوس بجناحين
export const Bank = ({x, y, k = 1, r = 0, wing = 0, c = '#6fae86'}) => (
  <g transform={`translate(${x} ${y}) rotate(${r}) scale(${k})`}>
    {wing ? [-1, 1].map((q) => <g key={q} transform={`translate(${q * 95} -10) scale(${q} ${Math.cos(wing) * 0.9})`}><Cut d="M 0 0 Q 40 -90 130 -84 Q 112 -52 122 -32 Q 92 -26 88 -4 Q 50 -4 0 26 Z" c={P.white} w={3} /></g>) : null}
    <Cut d="M -110 -52 L 108 -56 L 112 50 L -106 55 Z" c={c} />
    <circle r="32" fill="#fff8" /><path d="M -84 -30 H -56 M 56 30 H 84" stroke="#fff9" strokeWidth="8" /><text y="13" textAnchor="middle" fontFamily="Alex" fontWeight="900" fontSize="36" fill={P.ink}>500</text>
  </g>
);
export {P, useS, Card, Note, World, Layer, Cut, font, rnd, back, lerp, Easing};

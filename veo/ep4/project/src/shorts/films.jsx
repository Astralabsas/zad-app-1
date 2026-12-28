import React from 'react';
import {AbsoluteFill, Img, staticFile} from 'remotion';
import {Bill} from '../bill/paper';
import {Bg, Rays, Titles, Granny, Phone, Store, Bank, P, useS, Card, Note, World, Layer, Cut, font, rnd, back, lerp, Easing} from './kit';

/* ---------- وش أطبخ اليوم؟ ---------- */
const Kitchen = ({open = 0, children}) => {
  const t = useS();
  const hop = Math.abs(Math.sin(t * 9)) * 16;
  return (
    <Bg c="#f3dcb4">
      <Layer seed={11} sh={2}>{Array.from({length: 35}, (_, i) => <Cut key={i} d={`M ${(i % 5) * 216 + 8} ${Math.floor(i / 5) * 200 + 8} h 200 v 184 h -200 Z`} c={(i + Math.floor(i / 5)) % 2 ? '#f7e6c6' : '#ecd0a0'} w={0} />)}</Layer>
      <Layer seed={12} sh={20}><Cut d="M -60 1330 L 1140 1318 V 2000 H -60 Z" c={P.em} /><Cut d="M -60 1290 L 1140 1282 V 1345 L -60 1352 Z" c={P.clay} /></Layer>
      <Layer seed={13} sh={6}>{[0, 1, 2].map((i) => { const u = (t * 0.5 + i / 3) % 1; return <g key={i} opacity={1 - u}><Cut d={`M ${420 + i * 110} ${800 - u * 260} q 34 -50 0 -100 q -34 -50 0 -100 h 34 q -34 50 0 100 q 34 50 0 100 Z`} c={P.white} w={2} /></g>; })}</Layer>
      {children}
      <Layer seed={14} sh={22}>
        <Cut d="M 200 960 H 120 V 1020 H 200 Z M 880 960 H 960 V 1020 H 880 Z" c={P.clayD} />
        <Cut d="M 200 890 H 880 V 1200 Q 880 1286 790 1286 H 290 Q 200 1286 200 1200 Z" c={P.red} />
        <path d="M 250 940 H 470" stroke="#fff7" strokeWidth="18" strokeLinecap="round" />
        <g transform={`translate(${open * 400} ${-hop - open * 60}) rotate(${open * 38 + Math.sin(t * 9) * 2} 540 860)`}><Cut d="M 176 892 Q 190 800 540 796 Q 890 800 904 892 Z" c="#a8231b" /><Cut d="M 496 796 Q 498 746 540 746 Q 582 746 584 796 Z" c={P.sun} /></g>
      </Layer>
    </Bg>
  );
};
export const S2 = {
  hook: ({at}) => <Kitchen><Titles rows={[['وش أطبخ', -1, 128, P.lime], ['اليوم؟', at('اليوم') - 0.25, 140, P.red, P.white]]} gap={190} /></Kitchen>,
  answers: ({at}) => {
    const t = useS();
    const c = at('تسوي');
    const no = at('مو') - 0.1;
    const rise = lerp(t, c, c + 0.5, 0, 1, back);
    return (
      <Kitchen open={rise}>
        <Card x={690} y={300} s={0} out={c} size={76} seed={3} rot={-2}>أبو فهد: أي شي</Card>
        <Card x={390} y={490} s={at('فهد', 1) - 0.1} out={c} size={76} bg={P.lime} seed={4} rot={2}>فهد: أي شي</Card>
        {t >= c ? <div style={{position: 'absolute', inset: 0, transform: `translateY(${(1 - rise) * 420}px)`}}><Card y={690} s={-1} size={130} bg={P.sun} seed={9} rot={-3}>«أي شي»</Card></div> : null}
        <Card y={370} s={no} size={170} bg={P.red} color={P.white} seed={6} rot={3}>مو هذا!</Card>
      </Kitchen>
    );
  },
  gran: ({at}) => <Granny rows={[['اللي يقول «أي شي»', at('اللي') - 0.1, 76], ['ياكل أي شي!', at('ياكل') - 0.1, 112, P.red, P.white]]} />,
  zad: ({at}) => <Phone img="recipes" title="طبخة من اللي عندك" top={-185} row={376} ry={62} ring={at('طبخة')} />,
  cta: ({at}) => <Kitchen><Titles rows={[['مين عندكم يقول', -0.05, 86, P.lime], ['«أي شي»؟', at('أي') - 0.3, 136, P.red, P.white]]} gap={185} /><Store y={680} s={at('شي') + 0.2} /></Kitchen>,
};

/* ---------- أول ساعة بعد الراتب ---------- */
const Fly = ({away}) => {
  const t = useS();
  return <Layer seed={31} sh={12}>{Array.from({length: 11}, (_, i) => { const u = t * (0.5 + rnd(i) * 0.4) + rnd(i + 20); const v = away ? u % 1 : 1 - (u % 1); return <Bank key={i} x={90 + ((i * 397) % 900) + Math.sin(t * 3 + i) * 40} y={1500 - v * 1700} k={0.75 + rnd(i + 5) * 0.4} r={Math.sin(t * 2 + i) * 18} wing={t * 16 + i} />; })}</Layer>;
};
const DONE = [['الإيجار', 'الإيجار', 'وصلت', 0], ['القسط', 'القسط', 'وصلت', 1], ['الاشتراكات', 'الاشتراكات', 'وصلنا', 0]];
export const S3 = {
  hook: ({at}) => <AbsoluteFill><World k={1.1} y={60} lit={0} /><Fly away /><Titles rows={[['أول ساعة', -1, 128, P.lime], ['بعد الراتب!', at('بعد') - 0.3, 128, P.red, P.white]]} gap={185} /></AbsoluteFill>,
  count: ({at}) => {
    const t = useS();
    const marks = DONE.map(([, , w, n]) => at(w, n));
    const left = 12 - marks.reduce((q, m, i) => q + (t >= m ? [6, 3, 2][i] : 0), 0);
    return (
      <Bg c="#cfe6da">
        <Layer seed={33} sh={14}><Cut d="M -60 1290 L 1140 1280 V 2000 H -60 Z" c={P.clay} />{Array.from({length: left}, (_, i) => <Bank key={i} x={540 + (rnd(i) - 0.5) * 34} y={1262 - i * 22} k={1.5} r={(rnd(i + 3) - 0.5) * 7} c={i % 2 ? '#6fae86' : '#86c09a'} />)}</Layer>
        {DONE.map(([x, w, , ], i) => (
          <React.Fragment key={x}>
            <Card x={540} y={290 + i * 195} w={860} s={at(w) - 0.1} seed={41 + i} size={84} rot={i % 2 ? 1.2 : -1.2} from={[i % 2 ? 900 : -900, 0]} style={{textAlign: 'right'}}>{x}</Card>
            <Card x={270} y={290 + i * 195} s={marks[i] - 0.05} seed={51 + i} size={64} bg={P.red} color={P.white} rot={-8}>وصلت!</Card>
          </React.Fragment>
        ))}
      </Bg>
    );
  },
  gran: ({at}) => <Granny rows={[['راتبك ضيف مستعجل', at('راتبك') - 0.1, 78], ['سلّم ومشى!', at('سلّم') - 0.1, 116, P.red, P.white]]} />,
  zad: ({at}) => <Phone img="bills" title="التزامات الشهر" top={-430} row={627} ry={112} ring={at('التزامات')} />,
  cta: ({at}) => {
    const t = useS();
    return <AbsoluteFill><World night lit={2} k={1.12} y={50} /><Layer seed={35} r={Math.sin(t * 3) * 3} o="540px 0px"><path d="M 540 -50 V 900" stroke="#fff9" strokeWidth="4" /><Bank x={540} y={930} k={1.6} r={Math.sin(t * 3) * 8} /></Layer><Titles rows={[['كم يوم يعيش', -0.05, 108, P.lime], ['الراتب عندكم؟', at('الراتب') - 0.25, 108, P.red, P.white]]} gap={170} /><Store y={655} s={1.5} /></AbsoluteFill>;
  },
};

/* ---------- علبة وحدة وسعرين ---------- */
const Can = ({x, y, k = 1, r = 0}) => (
  <g transform={`translate(${x} ${y}) rotate(${r}) scale(${k})`}>
    <Cut d="M -130 -200 Q 0 -236 130 -200 V 200 Q 0 236 -130 200 Z" c={P.red} /><Cut d="M -130 -200 Q 0 -240 130 -200 Q 0 -164 -130 -200 Z" c="#dfe3dc" /><Cut d="M -130 -90 Q 0 -56 130 -90 V 90 Q 0 124 -130 90 Z" c={P.cream} w={2} />
    <text y="34" textAnchor="middle" fontFamily="Alex" fontWeight="900" fontSize="62" fill={P.ink}>صلصة</text>
  </g>
);
const Shelf = ({children}) => <Bg c="#bfe0d2"><Layer seed={15} sh={16}><Cut d="M -60 1160 L 1140 1152 V 1215 L -60 1222 Z" c={P.clay} /><Cut d="M -60 1222 L 1140 1215 V 2000 H -60 Z" c="#8a5a3a" /></Layer>{children}</Bg>;
const Basket = ({x, y, k = 1, seed}) => (
  <g transform={`translate(${x} ${y}) scale(${k})`}>
    <Cut d="M -120 -60 V -190 H -40 V -60 Z" c={P.sun} /><Cut d="M -30 -60 L -20 -230 H 30 L 40 -60 Z" c={P.white} /><Cut d="M 50 -60 V -170 H 130 V -60 Z" c={P.red} />
    <Cut d="M -180 -70 H 180 L 140 110 H -140 Z" c={seed ? P.clay : P.em} /><path d="M -150 -20 H 150 M -146 30 H 146 M -80 -66 L -60 106 M 0 -66 V 106 M 80 -66 L 60 106" stroke="#fff5" strokeWidth="8" />
  </g>
);
const SRC = <Note>المصدر: أرقام، مقارنة أسعار بين المتاجر، فبراير إلى مارس 2026</Note>;
export const S1 = {
  hook: ({at}) => {
    const t = useS();
    const a = at('دفع');
    const b = at('أرخص');
    return (
      <Shelf>
        <Layer seed={16} sh={20}><Can x={770} y={930} r={Math.sin(t * 5) * 2} /><Can x={310} y={930} r={Math.sin(t * 5 + 2) * 2} /></Layer>
        <Titles rows={[['علبة وحدة', -1, 124, P.lime], ['وسعرين!', at('وسعرين') - 0.15, 140, P.red, P.white]]} gap={185} />
        <Card x={770} y={1240} s={a} size={64} bg={P.red} color={P.white} seed={8} rot={-4}>أبو فهد: غالي</Card>
        <Card x={290} y={1240} s={b - 0.6} size={64} bg={P.lime} seed={9} rot={4}>جاره: أرخص</Card>
      </Shelf>
    );
  },
  stat: ({at}) => {
    const t = useS();
    const a = at('أربعمية') - 0.2;
    const b = at('خمسمية') - 0.2;
    return (
      <Shelf>
        <Layer seed={17} sh={18}><Basket x={790} y={1060} /><Basket x={290} y={1060} seed={1} /></Layer>
        <Card y={300} s={0} size={88} bg={P.lime} seed={3} rot={-2}>نفس سلة الأكل</Card>
        <Bill x={790} y={430} w={400} h={lerp(t, a, a + 0.6, 330, 400)} s={at('الأرخص') - 0.1} title="الأرخص" sub="مجموع السلة" amount={Math.round(lerp(t, a, a + 0.9, 400, 471))} seed={21} rot={2} numSize={120} />
        <Bill x={290} y={430} w={400} h={lerp(t, b, b + 0.8, 330, 470)} s={at('والأغلى') - 0.1} title="الأغلى" sub="مجموع السلة" amount={Math.round(lerp(t, b, b + 1, 471, 564))} color={P.red} seed={22} rot={-2} numSize={120} />
        {SRC}
      </Shelf>
    );
  },
  gap: ({at}) => {
    const t = useS();
    return (
      <Bg c={P.em}>
        <Rays a="#0f5636" b="#1d7a50" y={680} />
        <Card y={300} s={-0.05} size={100} bg={P.sun} seed={3} rot={-2}>الفرق</Card>
        <Card y={650} s={0} size={330} bg={P.cream} color={P.red} seed={7} rot={2} pad="0 50px 20px"><div style={{lineHeight: 1.15}}>{Math.round(lerp(t, 0, 1, 0, 93))}<div style={{...font(100), lineHeight: 1}}>ريال</div></div></Card>
        <Card y={1040} s={at('على') - 0.1} size={96} bg={P.lime} seed={8} rot={-1.5}>على نفس الأكل!</Card>
        {SRC}
      </Bg>
    );
  },
  gran: ({at}) => <Granny rows={[['اللي ما يسأل عن السعر', at('اللي') - 0.1, 70], ['يدفع مرتين!', at('يدفع') - 0.1, 116, P.red, P.white]]} />,
  zad: ({at}) => <Phone img="prices" title="أرخص سعر حولك" top={-640} row={530} ry={74} ring={at('الأرخص') - 0.2} />,
  cta: ({at}) => <Shelf><Layer seed={18} sh={20}><Can x={540} y={930} k={1.1} /></Layer><Titles rows={[['وش أكثر شي سعره', -0.05, 84, P.lime], ['يفرق عندكم؟', at('يفرق') - 0.2, 112, P.red, P.white]]} gap={170} /><Store y={640} s={at('لمحل') + 0.2} /></Shelf>,
};

/* ---------- إيش زاد؟ ---------- */
const Pic = ({n, x, y, s, rot, seed, w = 470, h = 640}) => <Card x={x} y={y} s={s} w={w} h={h} rot={rot} seed={seed} bg={P.white} pad="18px" from={[0, 700]}><Img src={staticFile(`ph/${n}.jpg`)} style={{width: '100%', height: '100%', objectFit: 'cover', objectPosition: '50% 62%', display: 'block'}} /></Card>;
export const S4 = {
  hook: ({at}) => (
    <Bg c={P.sand}>
      <Rays a="#dcb878" b="#f0d8a8" y={960} />
      <Pic n="x_street" x={300} y={830} s={-1} rot={-6} seed={41} />
      <Pic n="x_table" x={770} y={900} s={at('تشوفون') - 0.1} rot={5} seed={42} />
      <Pic n="x_kitchen" x={530} y={960} s={at('زادو') - 0.1} rot={-2} seed={43} />
      <Titles rows={[['زادو في كل مكان...', -1, 88, P.lime], ['بس إيش هو زاد؟', at('إيش') - 0.1, 104, P.red, P.white]]} y={285} gap={165} />
    </Bg>
  ),
  zad: ({at}) => <Phone img="obl_budget" title={useS() < at('ويقول') ? 'تطبيق واحد لبيتك' : 'كم المتاح للصرف؟'} top={0} row={304} ry={62} ring={at('المتاح') - 0.2} />,
  food: ({at}) => <Phone img="recipes" title="طبخة من اللي عندك" top={-185} row={376} ry={62} ring={at('طبخة') - 0.1} />,
  price: ({at}) => <Phone img="prices" title="أسعار من مدينتك" top={-640} row={530} ry={74} ring={at('أسعار') - 0.1} />,
  cta: ({at}) => (
    <Bg c={P.mint}>
      <Rays a="#8fcfab" b="#c6ead2" y={980} />
      <Pic n="x_stairs" x={540} y={1040} s={-1} rot={-2} seed={44} w={560} h={660} />
      <Titles rows={[['لو زادو في بيتك', -0.05, 84, P.lime], ['وش تخليه عليه؟', at('إيش') - 0.1, 108, P.red, P.white]]} y={285} gap={165} />
      <Store y={620} s={at('تخليه')} />
    </Bg>
  ),
};

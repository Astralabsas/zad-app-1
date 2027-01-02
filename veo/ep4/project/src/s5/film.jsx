import React from 'react';
import {Img, staticFile, Easing} from 'remotion';
import {useT, lerp, pop, txt, C, Strip, Stamp, Src, Act, EmeraldBg, Dust} from '../ep4/kit4';
import {Dark, Shot, Cta as CtaFrame} from '../series';

export const Hook = ({at}) => (
  <Dark>
    <Shot file="s5_items.jpg" z0={1.02} z1={1.14} />
    <Strip y={170} s={-1} size={104} lines={[['4 أقساط']]} />
    <Stamp text="كل واحد 99 ريال" y={390} s={at('بتسعة')} size={92} rot={-3} />
    <Strip y={1130} s={at('وين')} size={100} bg={C.cream} lines={[[{t: 'وين المشكلة؟', c: C.red}]]} />
    <Act />
  </Dark>
);

const Price = ({x, y, s, name}) => {
  const t = useT();
  return t < s ? null : (
    <div style={{position: 'absolute', left: x, top: y, width: 400, background: C.cream, padding: '6px 0 20px', boxShadow: '0 20px 40px #0009', transform: `scale(${pop(t, s)}) rotate(${x < 300 ? -2 : 2}deg)`}}>
      <div style={txt(62, 800)}>{name}</div>
      <div style={txt(78, 900, C.red)}>99 ريال</div>
    </div>
  );
};

export const Who = ({at}) => (
  <Dark>
    <Shot file="s5_items.jpg" z0={1.12} z1={1.2} />
    <Strip y={150} s={at('ولا')} out={at('جوال')} size={110} lines={[['ولا شي!']]} />
    <Price x={560} y={860} s={at('جوال')} name="جوال" />
    <Price x={120} y={860} s={at('وسماعة')} name="سماعة" />
    <Price x={560} y={1100} s={at('وعطر')} name="عطر" />
    <Price x={120} y={1100} s={at('وكرسي')} name="كرسي" />
    <Act />
  </Dark>
);

export const Stat = ({at}) => {
  const q = at('ثلاثمية') - 0.05;
  return (
    <Dark>
      <Shot file="e4_payday.jpg" b={q} z0={1.03} z1={1.15} />
      <Shot file="dad_wallet.jpg" a={q} z0={1.02} z1={1.14} />
      <Strip y={930} s={at('ويطلعون')} out={q} size={92} lines={[['كلهم في نفس اليوم!']]} />
      <Stamp text="396 ريال" y={990} s={q} size={150} rot={-5} />
      <Strip y={1150} s={at('قبل')} size={84} bg={C.cream} lines={[['قبل لا يشتري خبز']]} />
      <Act />
    </Dark>
  );
};

export const Gran = ({at}) => (
  <Dark>
    <Shot file="e3_gran.mp4" isVideo z0={1.03} z1={1.15} />
    <Strip y={940} s={at('القسط')} size={92} lines={[['القسط الصغير']]} />
    <Stamp text="ما يجي لحاله!" y={1190} s={at('ما')} size={108} rot={-5} />
    <Act />
  </Dark>
);

// Two real screens: the list of obligations, then what is left to spend
const W = 900;
export const Zad = ({at}) => {
  const t = useT();
  const p = lerp(t, 0, 0.5, 0, 1, Easing.out(Easing.cubic));
  const n = at('وتشوف') - 0.05;
  return (
    <EmeraldBg>
      <Dust seed={5} />
      <div style={{position: 'absolute', left: 540 - W / 2, top: 530 + (1 - p) * 300, width: W, height: 738, opacity: p, borderRadius: 44, overflow: 'hidden', boxShadow: '0 0 0 8px #7ae3b6, 0 50px 100px #000c', transform: `scale(${lerp(t, 0.3, 4, 0.97, 1.03)})`, background: '#f8f5ee'}}>
        <Img src={staticFile(t < n ? 'app/obl_list.png' : 'app/obl_budget.png')} style={{width: W, position: 'absolute', left: 0, top: (-(t < n ? 706 : 330) * W) / 1080}} />
      </div>
      <Strip y={240} s={at('تكتب')} out={n} size={92} lines={[['اكتب التزاماتك']]} />
      <Strip y={240} s={n} size={92} bg={C.cream} lines={[['وشوف كم باقي لك']]} />
      <Src>شاشات من تطبيق زاد، ببيانات مثال</Src>
    </EmeraldBg>
  );
};

export const Cta = ({at}) => (
  <CtaFrame>
    <Strip y={440} s={at('كم')} size={80} bg={C.cream} lines={[['كم قسط عليكم'], [{t: 'الحين؟', c: C.red}]]} />
  </CtaFrame>
);

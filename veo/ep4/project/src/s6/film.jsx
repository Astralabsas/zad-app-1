import React from 'react';
import {Img, staticFile, Easing} from 'remotion';
import {useT, lerp, C, Strip, Stamp, Src, Act, EmeraldBg, Dust} from '../ep4/kit4';
import {Dark, Shot, Cta as CtaFrame} from '../series';

export const Hook = ({at}) => (
  <Dark>
    <Shot file="e6_bags.jpg" z0={1.02} z1={1.12} />
    <Strip y={960} s={-1} size={92} lines={[['باقي شي']]} />
    <Strip y={1110} s={-1} size={92} bg={C.cream} lines={[[{t: 'في البقالة؟', c: C.red}]]} />
    <Act />
  </Dark>
);

// One trip: he leaves the shop, then the phone rings with one more thing
const Trip = (n, item, first) => ({at}) => {
  const ring = at('ورن') - 0.05;
  return (
    <Dark>
      <Shot file="s6_bread.jpg" b={ring} z0={1.03 + n * 0.06} z1={1.12 + n * 0.06} />
      <Shot file="s6_phone.jpg" a={ring} z0={1.02 + n * 0.1} z1={1.12 + n * 0.1} />
      <Strip y={980} s={at(first[0])} out={ring} size={92} lines={[[first[1]]]} />
      <Stamp text={item[1]} y={1080} s={at(item[0])} size={120} rot={-4} />
      <Act />
    </Dark>
  );
};
export const One = Trip(0, ['والحليب', 'والحليب!'], ['بس', 'بس الخبز']);
export const Two = Trip(1, ['والبيض', 'والبيض!'], ['مرة', 'المشوار الثاني']);

export const Three = ({at}) => (
  <Dark>
    <Shot file="s6_keeper.jpg" z0={1.02} z1={1.14} />
    <Strip y={940} s={at('المرة')} size={88} lines={[['المرة الثالثة']]} />
    <Stamp text="فتح له الباب!" y={1160} s={at('فتح')} size={96} rot={-4} />
    <Act />
  </Dark>
);

// The real list, close on its three lines (x 50, y 1800 of the 1080 px screenshot)
const W = 900;
export const Zad = ({at}) => {
  const t = useT();
  const p = lerp(t, 0, 0.5, 0, 1, Easing.out(Easing.cubic));
  const n = at('والكل') - 0.05;
  return (
    <EmeraldBg>
      <Dust seed={6} />
      <div style={{position: 'absolute', left: 540 - W / 2, top: 560 + (1 - p) * 300, width: W, height: 540, opacity: p, borderRadius: 44, overflow: 'hidden', boxShadow: '0 0 0 8px #7ae3b6, 0 50px 100px #000c', transform: `scale(${lerp(t, 0.3, 4, 0.97, 1.03)})`, background: '#fff'}}>
        <Img src={staticFile('app/shopping.png')} style={{width: 1000, position: 'absolute', left: -50, top: -1675}} />
      </div>
      <Strip y={260} s={at('قائمة')} out={n} size={92} lines={[['قائمة البيت وحدة']]} />
      <Strip y={260} s={n} size={92} bg={C.cream} lines={[['والكل يكتب فيها']]} />
      <Src>شاشات من تطبيق زاد، ببيانات مثال</Src>
    </EmeraldBg>
  );
};

export const Cta = ({at}) => (
  <CtaFrame>
    <Strip y={440} s={at('كم')} size={80} bg={C.cream} lines={[['كم مرة ترجعون'], [{t: 'للبقالة في اليوم؟', c: C.red}]]} />
  </CtaFrame>
);

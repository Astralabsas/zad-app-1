import React from 'react';
import {Img, staticFile, Easing} from 'remotion';
import {useT, lerp, pop, txt, C, Strip, Stamp, Big, Src, Act, EmeraldBg, Dust} from '../ep4/kit4';
import {Dark, Shot, Reveal, Cta as CtaFrame, Next} from '../series';

export {Reveal};

// Ten little notes, nine in red for Um Fahd and one in mint for Abu Fahd
const Notes = ({s, y = 1130}) => {
  const t = useT();
  return (
    <div style={{position: 'absolute', left: 110, top: y, width: 860, display: 'flex', gap: 12, direction: 'rtl'}}>
      {Array.from({length: 10}, (_, i) => (
        <div key={i} style={{flex: 1, height: 96, borderRadius: 10, background: i < 9 ? C.red : C.mintTag, transform: `scale(${pop(t, s + i * 0.07)}) rotate(${(i % 3) * 4 - 4}deg)`, boxShadow: '0 12px 24px #0008'}} />
      ))}
    </div>
  );
};

export const Hook = ({at}) => (
  <Dark>
    <Shot file="e9_carry.jpg" z0={1.02} z1={1.14} />
    <Strip y={790} s={-1} size={104} lines={[['10 مهام في البيت']]} />
    <Stamp text="9 على أم فهد!" y={1030} s={at('تسع')} size={112} rot={-5} />
    <Notes s={at('منها')} />
    <Act />
  </Dark>
);

export const Who = ({at}) => (
  <Dark>
    <Shot file="e9_sofa.jpg" z0={1.02} z1={1.16} />
    <Strip y={1070} s={0} out={at('يطلّع')} size={96} bg={C.cream} lines={[['والعاشرة؟']]} />
    <Strip y={1070} s={at('يطلّع')} out={at('بس')} size={92} lines={[['يطلّع الزبالة!']]} />
    <Stamp text="لازم تذكّره!" y={1180} s={at('تذكّره')} size={108} rot={-5} />
    <Act />
  </Dark>
);

export const Twist = ({at}) => {
  const q = at('قالت') - 0.05;
  return (
    <Dark>
      <Shot file="e9_sofa.jpg" b={q} z0={1.3} z1={1.42} />
      <Shot file="e9_night.jpg" a={q} z0={1.04} z1={1.2} />
      <Strip y={1060} s={at('قولي')} out={q} size={84} bg={C.cream} lines={[['«قولي لي وش تبين'], ['وأنا أساعدك»']]} />
      <Strip y={930} s={at('حتى')} size={92} lines={[['حتى أقول لك...']]} />
      <Stamp text="هذي مهمة!" y={1190} s={at('هذي')} size={124} rot={-5} />
      <Act />
    </Dark>
  );
};

export const Waste = ({at}) => {
  const k = at('كلها') - 0.05;
  const g = at('والجدة') - 0.05;
  return (
    <Dark>
      <Shot file="e9_carry.jpg" b={k} z0={1.2} z1={1.3} />
      <Shot file="e9_night.jpg" a={k} b={g} z0={1.2} z1={1.3} />
      <Shot file="e3_gran.mp4" isVideo a={g} z0={1.03} z1={1.15} />
      <Strip y={800} s={at('الغسيل')} out={k} size={84} lines={[['الغسيل']]} />
      <Strip y={950} s={at('والحليب')} out={k} size={84} lines={[['الحليب']]} />
      <Strip y={1100} s={at('وشنطة')} out={k} size={84} lines={[['شنطة سارة']]} />
      <Stamp text="كلها في راس واحد!" y={1080} s={at('راس')} out={g} size={92} />
      <Strip y={940} s={at('الراس')} size={92} lines={[['الراس المليان']]} />
      <Stamp text="ما ينام!" y={1190} s={at('ما')} size={120} rot={-5} />
      <Act />
    </Dark>
  );
};

// The real distribution sheet, cut to its title, chores and who got each
const W = 860;
export const Features = ({at}) => {
  const t = useT();
  const p = lerp(t, 0, 0.6, 0, 1, Easing.out(Easing.cubic));
  const w = at('على') - 0.05;
  return (
    <EmeraldBg>
      <Dust seed={5} />
      <div style={{position: 'absolute', left: 540 - W / 2, top: 520 + (1 - p) * 300, width: W, height: 800, opacity: p, borderRadius: 44, overflow: 'hidden', boxShadow: '0 0 0 8px #7ae3b6, 0 50px 100px #000c', transform: `rotate(${lerp(t, 0, 6, -1.2, 0.5)}deg) scale(${lerp(t, 0.4, 6, 0.97, 1.03)})`, background: '#fff'}}>
        <Img src={staticFile('app/chores.png')} style={{width: W, position: 'absolute', left: 0, top: (-CROP * W) / 1080}} />
      </div>
      <Strip y={230} s={at('تكتبون')} out={w} size={76} lines={[['اكتبوا مهام البيت'], ['وزاد يقترح التوزيع']]} />
      <Strip y={230} s={w} size={76} bg={C.cream} lines={[['على وقت كل واحد'], ['واللي يحبه']]} />
      <Src>شاشة توزيع المهام من تطبيق زاد، ببيانات القصة</Src>
    </EmeraldBg>
  );
};
const CROP = 925; // the first chore row, past the sheet title

export const Cta = ({at}) => (
  <CtaFrame>
    <Strip y={440} s={at('مين')} size={76} bg={C.cream} lines={[['مين شايل البيت في راسه'], [{t: 'عندكم؟', c: C.red}]]} />
  </CtaFrame>
);

export const Outro = ({at}) => (
  <Next>
    <Big y={520} s={at('سيارة')} size={130}>سيارة أبو فهد وقفت...</Big>
    <Stamp text="في نص الطريق!" y={980} s={at('نص')} size={100} />
  </Next>
);

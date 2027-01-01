import React from 'react';
import {Img, staticFile, Easing} from 'remotion';
import {useT, lerp, pop, txt, C, Tag, Strip, Stamp, Big, Src, Act, EmeraldBg, Dust} from '../ep4/kit4';
import {Dark, Shot, Reveal, Cta as CtaFrame, Next} from '../series';

export {Reveal};

export const Hook = ({at}) => {
  const b = at('والحبة') - 0.05;
  return (
    <Dark>
      <Shot file="e7_offer.jpg" z0={1.02} z1={1.2} />
      <Strip y={210} s={-1} out={b} size={120} lines={[[{t: 'عرض!', c: C.red}]]} />
      <Strip y={390} s={at('حبتين')} out={b} size={92} lines={[['حبتين بـ 18 ريال']]} />
      <Strip y={210} s={b} size={92} bg={C.cream} lines={[['والحبة لحالها؟']]} />
      <Stamp text="بـ 8 ريال!" y={480} s={at('بثمانية')} size={120} rot={-5} />
      <Act />
    </Dark>
  );
};

export const Who = ({at}) => {
  const b = at('حط') - 0.05;
  return (
    <Dark>
      <Shot file="e7_offer.jpg" b={b} z0={1.35} z1={1.5} />
      <Shot file="e7_cart.jpg" a={b} z0={1.02} z1={1.14} />
      <Big y={210} s={at('عرض')} out={b} size={220} color={C.lime}>«عرض»</Big>
      <Strip y={780} s={at('ست')} size={100} lines={[['6 حبات!']]} />
      <Act />
    </Dark>
  );
};

const Sum = ({s, r, y, title, sum, total, bg, c}) => {
  const t = useT();
  return t < s ? null : (
    <div style={{position: 'absolute', left: 130, top: y, width: 820, background: bg, padding: '18px 0 30px', boxShadow: '0 30px 60px #0008', transform: `scale(${pop(t, s)})`}}>
      <div style={txt(58, 800)}>{title}</div>
      <div style={{...txt(66, 700), direction: 'ltr'}}>{sum}</div>
      <div style={{...txt(150, 900, c), transform: `scale(${t < r ? 1 : pop(t, r)})`}}>{t < r ? '؟' : `${total} ريال`}</div>
    </div>
  );
};

export const Twist = ({at}) => {
  const t = useT();
  const f = at('ست') - 0.05;
  return t < f ? (
    <Dark>
      <Shot file="e3_fahd.mp4" isVideo z0={1.03} z1={1.15} />
      <Strip y={210} s={at('وحسبها')} size={100} lines={[['خلّنا نحسبها']]} />
      <Act />
    </Dark>
  ) : (
    <EmeraldBg>
      <Dust seed={9} />
      <Strip y={200} s={f} size={84} lines={[['نفس الـ 6 حبات']]} />
      <Sum s={f} r={at('بثمانية')} y={390} title="من غير عرض" sum="6 × 8" total={48} bg={C.mintSoft} c={C.em} />
      <Sum s={at('وبالعرض')} r={at('بأربعة')} y={850} title="بالعرض" sum="3 × 18" total={54} bg={C.redSoft} c={C.red} />
      <Src>مثال من القصة، والأسعار للتوضيح</Src>
    </EmeraldBg>
  );
};

export const Waste = ({at}) => {
  const g = at('والجدة') - 0.05;
  return (
    <Dark>
      <Shot file="e7_receipt.jpg" b={g} z0={1.05} z1={1.22} />
      <Shot file="e3_gran.mp4" isVideo a={g} z0={1.03} z1={1.15} />
      <Strip y={800} s={at('ستة')} out={g} size={92} lines={[['6 ريال زيادة...']]} />
      <Stamp text="عشان كلمة!" y={1140} s={at('كلمة')} out={g} size={104} />
      <Strip y={940} s={at('العرض')} size={80} lines={[['العرض اللي ما تحسبه']]} />
      <Stamp text="يحسبك!" y={1190} s={at('يحسبك')} size={120} rot={-5} />
      <Act />
    </Dark>
  );
};

// The real prices screen, cut to the part that lists what people of the city reported
const W = 900;
export const Features = ({at}) => {
  const t = useT();
  const p = lerp(t, 0, 0.6, 0, 1, Easing.out(Easing.cubic));
  const w = at('فتعرف') - 0.05;
  return (
    <EmeraldBg>
      <Dust seed={5} />
      <div style={{position: 'absolute', left: 540 - W / 2, top: 560 + (1 - p) * 300, width: W, height: 525, opacity: p, borderRadius: 44, overflow: 'hidden', boxShadow: '0 0 0 8px #7ae3b6, 0 50px 100px #000c', transform: `rotate(${lerp(t, 0, 6, -1.6, 0.6)}deg) scale(${lerp(t, 0.4, 6, 0.96, 1.04)})`, background: '#fff'}}>
        <Img src={staticFile('app/prices.png')} style={{width: W, position: 'absolute', left: 0, top: (-1640 * W) / 1080}} />
      </div>
      <Strip y={250} s={at('أسعار')} out={w} size={78} lines={[['أسعار يكتبها ناس'], ['من مدينتك']]} />
      <Strip y={250} s={w} size={74} bg={C.cream} lines={[['اعرف السعر'], ['قبل ما تصدّق العرض']]} />
      <Src>شاشة الأسعار من تطبيق زاد، من بلاغات الناس وليست رسمية</Src>
    </EmeraldBg>
  );
};

export const Cta = ({at}) => (
  <CtaFrame>
    <Strip y={440} s={at('أغرب')} size={76} bg={C.cream} lines={[['وش أغرب عرض'], [{t: 'مر عليكم؟', c: C.red}]]} />
  </CtaFrame>
);

export const Outro = ({at}) => (
  <Next>
    <Big y={520} s={at('كل')} size={130}>كل شي في البيت...</Big>
    <Stamp text="في راس أم فهد!" y={980} s={at('راس')} size={92} />
  </Next>
);

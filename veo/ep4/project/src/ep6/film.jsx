import React from 'react';
import {AbsoluteFill, Img, staticFile, Easing} from 'remotion';
import {useT, lerp, pop, txt, Flash, C, Rosette, Tag, Strip, Stamp, Big, Src, Act, Logo, EmeraldBg, Dust, MediaShot} from '../ep4/kit4';

const Dark = ({children}) => <AbsoluteFill style={{background: C.night}}>{children}</AbsoluteFill>;
const Shot = ({a = 0, b = 99, z0 = 1.04, z1 = 1.14, ...m}) => {
  const t = useT();
  return t >= a && t < b ? <MediaShot dur={Math.min(b, a + 6)} z0={z0} z1={z1} dim={0.16} {...m} /> : null;
};
const Can = ({x, s, tag, c, y = 560}) => {
  const t = useT();
  return t < s ? null : (
    <div style={{position: 'absolute', left: x - 150, top: y, width: 300, transform: `scale(${pop(t, s)}) rotate(${Math.sin(t * 3 + x) * 1.5}deg)`, transformOrigin: '50% 100%'}}>
      <div style={{height: 400, borderRadius: '50% / 9%', background: 'linear-gradient(90deg,#8d1a14,#e0463a 30%,#ff8d7e 42%,#c9241f 70%,#7a120e)', border: '10px solid #e9e4d6', boxSizing: 'border-box', boxShadow: '0 40px 60px #000a', display: 'grid', placeItems: 'center'}}>
        <div style={{background: C.cream, width: '100%', padding: '26px 0', ...txt(60, 900)}}>صلصة</div>
      </div>
      <div style={{margin: '26px auto 0', background: c, padding: '4px 10px 14px', ...txt(64, 900), whiteSpace: 'nowrap'}}>{tag}</div>
    </div>
  );
};

export const Hook = ({at}) => {
  const b = at('وأبو') - 0.05;
  return (
    <Dark>
      <Shot file="e6_jars.jpg" b={b} z0={1.25} z1={1.08} />
      <Shot file="e6_shelf.jpg" a={b} z0={1.05} z1={1.2} />
      <Strip y={210} s={-1} out={b} size={92} lines={[['نفس العلبة...'], [{t: 'بسعرين!', c: C.red}]]} />
      <Stamp text="أخذ الغالية!" y={330} s={at('الغالية')} size={104} rot={-5} />
      <Act />
    </Dark>
  );
};

export const Who = ({at}) => {
  const q = at('بسبعة');
  return (
    <Dark>
      <Shot file="e6_bags.jpg" b={q - 0.05} z0={1.02} z1={1.14} />
      <Shot file="e6_shelf.jpg" a={q - 0.05} z0={1.3} z1={1.42} />
      <Tag text="«بكم صلصة الطماطم؟»" y={330} s={at('بكم')} out={q - 0.05} size={64} />
      <Big y={210} s={q} size={200} color={C.lime}>7 ريال!</Big>
      <Act />
    </Dark>
  );
};

export const Twist = ({at}) => {
  const t = useT();
  const f = at('بأربعة') - 0.05;
  return t < f ? (
    <Dark>
      <Shot file="e3_gran.mp4" isVideo z0={1.03} z1={1.2} />
      <Big y={1010} s={at('يا')} size={136}>يا وليدي...</Big>
      <Act />
    </Dark>
  ) : (
    <EmeraldBg>
      <Dust seed={9} />
      <Strip y={230} s={f} size={68} lines={[['المحل اللي جنبه', {t: ' بأربعة!', c: C.red}]]} />
      <Can x={770} s={f} tag="7 ريال" c={C.redSoft} />
      <Can x={310} s={f + 0.15} tag="4 ريال" c={C.mintSoft} />
      <Src>مثال من القصة، والأسعار للتوضيح</Src>
    </EmeraldBg>
  );
};

export const Waste = ({at}) => {
  const w = at('لكن') - 0.05;
  return (
    <Dark>
      <Shot file="dad_calc.jpg" b={w} />
      <Shot file="dad_wallet.jpg" a={w} z0={1.05} z1={1.25} />
      <Strip y={210} s={0.05} out={w} size={92} lines={[['3 ريال... ما تبان']]} />
      <Strip y={760} s={at('أسبوع')} size={84} lines={[['كل أسبوع']]} />
      <Strip y={895} s={at('صنف')} size={84} bg={C.cream} lines={[['وعلى كل صنف']]} />
      <Stamp text="تبان!" y={1200} s={at('تبان', 1)} size={120} rot={-6} />
      <Act />
    </Dark>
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

// The real prices screen, cut to the part that lists what people of the city reported
const W = 900;
export const Features = ({at}) => {
  const t = useT();
  const p = lerp(t, 0, 0.6, 0, 1, Easing.out(Easing.cubic));
  const w = at('وتكتب') - 0.05;
  return (
    <EmeraldBg>
      <Dust seed={5} />
      <div style={{position: 'absolute', left: 540 - W / 2, top: 560 + (1 - p) * 300, width: W, height: 525, opacity: p, borderRadius: 44, overflow: 'hidden', boxShadow: '0 0 0 8px #7ae3b6, 0 50px 100px #000c', transform: `rotate(${lerp(t, 0, 6, -1.6, 0.6)}deg) scale(${lerp(t, 0.4, 6, 0.96, 1.04)})`, background: '#fff'}}>
        <Img src={staticFile('app/prices.png')} style={{width: W, position: 'absolute', left: 0, top: -1640 * W / 1080}} />
      </div>
      <Strip y={250} s={at('أسعار')} out={w} size={78} lines={[['أسعار يكتبها ناس'], ['من مدينتك']]} />
      <Strip y={250} s={w} size={68} bg={C.cream} lines={[['واكتب السعر اللي لقيته'], ['يستفيد غيرك']]} />
      <Src>شاشة الأسعار من تطبيق زاد، من بلاغات الناس وليست رسمية</Src>
    </EmeraldBg>
  );
};

export const Cta = ({at}) => {
  const t = useT();
  return (
    <Dark>
      <Shot file="n_end.jpg" z0={1.01} z1={1.06} />
      <div style={{position: 'absolute', left: 20, top: -190, rotate: `${t * 10}deg`}}><Rosette r={520} n={14} c="#dbe78b38" turn={t * 0.5} /></div>
      <div style={{position: 'absolute', left: 540, top: 270, transform: `translate(-50%,-50%) scale(${pop(t, 0)})`, display: 'flex', alignItems: 'center', gap: 22, direction: 'rtl'}}>
        <div style={{width: 210, height: 210, borderRadius: 54, background: C.cream, display: 'grid', placeItems: 'center', boxShadow: '0 22px 54px #0007'}}><Logo w={182} /></div>
        <div style={txt(230, 900, C.cream)}>زاد</div>
      </div>
      <Strip y={440} s={at('يشتري')} size={68} bg={C.cream} lines={[['مين يشتري قبل ما'], [{t: 'يشوف السعر؟', c: C.red}, ' منشن له']]} />
      <Tag text="زاد على Google Play" y={1240} s={0.4} size={56} />
    </Dark>
  );
};

export const Outro = ({at}) => (
  <EmeraldBg>
    <Dust seed={9} />
    <Strip y={230} s={0.05} size={84} lines={[['الحلقة الجاية']]} />
    <Big y={560} s={at('عرض')} size={250} color={C.lime}>عرض...</Big>
    <Stamp text="ولا فخ؟!" y={960} s={at('فخ')} size={150} />
  </EmeraldBg>
);

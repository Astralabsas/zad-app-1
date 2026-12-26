import React from 'react';
import {AbsoluteFill, OffthreadVideo, staticFile, Easing} from 'remotion';
import {useT, lerp, pop} from '../kit';
import {txt} from '../film';
import {K as K3, GOLD, Au, Plate, Rule, Frame3, Sweep, Night, Dust, Notif, Logo, Note, Act} from '../ep3/kit3';

// لوحة ألوان الحلقة ٤: كحلي ليلي + ذهبي + ألوان زادو المعتمدة من بطاقة الشخصية
export const K = {
  ...K3,
  mint: '#7ae3b6',
  cyan: '#a6f5d9',
  emerald: '#1b734e',
  blush: '#ff8d9a',
  cream: '#fffdf8',
};

export {GOLD, txt, Au, Plate, Rule, Frame3, Sweep, Night, Dust, Notif, Logo, Note, Act};

export const Bug4 = () => (
  <>
    <div style={{position: 'absolute', left: 74, top: 70, direction: 'rtl', fontFamily: 'Alex', fontWeight: 700, fontSize: 32, color: K.gold, textShadow: '0 2px 8px #000'}}>حكاية بيت · 4</div>
    <div style={{position: 'absolute', right: 74, top: 60, display: 'flex', alignItems: 'center', gap: 12, direction: 'rtl'}}>
      <div style={{width: 58, height: 58, borderRadius: 15, background: '#fcf9f0', display: 'grid', placeItems: 'center'}}><Logo w={48} /></div>
      <div style={{fontFamily: 'Alex', fontWeight: 900, fontSize: 46, color: '#fff', textShadow: '0 2px 8px #000'}}>زاد</div>
    </div>
  </>
);

// طبقة مؤثرات بصرية مولّدة بـ EffectCraft Headless (public/vfx/<src>.mp4) مدمجة بـ screen/lighten
export const VfxPlate = ({src, s = 0, opacity = 0.92, mode = 'screen', scale = 1}) => {
  const t = useT();
  if (t < s) return null;
  const fade = lerp(t, s, s + 0.18, 0, opacity, Easing.out(Easing.quad));
  return (
    <AbsoluteFill style={{mixBlendMode: mode, opacity: fade, pointerEvents: 'none', transform: `scale(${scale})`}}>
      <OffthreadVideo src={staticFile(`vfx/${src}.mp4`)} muted style={{width: 1080, height: 1920, objectFit: 'cover'}} />
    </AbsoluteFill>
  );
};

// بطاقة تقويم يوم ٢٧ (تتقلب الأيام بسرعة وتقف عند ٢٧ بوميض أحمر)
export const Day27Card = ({s = 0, flipFrom = 20, flipTo = 27, dur = 1.15, y = 430}) => {
  const t = useT();
  if (t < s) return null;
  const p = pop(t, s, 0.36);
  const progress = lerp(t, s, s + dur, 0, 1, Easing.bezier(0.5, 0, 0.25, 1));
  const day = Math.min(flipTo, Math.floor(flipFrom + (flipTo - flipFrom + 0.99) * progress));
  const hit = day >= flipTo;
  const shake = hit ? Math.sin((t - (s + dur)) * 42) * Math.exp(-(t - (s + dur)) * 7) * 10 : 0;
  return (
    <div style={{
      position: 'absolute', left: 540, top: y,
      transform: `translate(-50%,-50%) translateX(${shake}px) scale(${p * (hit ? 1.05 : 1)})`,
      width: 390, borderRadius: 34, overflow: 'hidden',
      background: 'linear-gradient(180deg,#111b36,#070c1c)',
      border: `3px solid ${hit ? '#ff5a52' : K.gold}`,
      boxShadow: hit ? '0 30px 90px #c9241f88, 0 0 40px #ff5a5266' : '0 30px 80px #000c',
      direction: 'rtl', textAlign: 'center',
    }}>
      <div style={{
        height: 82, background: hit ? 'linear-gradient(135deg,#e03b33,#9e1510)' : GOLD,
        ...txt(42, 900, hit ? '#fff' : '#1a1305'), lineHeight: '80px',
      }}>يوم الراتب</div>
      <div style={{...txt(176, 900, hit ? '#ff6f69' : '#fff'), lineHeight: 1.05, padding: '26px 0 18px'}}>{day}</div>
      <div style={{...txt(34, 700, hit ? '#ffd4d2' : K.gold), paddingBottom: 24}}>
        {hit ? 'قسطين في نفس اليوم!' : 'الشهر الجاري'}
      </div>
    </div>
  );
};

// إشعار سحب بنكي درامي (للقسط الأول والثاني)
export const BankAlert = ({title, amount, y, s = 0, accent = '#ff5a52'}) => {
  const t = useT();
  if (t < s) return null;
  const p = lerp(t, s, s + 0.34, 0, 1, Easing.out(Easing.back(1.6)));
  return (
    <div style={{
      position: 'absolute', left: 100, right: 100, top: y - (1 - p) * 70,
      opacity: Math.min(1, p * 1.4), transform: `scale(${0.92 + 0.08 * p})`,
      background: 'linear-gradient(135deg,#141d38f2,#090f22f5)',
      border: `2px solid ${accent}`, borderRadius: 30,
      padding: '24px 32px', display: 'flex', alignItems: 'center', justifyContent: 'space-between',
      direction: 'rtl', boxShadow: `0 24px 60px #000b, 0 0 28px ${accent}44`,
    }}>
      <div>
        <div style={{...txt(30, 700, '#f3dcae'), textAlign: 'right'}}>إشعار خصم تلقائي · يوم 27</div>
        <div style={{...txt(46, 900, '#fff'), textAlign: 'right', marginTop: 4}}>{title}</div>
      </div>
      <div style={{...txt(52, 900, accent), whiteSpace: 'nowrap'}}><bdi dir="ltr">−{amount}</bdi> ر.س</div>
    </div>
  );
};

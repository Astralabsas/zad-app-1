import React from 'react';
import {AbsoluteFill, Img, Video, staticFile, useCurrentFrame, useVideoConfig, interpolate, Easing} from 'remotion';

export const cl = {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'};
export const useT = () => useCurrentFrame() / useVideoConfig().fps;
export const lerp = (t, a, b, x, y, e = Easing.bezier(0.3, 0, 0.2, 1)) =>
  a === b ? (t < a ? x : y) : interpolate(t, [a, b], [x, y], {...cl, easing: e});
export const pop = (t, s, d = 0.38) =>
  t < s ? 0 : interpolate(t, [s, s + d], [0, 1], {...cl, easing: Easing.out(Easing.back(1.85))});

// نفس ألوان وهوية الحلقة الأولى بالظبط (أخضر زاد الزمردي + منت + ليموني + كريمي + أحمر التنبيه)
export const C = {
  ink: '#0c3b2a',
  em: '#12633f',
  emDark: '#0f5a38',
  night: '#071c15',
  lime: '#dbe78b',
  mint: '#7ae3b6',
  mintSoft: '#cfe8c4',
  mintTag: '#d5eecb',
  cream: '#fcf9f0',
  sand: '#dcc9a3',
  red: '#c9241f',
  redBright: '#ff4b3e',
  redSoft: '#ffe3d6',
};

export const txt = (size, weight = 800, color = C.ink) => ({
  fontFamily: 'Alex',
  fontSize: size,
  fontWeight: weight,
  color,
  direction: 'rtl',
  textAlign: 'center',
  lineHeight: 1.28,
});

export const Flash = ({s = 0, d = 0.28, c = '#f5fff8'}) => {
  const t = useT();
  const o = t < s || t > s + d ? 0 : interpolate(t, [s, s + d * 0.25, s + d], [0, 0.92, 0], cl);
  return <AbsoluteFill style={{background: c, opacity: o, pointerEvents: 'none'}} />;
};

// الزخرفة الهندسية الدوّارة بتاعة الحلقة الأولى
export const Rosette = ({r = 520, n = 16, c = '#cfe8c455', w = 2.2, turn = 0, k = 9}) => (
  <svg width={r * 2} height={r * 2} viewBox={`${-r} ${-r} ${2 * r} ${2 * r}`} style={{overflow: 'visible'}}>
    {Array.from({length: n}, (_, j) => {
      let d = '';
      for (let a = 0; a <= 360; a += 3) {
        const q = (a * Math.PI) / 180;
        const R = r * (0.72 + 0.24 * Math.sin(k * q + j * 0.45 + turn));
        d += (a ? 'L' : 'M') + (Math.cos(q) * R).toFixed(1) + ' ' + (Math.sin(q) * R).toFixed(1);
      }
      return <path key={j} d={d + 'Z'} fill="none" stroke={c} strokeWidth={w} opacity={0.78} />;
    })}
  </svg>
);

// شريط اللوجو الثابت في أعلى الشاشة — مطابق للحلقة الأولى تماماً
export const Bug1 = () => (
  <>
    <div
      style={{
        position: 'absolute',
        left: 74,
        top: 74,
        fontFamily: 'Alex',
        fontWeight: 700,
        fontSize: 32,
        color: '#fff',
        textShadow: '0 2px 10px #000a',
      }}
    >
      حكاية بيت
    </div>
    <div
      style={{
        position: 'absolute',
        right: 74,
        top: 62,
        display: 'flex',
        alignItems: 'center',
        gap: 12,
        direction: 'rtl',
      }}
    >
      <div
        style={{
          width: 58,
          height: 58,
          borderRadius: 15,
          background: C.cream,
          display: 'grid',
          placeItems: 'center',
          boxShadow: '0 4px 12px #0005',
        }}
      >
        <Img src={staticFile('i/logo.svg')} style={{width: 48}} />
      </div>
      <div style={{fontFamily: 'Alex', fontWeight: 900, fontSize: 46, color: '#fff', textShadow: '0 2px 10px #000a'}}>زاد</div>
    </div>
  </>
);

// صندوق الاقتباس الأخضر ببرواز مزدوج — توقيع الحلقة الأولى
export const Tag = ({text, sub, x = 540, y = 1235, s = 0, out, size = 66, c = C.emDark, bg = C.mintTag, rot = 0}) => {
  const t = useT();
  if (t < s || (out && t >= out)) return null;
  const p = lerp(t, s, s + 0.22, 0, 1, Easing.out(Easing.cubic));
  return (
    <div
      style={{
        position: 'absolute',
        left: x,
        top: y,
        transform: `translate(-50%,-50%) rotate(${rot}deg) scale(${lerp(t, s, s + 0.24, 1.22, 1, Easing.out(Easing.cubic))})`,
        opacity: p,
        background: bg,
        color: c,
        border: `4px solid ${c}`,
        outline: `5px solid ${bg}`,
        boxShadow: `0 0 0 9px ${c}, 0 18px 38px #0009`,
        fontFamily: 'Alex',
        fontWeight: 800,
        fontSize: size,
        lineHeight: 1.45,
        padding: sub ? '10px 40px 16px' : '4px 38px 12px',
        whiteSpace: 'nowrap',
        direction: 'rtl',
        textAlign: 'center',
      }}
    >
      <div>{text}</div>
      {sub ? <div style={{fontSize: Math.round(size * 0.56), fontWeight: 700, opacity: 0.85, marginTop: 2}}>{sub}</div> : null}
    </div>
  );
};

// الشريط الليموني المائل — توقيع الحلقة الأولى
export const Strip = ({lines, y, s = 0, out, size = 86, bg = C.lime, x = 540, rot = -1.5, step = 0.16}) => {
  const t = useT();
  if (t < s || (out && t >= out)) return null;
  return (
    <div
      style={{
        position: 'absolute',
        left: x,
        top: y,
        transform: `translate(-50%,0) rotate(${rot}deg)`,
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
      }}
    >
      {lines.map((l, n) => {
        const p = lerp(t, s + n * step, s + n * step + 0.24, 0, 1);
        return (
          <div
            key={n}
            style={{
              direction: 'rtl',
              whiteSpace: 'nowrap',
              background: bg,
              color: C.ink,
              fontFamily: 'Alex',
              fontWeight: 800,
              fontSize: size,
              lineHeight: 1.38,
              padding: '2px 36px 8px',
              marginTop: n ? -10 : 0,
              boxShadow: '0 14px 32px #0006',
              clipPath: `inset(-12px -12px -12px ${(1 - p) * 105}%)`,
            }}
          >
            {l.map((g, m) => (
              <span key={m} style={{color: g.c}}>
                {g.t ?? g}
              </span>
            ))}
          </div>
        );
      })}
    </div>
  );
};

// ختم أحمر أو أخضر مزدوج — توقيع الحلقة الأولى
export const Stamp = ({text, x = 540, y = 1230, s = 0, out, size = 78, c = C.red, rot = -7}) => {
  const t = useT();
  if (t < s || (out && t >= out)) return null;
  const k = lerp(t, s, s + 0.14, 2.3, 1, Easing.in(Easing.quad));
  return (
    <div
      style={{
        position: 'absolute',
        left: x,
        top: y,
        transform: `translate(-50%,-50%) rotate(${rot}deg) scale(${k})`,
        opacity: lerp(t, s, s + 0.1, 0, 0.96),
        border: `7px double ${c}`,
        outline: `4px solid ${c}`,
        outlineOffset: 5,
        color: c,
        fontFamily: 'Alex',
        fontWeight: 900,
        fontSize: size,
        padding: '4px 32px 12px',
        whiteSpace: 'nowrap',
        direction: 'rtl',
        background: '#ffffffee',
        boxShadow: '0 20px 44px #0008',
      }}
    >
      {text}
    </div>
  );
};

// عنوان أبيض كبير بتأثير دخول قوي — مطابق لعنوان «مين أكله؟» في الحلقة الأولى
export const Big = ({s = 0, out, y, size = 148, color = '#fff', children}) => {
  const t = useT();
  if (t < s || (out && t >= out)) return null;
  const p = lerp(t, s, s + 0.24, 0, 1, Easing.out(Easing.cubic));
  return (
    <div
      style={{
        position: 'absolute',
        top: y,
        left: 0,
        width: 1080,
        ...txt(size, 900, color),
        textShadow: '0 10px 38px #000, 0 2px 6px #000',
        opacity: p,
        transform: `scale(${1.28 - 0.28 * p})`,
      }}
    >
      {children}
    </div>
  );
};

// شارة أمانة صغيرة (مشهد تمثيلي / مصدر) — نفس مكان الحلقة الأولى (فوق الكابشن بأمان)
export const Src = ({children, y = 1356}) => (
  <div
    style={{
      position: 'absolute',
      right: 88,
      top: y,
      direction: 'rtl',
      fontFamily: 'Alex',
      fontWeight: 500,
      fontSize: 26,
      color: '#fff',
      background: '#071c15b8',
      border: '1px solid #7ae3b644',
      padding: '3px 16px 7px',
      borderRadius: 10,
    }}
  >
    {children}
  </div>
);

export const Act = () => <Src>مشهد تمثيلي</Src>;

// إشعار موبايل نظيف ومتطور (متناغم مع أخضر زاد وأحمر الخصم)
export const Notif = ({y, s = 0, out, tone = 'bank', compact = false, icon, app, title, body, when = 'الآن', amount}) => {
  const t = useT();
  if (t < s || (out && t >= out)) return null;
  const p = lerp(t, s, s + 0.34, 0, 1, Easing.out(Easing.back(1.35)));
  const accent = tone === 'danger' ? C.red : tone === 'success' ? C.em : C.emDark;
  const bg = tone === 'danger' ? 'linear-gradient(180deg,#fff7f6f8,#ffeae7f5)' : '#fcf9f0f7';
  const border = tone === 'danger' ? '3px solid #ff4b3e99' : tone === 'success' ? '3px solid #7ae3b6cc' : '3px solid #12633f55';
  const amtParts = amount ? amount.split(' ') : null;
  return (
    <div
      style={{
        position: 'absolute',
        left: 78,
        top: y,
        width: 924,
        transform: `translateY(${(1 - p) * -140}px) scale(${0.92 + 0.08 * p})`,
        opacity: Math.min(1, p * 1.6),
        background: bg,
        border,
        borderRadius: compact ? 32 : 40,
        boxShadow: tone === 'danger' ? '0 24px 56px #000b, 0 0 34px #ff4b3e33' : '0 28px 64px #000a',
        padding: compact ? '16px 26px 18px' : '24px 32px 28px',
        direction: 'rtl',
        display: 'flex',
        gap: compact ? 20 : 24,
        alignItems: 'center',
        fontFamily: 'Alex',
        color: '#141c18',
      }}
    >
      <div
        style={{
          width: compact ? 84 : 106,
          height: compact ? 84 : 106,
          borderRadius: compact ? 22 : 26,
          flex: 'none',
          background: icon ? C.cream : `linear-gradient(145deg,${accent},#071c15)`,
          boxShadow: '0 6px 16px #0003',
          display: 'grid',
          placeItems: 'center',
        }}
      >
        {icon ?? (
          <svg width={compact ? 44 : 56} height={compact ? 44 : 56} viewBox="0 0 24 24" fill="none" stroke={tone === 'danger' ? '#ffc5c0' : C.lime} strokeWidth="2" strokeLinejoin="round">
            <path d="M3 9.5 12 4l9 5.5zM5 10v8M9.7 10v8M14.3 10v8M19 10v8M3 20h18" />
          </svg>
        )}
      </div>
      <div style={{flex: 1, minWidth: 0}}>
        <div style={{display: 'flex', justifyContent: 'space-between', fontSize: compact ? 24 : 29, fontWeight: 700, color: '#5b6962'}}>
          <span>{app}</span>
          <span>{when}</span>
        </div>
        <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', gap: 12}}>
          <div style={{fontSize: compact ? 36 : 42, fontWeight: 900, lineHeight: 1.25, color: tone === 'danger' ? '#a81712' : C.ink}}>{title}</div>
          {amtParts ? (
            <div style={{fontSize: compact ? 34 : 40, fontWeight: 900, color: tone === 'danger' ? '#c9241f' : C.em, whiteSpace: 'nowrap'}}>
              <bdi dir="ltr">{amtParts[0]}</bdi> {amtParts.slice(1).join(' ')}
            </div>
          ) : null}
        </div>
        {body ? <div style={{fontSize: compact ? 26 : 32, fontWeight: 600, color: '#45544d', marginTop: 2}}>{body}</div> : null}
      </div>
    </div>
  );
};

export const Logo = ({w = 80}) => <Img src={staticFile('i/logo.svg')} style={{width: w, height: w}} />;

// خلفية خضراء زمرّدية ليلية متطابقة مع هوية زاد
export const EmeraldBg = ({children}) => (
  <AbsoluteFill style={{background: 'radial-gradient(ellipse 85% 65% at 50% 34%,#134d35,#09261b 60%,#05150f)'}}>
    {children}
  </AbsoluteFill>
);

// ذرات ضوء منت وليموني ناعمة
export const Dust = ({n = 26, seed = 4, color = '#dbe78b'}) => {
  const f = useCurrentFrame();
  return (
    <AbsoluteFill style={{pointerEvents: 'none', overflow: 'hidden'}}>
      {Array.from({length: n}, (_, k) => {
        const a = ((k * 73 + seed * 31) % 97) / 97;
        const b = ((k * 41 + seed * 19) % 89) / 89;
        const r = 2.2 + (k % 4) * 1.3;
        const y = (((b * 1920 - f * (0.55 + a * 0.9)) % 1920) + 1920) % 1920;
        const x = a * 1080 + Math.sin(f * 0.025 + k) * 26;
        const o = 0.14 + 0.34 * (0.5 + 0.5 * Math.sin(f * 0.055 + k * 2));
        return (
          <div
            key={k}
            style={{
              position: 'absolute',
              left: x,
              top: y,
              width: r,
              height: r,
              borderRadius: '50%',
              background: color,
              opacity: o,
              boxShadow: `0 0 ${r * 4}px ${color}`,
            }}
          />
        );
      })}
    </AbsoluteFill>
  );
};

// انتقال ورقي/ضوئي متناسق مع الحلقة الأولى
export const Sweep = () => {
  const f = useCurrentFrame();
  const x = interpolate(f, [0, 14], [1300, -1300], cl);
  const o = interpolate(f, [0, 7, 14], [0, 0.92, 0], cl);
  return (
    <AbsoluteFill style={{pointerEvents: 'none'}}>
      <div
        style={{
          position: 'absolute',
          inset: 0,
          background: 'linear-gradient(90deg,#0000,#7ae3b666 44%,#dbe78bcc 50%,#7ae3b666 56%,#0000)',
          transform: `translateX(${x}px) skewX(-14deg)`,
          opacity: o,
        }}
      />
    </AbsoluteFill>
  );
};

// خيوط النور بتاعة «البيت الرقمي» من الحلقة الأولى
export const HouseThreads = ({s = 0}) => {
  const t = useT();
  const q = lerp(t, s, s + 0.95, 0, 1, Easing.out(Easing.cubic));
  const housePath = 'M 95 1620 L 95 450 L 540 190 L 985 450 L 985 1620';
  const nodes = [
    [290, 960],
    [540, 820],
    [790, 920],
    [410, 1140],
    [680, 1120],
  ];
  return (
    <svg width="1080" height="1920" style={{position: 'absolute', pointerEvents: 'none'}}>
      {[
        [22, '#7ae3b628'],
        [10, '#7ae3b677'],
        [3.5, '#eafff5'],
      ].map(([w, col]) => (
        <g key={w} stroke={col} strokeWidth={w} fill="none" strokeLinecap="round" strokeLinejoin="round">
          {t >= s ? <path d={housePath} pathLength="1" strokeDasharray="1 1" strokeDashoffset={1 - q} /> : null}
          {nodes.map(([nx, ny], idx) => {
            const p = lerp(t, s + 0.15 + idx * 0.1, s + 0.55 + idx * 0.1, 0, 1);
            if (p <= 0) return null;
            return (
              <g key={idx}>
                <path d={`M 540 1240 Q ${(540 + nx) / 2} ${ny + 110} ${nx} ${ny}`} pathLength="1" strokeDasharray="1 1" strokeDashoffset={1 - p} />
                {p >= 0.95 ? <circle cx={nx} cy={ny} r={14 + 3 * Math.sin(t * 8 + idx)} /> : null}
              </g>
            );
          })}
        </g>
      ))}
    </svg>
  );
};

// محرك اللقطات الهجين الذكي (يشغّل كليبات Google Flow تلقائياً لو موجودة، أو صور Nano Banana بحركة كاميرا سينمائية)
export const MediaShot = ({
  file,
  isVideo = false,
  startFrom = 0,
  z0 = 1.04,
  z1 = 1.15,
  x0 = 0,
  x1 = 0,
  y0 = 0,
  y1 = 0,
  dur = 3.5,
  shake = 0,
  dim = 0.2,
  rate = 0.65,
  grade = 'contrast(1.04) saturate(1.06)',
}) => {
  const t = useT();
  const p = lerp(t, 0, Math.max(0.5, dur), 0, 1, Easing.out(Easing.quad));
  const z = z0 + (z1 - z0) * p;
  const tx = (x0 + (x1 - x0) * p) * 1080 + (shake ? Math.sin(t * 28) * shake * Math.max(0, 1 - t * 2) : 0);
  const ty = (y0 + (y1 - y0) * p) * 1920 + Math.sin(t * 1.4) * 4;
  const mediaStyle = {
    width: '100%',
    height: '100%',
    objectFit: 'cover',
    transform: `translate(${tx}px, ${ty}px) scale(${z})`,
    filter: grade,
  };
  return (
    <AbsoluteFill style={{background: C.night, overflow: 'hidden'}}>
      {isVideo ? (
        <Video
          src={staticFile(`mv/${file}`)}
          muted
          loop
          playbackRate={rate}
          startFrom={Math.round(startFrom * 30)}
          style={mediaStyle}
        />
      ) : (
        <Img src={staticFile(`ph/${file}`)} style={mediaStyle} />
      )}
      <AbsoluteFill
        style={{
          background: `linear-gradient(180deg, rgba(7,28,21,${dim + 0.14}) 0%, rgba(7,28,21,${dim * 0.4}) 42%, rgba(7,28,21,${dim + 0.48}) 100%)`,
          pointerEvents: 'none',
        }}
      />
    </AbsoluteFill>
  );
};

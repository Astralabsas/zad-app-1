// The frame every «حكاية بيت» episode shares from 7 on: timeline, captions, border, music, and the scenes that repeat.
import React from 'react';
import {AbsoluteFill, Img, Sequence, Html5Audio as Audio, staticFile, useCurrentFrame, interpolate, Composition} from 'remotion';
import {cl, useT, pop, txt, Sweep, Flash, C, Rosette, Tag, Big, Logo, EmeraldBg, Dust, Strip, MediaShot} from './ep4/kit4';

const FPS = 30;
const F = (s) => Math.round(s * FPS);
const norm = (w) => w.replace(/[^\u0621-\u064A]/g, '');

export const Dark = ({children}) => <AbsoluteFill style={{background: C.night}}>{children}</AbsoluteFill>;
export const Shot = ({a = 0, b = 99, z0 = 1.04, z1 = 1.14, ...m}) => {
  const t = useT();
  return t >= a && t < b ? <MediaShot dur={Math.min(b, a + 6)} z0={z0} z1={z1} dim={0.16} {...m} /> : null;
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

export const Cta = ({children}) => {
  const t = useT();
  return (
    <Dark>
      <Shot file="n_end.jpg" z0={1.01} z1={1.06} />
      <div style={{position: 'absolute', left: 20, top: -190, rotate: `${t * 10}deg`}}><Rosette r={520} n={14} c="#dbe78b38" turn={t * 0.5} /></div>
      <div style={{position: 'absolute', left: 540, top: 270, transform: `translate(-50%,-50%) scale(${pop(t, 0)})`, display: 'flex', alignItems: 'center', gap: 22, direction: 'rtl'}}>
        <div style={{width: 210, height: 210, borderRadius: 54, background: C.cream, display: 'grid', placeItems: 'center', boxShadow: '0 22px 54px #0007'}}><Logo w={182} /></div>
        <div style={txt(230, 900, C.cream)}>زاد</div>
      </div>
      {children}
      <Tag text="زاد على Google Play" y={1310} s={0.4} size={56} />
    </Dark>
  );
};

export const Next = ({children}) => (
  <EmeraldBg>
    <Dust seed={9} />
    <Strip y={230} s={0.05} size={84} lines={[['الحلقة الجاية']]} />
    {children}
  </EmeraldBg>
);

// SFX rows: [sound, scene, word, shift, level]. The music turns warm at `warm`: by default the word «زادو» in the scene called reveal.
export const makeEpisode = ({id, VO, SCENES, SFX, tail, warm = ['reveal', 'زادو']}) => {
  const gap = 0.12;
  let cur = 0;
  const TL = [];
  for (const l of VO) {
    const d = l.dur + (tail[l.id] ?? gap);
    TL.push({
      ...l,
      from: cur,
      d,
      at: (w, n = 0) => {
        const h = l.words.filter((x) => norm(x.w) === norm(w));
        if (!h[n]) throw Error(`${l.id}: word '${w}'[${n}] not found`);
        return h[n].s;
      },
    });
    cur += d;
  }

  const TOTAL = F(cur);
  const by = Object.fromEntries(TL.map((x) => [x.id, x]));
  const abs = (id, w, n = 0) => by[id].from + (typeof w === 'number' ? w : by[id].at(w, n));
  const r0 = abs(...warm);

  const TRANS = TL.map((l) => l.id).slice(1).filter((x) => x !== 'reveal');

  // نفس ستايل الكابشن الأبيض المميز في الحلقة الأولى بالظبط
  const Captions = () => {
    const t = useCurrentFrame() / FPS;
    for (const l of TL) {
      if (!l.words || t < l.from || t >= l.from + l.d) continue;
      const u = t - l.from;
      const g = l.groups.findIndex((x, n) => u < (l.groups[n + 1]?.s ?? 1e9));
      if (g < 0 || u < l.groups[g].s - 0.05) return null;
      const G = l.groups[g];
      return (
        <div
          style={{
            position: 'absolute',
            left: 135,
            right: 135,
            top: 1440,
            textAlign: 'center',
            direction: 'rtl',
            fontFamily: 'Alex',
            fontWeight: 800,
            fontSize: 58,
            lineHeight: 1.3,
            textShadow: '0 3px 5px #000, 0 0 10px #000c, 0 0 24px #000b',
          }}
        >
          <span>
            {G.words.map((w, n) => (
              <span key={n} style={{color: u >= w.s - 0.03 ? '#fff' : '#ffffffb5'}}>
                {w.w + (n < G.words.length - 1 ? ' ' : '')}
              </span>
            ))}
          </span>
        </div>
      );
    }
    return null;
  };

  const duck = (base) => (f) => {
    const t = f / FPS;
    return TL.some((l) => l.words && t >= l.from && t < l.from + l.dur) ? base : base * 1.9;
  };

  const Film = () => (
    <AbsoluteFill style={{background: C.night}}>
      <style>{`@font-face{font-family:Alex;src:url(${staticFile('f/alex.ttf')});font-weight:100 900}@font-face{font-family:Rakkas;src:url(${staticFile('f/rakkas.ttf')})}`}</style>
      {TL.map((l) => {
        const Comp = SCENES[l.id];
        const a = F(l.from);
        const z = F(l.from + l.d);
        return (
          <Sequence key={l.id} name={l.id} from={a} durationInFrames={Math.max(1, z - a)}>
            <Comp at={l.at} d={l.d} />
            {l.words ? <Audio src={staticFile(`v_${id}/${l.id}.wav`)} /> : null}
          </Sequence>
        );
      })}
      {TRANS.map((id) => (
        <Sequence key={id} name={`trans_${id}`} from={F(by[id].from) - 7} durationInFrames={15}>
          <Sweep />
          <Audio src={staticFile('s/paper.wav')} volume={0.42} />
        </Sequence>
      ))}
      <div style={{position: 'absolute', left: 74, top: 74, fontFamily: 'Alex', fontWeight: 700, fontSize: 32, color: '#fff', textShadow: '0 2px 8px #000,0 0 14px #000a'}}>حكاية بيت</div>
      {/* نفس برواز الحلقة الأولى المميز */}
      <Img src={staticFile('i/border.png')} style={{position: 'absolute', pointerEvents: 'none'}} />
      <Captions />
      {/* نفس موسيقى الحلقة الأولى بالظبط: m_case.wav ثم riser.wav ثم m_warm_l.wav */}
      <Sequence durationInFrames={F(r0)}>
        <Audio src={staticFile('s/m_case.wav')} loop volume={duck(0.2)} />
      </Sequence>
      <Sequence from={F(r0 - 1.8)} durationInFrames={F(1.8)}>
        <Audio src={staticFile('s/riser.wav')} volume={0.45} />
      </Sequence>
      <Sequence from={F(r0)}>
        <Audio
          src={staticFile('s/m_warm_l.wav')}
          volume={(f) => duck(0.2)(f + F(r0)) * interpolate(f, [TOTAL - F(r0) - 24, TOTAL - F(r0)], [1, 0], cl)}
        />
      </Sequence>
      {SFX.map(([n, id, w, k, v], j) => (
        <Sequence key={j} name={n} from={Math.max(0, F(abs(id, w) + k))}>
          <Audio src={staticFile(`s/${n}.wav`)} volume={v * 0.75} />
        </Sequence>
      ))}
    </AbsoluteFill>
  );

  return () => <Composition id={id} component={Film} durationInFrames={TOTAL} fps={FPS} width={1080} height={1920} />;
};

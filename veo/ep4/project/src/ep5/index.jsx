import React from 'react';
import {AbsoluteFill, Img, Sequence, Html5Audio as Audio, staticFile, useCurrentFrame, interpolate, registerRoot, Composition} from 'remotion';
import * as N from './film';
import {cl, Sweep, C} from '../ep4/kit4';
import VO from './vo.json';

const FPS = 30;
const F = (s) => Math.round(s * FPS);
const norm = (w) => w.replace(/[^\u0621-\u064A]/g, '');

const gap = 0.12;
const tail = {hook: 0.35, twist: 0.7, waste: 0.35, reveal: 0.6, features: 0.5, cta: 0.5, outro: 0.8};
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
const r0 = abs('reveal', 'زادو', 0);

const SCENES = {hook: N.Hook, who: N.Who, twist: N.Twist, waste: N.Waste, reveal: N.Reveal, features: N.Features, cta: N.Cta, outro: N.Outro};

// [الصوت، المشهد، الكلمة، إزاحة، المستوى]
const SFX = [
  ['boom', 'hook', 0, 0, 0.8],
  ['shutter', 'hook', 'ماكل', 0, 0.6],
  ['paper', 'hook', 'ماكل', 0.2, 0.6],
  ['stamp', 'hook', 'مين', 0, 0.9],
  ['whoosh', 'who', 'قال', 0, 0.42],
  ['pop', 'who', 'بغيت', 0, 0.5],
  ['boom', 'twist', 'يا', 0, 0.6],
  ['whoosh', 'twist', 'متسلّف', -0.1, 0.6],
  ['stamp', 'twist', 'متسلّف', 0.2, 0.95],
  ['boom', 'waste', 'أكثر', 0, 0.7],
  ['shutter', 'waste', 'وأغلبهم', 0, 0.5],
  ['shutter', 'waste', 'والأصحاب', 0, 0.5],
  ['switch', 'reveal', 0, 0, 0.7],
  ['logo', 'reveal', 'زادو', 0, 0.9],
  ['pop', 'features', 'يوم', 0, 0.5],
  ['coin', 'features', 'سدّدت', 0, 0.6],
  ['stamp', 'features', 'سدّدت', 0, 0.6],
  ['chime', 'features', 'باقي', -0.4, 0.55],
  ['chime', 'cta', 'زاد', 0, 0.8],
  ['pop', 'cta', 'حمّله', 0, 0.5],
  ['stamp', 'cta', 'من', 0, 0.6],
  ['stamp', 'outro', 'بسعرين', 0, 0.85],
];

const TRANS = ['who', 'twist', 'waste', 'features', 'cta', 'outro'];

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

const Episode5Video = () => (
  <AbsoluteFill style={{background: C.night}}>
    <style>{`@font-face{font-family:Alex;src:url(${staticFile('f/alex.ttf')});font-weight:100 900}@font-face{font-family:Rakkas;src:url(${staticFile('f/rakkas.ttf')})}`}</style>
    {TL.map((l) => {
      const Comp = SCENES[l.id];
      const a = F(l.from);
      const z = F(l.from + l.d);
      return (
        <Sequence key={l.id} name={l.id} from={a} durationInFrames={Math.max(1, z - a)}>
          <Comp at={l.at} d={l.d} />
          {l.words ? <Audio src={staticFile(`v_ep5/${l.id}.wav`)} /> : null}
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

registerRoot(() => (
  <Composition id="ep5" component={Episode5Video} durationInFrames={TOTAL} fps={30} width={1080} height={1920} />
));

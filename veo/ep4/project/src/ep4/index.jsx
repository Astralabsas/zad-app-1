import React from 'react';
import {AbsoluteFill, Img, Sequence, Html5Audio as Audio, staticFile, useCurrentFrame, interpolate, registerRoot, Composition} from 'remotion';
import * as N from './film';
import {cl, Bug1, Sweep, C} from './kit4';
import VO from './vo.json';
import EDIT from './edit.json';

const FPS = 30;
const F = (s) => Math.round(s * FPS);
const norm = (w) => w.replace(/[^\u0621-\u064A]/g, '');
const STING_DUR = 1.9; // نفس مدة ختم الحلقة الأولى

const {gap, tail} = EDIT;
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
  if (l.id === 'hook') {
    TL.push({id: 'sting', from: cur, d: STING_DUR});
    cur += STING_DUR;
  }
}

const TOTAL = F(cur);
const by = Object.fromEntries(TL.map((x) => [x.id, x]));
const abs = (id, w, n = 0) => by[id].from + (typeof w === 'number' ? w : by[id].at(w, n));
const r0 = abs('reveal', 'زادو', 0);

const SCENES = {
  hook: N.Hook,
  sting: N.Sting,
  who: N.Who,
  twist: N.Twist,
  more: N.More,
  waste: N.Waste,
  reveal: N.Reveal,
  features: N.Features,
  family: N.Family,
  cta: N.Cta,
  outro: N.Outro,
};

// نفس المؤثرات والبصمة الصوتية (logo.wav) للحلقة الأولى
const SFX = [
  ['coin', 'hook', 'الراتب', 0, 0.55],
  ['chime', 'hook', 0.18, 0, 0.42],
  ['boom', 'hook', 'رسالتين', 0, 0.85],
  ['stamp', 'hook', 'قسطين', 0, 0.8],
  ['whoosh', 'sting', 0, 0, 0.5],
  ['stamp', 'sting', 0.18, 0, 0.95],
  ['boom', 'sting', 0.2, 0, 0.7],
  ['logo', 'sting', 0.28, 0, 0.85],
  ['switch', 'who', 'فتح', 0, 0.6],
  ['pop', 'who', 'السيارة', 0, 0.5],
  ['whoosh', 'who', 'وأم', 0, 0.42],
  ['pop', 'who', 'الإيجار', 0, 0.5],
  ['whoosh', 'who', 'وفهد', 0, 0.42],
  ['pop', 'who', 'رسوم', 0, 0.5],
  ['boom', 'twist', 'القسط', 0, 0.65],
  ['coin', 'more', 'كامل', 0, 0.4],
  ['boom', 'more', 'وطاح', 0, 0.78],
  ['stamp', 'more', 'وضاق', 0, 0.72],
  ['boom', 'waste', 'أربعمية', 0, 0.75],
  ['chime', 'waste', 'والنظام', 0, 0.48],
  ['switch', 'reveal', 0, 0, 0.7],
  ['logo', 'reveal', 'زادو', 0, 0.9],
  ['boom', 'reveal', 'زادو', 0, 0.48],
  ['chime', 'features', 'وأول', 0, 0.52],
  ['pop', 'features', 'المتاح', 0, 0.48],
  ['chime', 'features', 'ويذكّرك', 0, 0.62],
  ['chime', 'cta', 'زاد', 0, 0.8],
  ['pop', 'cta', 'حمّله', 0, 0.5],
  ['stamp', 'cta', 'أي', 0, 0.6],
  ['logo', 'outro', 'بيت', 0, 0.9],
  ['stamp', 'outro', 'والحلقة', 0, 0.75],
  ['stamp', 'outro', 'ومحد', 0, 0.85],
];

const TRANS = ['who', 'twist', 'more', 'waste', 'features', 'family', 'cta', 'outro'];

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

const bugs = [
  [0, by.sting.from],
  [by.sting.from + STING_DUR, by.cta.from + (EDIT.cuts.cta.find((x) => x.id === '4j2')?.s ?? 3)],
  [by.outro.from, cur],
];

const Episode4Video = () => (
  <AbsoluteFill style={{background: C.night}}>
    <style>{`@font-face{font-family:Alex;src:url(${staticFile('f/alex.ttf')});font-weight:100 900}@font-face{font-family:Rakkas;src:url(${staticFile('f/rakkas.ttf')})}`}</style>
    {TL.map((l) => {
      const Comp = SCENES[l.id];
      const a = F(l.from);
      const z = F(l.from + l.d);
      return (
        <Sequence key={l.id} name={l.id} from={a} durationInFrames={Math.max(1, z - a)}>
          <Comp at={l.at} d={l.d} />
          {l.words ? <Audio src={staticFile(`v_ep4/${l.id}.wav`)} /> : null}
        </Sequence>
      );
    })}
    {TRANS.map((id) => (
      <Sequence key={id} name={`trans_${id}`} from={F(by[id].from) - 7} durationInFrames={15}>
        <Sweep />
        <Audio src={staticFile('s/paper.wav')} volume={0.42} />
      </Sequence>
    ))}
    {bugs.map(([a, b]) => (
      <Sequence key={a} from={F(a)} durationInFrames={Math.max(1, F(b) - F(a))}>
        <Bug1 />
      </Sequence>
    ))}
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
      <Sequence key={j} name={n} from={Math.max(0, F(abs(id, w, k)))}>
        <Audio src={staticFile(`s/${n}.wav`)} volume={v * 0.75} />
      </Sequence>
    ))}
  </AbsoluteFill>
);

registerRoot(() => (
  <Composition id="ep4" component={Episode4Video} durationInFrames={TOTAL} fps={30} width={1080} height={1920} />
));

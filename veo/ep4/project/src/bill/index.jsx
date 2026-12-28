import React from 'react';
import {AbsoluteFill, Img, Sequence, Html5Audio as Audio, staticFile, useCurrentFrame, interpolate, registerRoot, Composition} from 'remotion';
import * as N from './film';
import {cl} from '../ep4/kit4';
import {Defs, Wipe, P} from './paper';
import VO from './vo.json';

const FPS = 30;
const F = (s) => Math.round(s * FPS);
const norm = (w) => w.replace(/[^\u0621-\u064A]/g, '');

const gap = 0.12;
const tail = {hook: 0.3, same: 0.6, why: 0.45, calc: 1.6, gran: 0.4, zad: 0.7, cta: 1.6};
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
const r0 = by.zad.from;

const SCENES = {hook: N.Hook, same: N.Same, why: N.Why, calc: N.Calc, gran: N.Granny, zad: N.Zad, cta: N.Cta};

// [الصوت، المشهد، الكلمة، إزاحة، المستوى]
const SFX = [
  ['paper', 'hook', 0, 0, 0.8],
  ['boom', 'hook', 'أغلى', -0.05, 0.7],
  ['stamp', 'hook', 'أغلى', 0, 0.9],
  ['whoosh', 'hook', 'وأنت', -0.1, 0.5],
  ['pop', 'hook', 'لمبة', 0, 0.6],
  ['paper', 'same', 'كانت', 0, 0.6],
  ['whoosh', 'same', 'وصارت', -0.1, 0.5],
  ['paper', 'same', 'وصارت', 0.2, 0.8],
  ['stamp', 'same', 6.68, 0, 0.9],
  ['pop', 'why', 'شيئين', 0, 0.7],
  ['paper', 'why', 'سعر', 0, 0.5],
  ['stamp', 'why', 'واحد', 0, 0.9],
  ['paper', 'why', 'ورسم', 0, 0.6],
  ['stamp', 'why', 'سبعين', 0, 0.8],
  ['paper', 'calc', 'استهلاكك', 0, 0.6],
  ['paper', 'calc', 'زائد', 0, 0.6],
  ['paper', 'calc', 'وفوقها', 0, 0.6],
  ['coin', 'calc', 'الضريبة', 0.35, 0.8],
  ['pop', 'gran', 0, 0, 0.6],
  ['stamp', 'gran', 'حسبت', -0.2, 0.9],
  ['whoosh', 'zad', 0, 0.2, 0.5],
  ['chime', 'zad', 0, 0.75, 0.8],
  ['pop', 'cta', 'كم', 0, 0.6],
  ['stamp', 'cta', 'فاتورة', 0, 0.8],
  ['logo', 'cta', 'عندكم', 0.3, 0.8],
];

const TRANS = ['same', 'why', 'calc', 'gran', 'zad', 'cta'];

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
          textShadow: '0 3px 5px #000, 0 0 10px #000c, 0 0 24px #000b', background: '#0d2a22c9', padding: '4px 0 12px',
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

const BillFilm = () => (
  <AbsoluteFill style={{background: P.night}}>
    <style>{`@font-face{font-family:Alex;src:url(${staticFile('f/alex.ttf')});font-weight:100 900}@font-face{font-family:Rakkas;src:url(${staticFile('f/rakkas.ttf')})}`}</style>
    <Defs />
    {TL.map((l) => {
      const Comp = SCENES[l.id];
      const a = F(l.from);
      const z = F(l.from + l.d);
      return (
        <Sequence key={l.id} name={l.id} from={a} durationInFrames={Math.max(1, z - a)}>
          <Comp at={l.at} d={l.d} />
          {l.words ? <Audio src={staticFile(`v_bill/${l.id}.wav`)} /> : null}
        </Sequence>
      );
    })}
    {TRANS.map((id) => (
      <Sequence key={id} name={`trans_${id}`} from={F(by[id].from) - 9} durationInFrames={20}>
        <Wipe />
        <Audio src={staticFile('s/paper.wav')} volume={0.42} />
      </Sequence>
    ))}
    <Captions />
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
  <Composition id="bill" component={BillFilm} durationInFrames={TOTAL} fps={30} width={1080} height={1920} />
));

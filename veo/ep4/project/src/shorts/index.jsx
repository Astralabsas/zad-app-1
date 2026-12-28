import React from 'react';
import {AbsoluteFill, Img, Sequence, Html5Audio as Audio, staticFile, useCurrentFrame, interpolate, registerRoot, Composition} from 'remotion';
import {S1, S2, S3, S4} from './films';
import {cl} from '../ep4/kit4';
import {Defs, Wipe, P} from '../bill/paper';
import V1 from './s1.json';
import V2 from './s2.json';
import V3 from './s3.json';
import V4 from './s4.json';

const FPS = 30;
const F = (s) => Math.round(s * FPS);
const norm = (w) => w.replace(/[^\u0621-\u064A]/g, '');

const FILMS = {
  s1: [V1, S1, {hook: 0.35, stat: 0.5, gap: 0.6, gran: 0.45, zad: 0.6, cta: 1.5}, [
    ['pop', 'hook', 0, 0, 0.7], ['stamp', 'hook', 'وسعرين', 0, 0.9], ['pop', 'hook', 'دفع', 0, 0.6], ['pop', 'hook', 'أرخص', -0.5, 0.6],
    ['paper', 'stat', 'الأرخص', 0, 0.7], ['paper', 'stat', 'والأغلى', 0, 0.7], ['stamp', 'stat', 'خمسمية', 0.7, 0.8],
    ['boom', 'gap', 0, 0, 0.7], ['stamp', 'gap', 0, 0.95, 0.8], ['pop', 'gap', 'على', 0, 0.6],
    ['stamp', 'gran', 'يدفع', 0, 0.9], ['chime', 'zad', 'الأرخص', -0.1, 0.7], ['stamp', 'cta', 'يفرق', 0, 0.7], ['logo', 'cta', 'لمحل', 0.3, 0.8]]],
  s2: [V2, S2, {hook: 0.35, answers: 0.45, gran: 0.4, zad: 0.6, cta: 1.4}, [
    ['pop', 'hook', 0, 0, 0.7], ['stamp', 'hook', 'اليوم', -0.1, 0.8], ['pop', 'answers', 0, 0, 0.6], ['pop', 'answers', 1.63, 0, 0.6],
    ['whoosh', 'answers', 'تسوي', 0, 0.6], ['stamp', 'answers', 'مو', 0, 0.95], ['stamp', 'gran', 'ياكل', 0, 0.9], ['chime', 'zad', 'طبخة', 0, 0.7], ['stamp', 'cta', 1.5, 0, 0.7], ['logo', 'cta', 2.2, 0, 0.8]]],
  s3: [V3, S3, {hook: 0.4, count: 0.5, gran: 0.4, zad: 0.5, cta: 1.9}, [
    ['whoosh', 'hook', 0, 0, 0.6], ['stamp', 'hook', 'بعد', -0.1, 0.9], ['coin', 'count', 'وصلت', 0, 0.8], ['coin', 'count', 2.25, 0, 0.8], ['coin', 'count', 'وصلنا', 0, 0.8],
    ['stamp', 'count', 'وصلت', 0, 0.6], ['stamp', 'count', 2.25, 0, 0.6], ['stamp', 'count', 'وصلنا', 0, 0.8], ['whoosh', 'gran', 'سلّم', 0, 0.6], ['stamp', 'gran', 'سلّم', 0, 0.8], ['chime', 'zad', 'التزامات', 0, 0.7], ['stamp', 'cta', 'الراتب', -0.1, 0.7], ['logo', 'cta', 1.5, 0, 0.8]]],
  s4: [V4, S4, {hook: 0.45, zad: 0.6, food: 0.5, price: 0.6, cta: 1.9}, [
    ['pop', 'hook', 'تشوفون', 0, 0.6], ['pop', 'hook', 'زادو', 0, 0.6], ['stamp', 'hook', 'إيش', 0, 0.9], ['chime', 'zad', 'المتاح', 0, 0.7],
    ['chime', 'food', 'طبخة', 0, 0.7], ['chime', 'price', 'أسعار', 0, 0.7], ['stamp', 'cta', 'إيش', 0, 0.7], ['logo', 'cta', 'تخليه', 0, 0.8]]],
};

const make = (id, [VO, SCENES, tail, SFX]) => {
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
const r0 = by.zad.from;



const TRANS = VO.slice(1).map((x) => x.id);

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

const Film = () => (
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
          {l.words ? <Audio src={staticFile(`v_${id}/${l.id}.wav`)} /> : null}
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


return {id, Film, TOTAL};
};

const ALL = Object.entries(FILMS).map(([id, f]) => make(id, f));
registerRoot(() => ALL.map(({id, Film, TOTAL}) => <Composition key={id} id={id} component={Film} durationInFrames={TOTAL} fps={30} width={1080} height={1920} />));

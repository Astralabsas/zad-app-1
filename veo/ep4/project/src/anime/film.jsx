// «آخر قطرة»: the anime short, 33 s at 24 frames a second. The times are the cut list the score is written to (veo/anime/score.py CUT).
import React from 'react';
import {AbsoluteFill, Img, OffthreadVideo, Sequence, Html5Audio as Audio, staticFile, useCurrentFrame, interpolate, random} from 'remotion';
import {cl, useT, lerp, Dust, Logo} from '../ep4/kit4';
import SRC from './src.json';

export const FPS = 24;
export const LEN = 33;
const F = (s) => Math.round(s * FPS);
const file = (x) => staticFile(`anime/${x}`);

// One painted shot with a slow camera: [x%, y%, zoom] at its start and its end. `inn` dissolves it over the shot before.
const Shot = ({src, d, from, to, inn = 0, shake = 0, grade, children}) => {
  const t = useT();
  const p = interpolate(t, [0, d], [0, 1], cl);
  const e = p * p * (3 - 2 * p) * 0.55 + p * 0.45; // never quite still at the ends: shots cut on movement
  const [x, y, z] = from.map((a, i) => a + (to[i] - a) * e);
  const s = typeof shake === 'function' ? shake(t) : shake;
  const jx = s * (Math.sin(t * 41) + Math.sin(t * 67 + 2)) * 0.5;
  const jy = s * (Math.sin(t * 53 + 1) + Math.sin(t * 71)) * 0.5;
  const pic = {width: '100%', height: '100%', objectFit: 'cover'};
  return (
    <AbsoluteFill style={{opacity: inn ? lerp(t, 0, inn, 0, 1) : 1, overflow: 'hidden', filter: grade}}>
      <AbsoluteFill style={{transform: `translate(${x + jx}%, ${y + jy}%) scale(${z})`}}>
        {src.endsWith('.mp4') ? <OffthreadVideo muted src={file(src)} style={pic} /> : <Img src={file(src)} style={pic} />}
        {children}
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

// Flying sand: thin streaks that run with the wind, two depths
const Sand = ({n = 90, speed = 1, tilt = 5, color = '#ffe2b8', k = 1}) => {
  const t = useT();
  return (
    <svg width="1080" height="1920" style={{position: 'absolute', transform: `rotate(${tilt}deg) scale(1.15)`, opacity: k}}>
      {Array.from({length: n}, (_, i) => {
        const near = i % 5 === 0;
        const v = (near ? 2600 : 1300) * speed * (0.7 + 0.6 * random(`v${i}`));
        const len = (near ? 220 : 90) * (0.6 + random(`l${i}`)) * Math.min(1.6, speed + 0.3);
        const x = ((random(`x${i}`) * 1600 + t * v) % 1600) - 300;
        const y = random(`y${i}`) * 1920 + Math.sin(t * 2 + i) * 14;
        return <line key={i} x1={x} x2={x + len} y1={y} y2={y} stroke={color} strokeWidth={near ? 4 : 1.8} strokeLinecap="round" opacity={(near ? 0.34 : 0.5) * (0.4 + 0.6 * random(`o${i}`))} />;
      })}
    </svg>
  );
};

// Soft banks of dust that roll past in front
const Bank = ({n = 5, speed = 1, color = '#d98b4f', k = 0.5, y0 = 300, y1 = 1900}) => {
  const t = useT();
  return (
    <AbsoluteFill style={{opacity: k}}>
      {Array.from({length: n}, (_, i) => {
        const w = 900 + 700 * random(`w${i}`);
        const x = ((random(`bx${i}`) * 2800 + t * speed * (260 + 240 * random(`bv${i}`))) % 2800) - 1500;
        return <div key={i} style={{position: 'absolute', left: x, top: y0 + (y1 - y0) * random(`by${i}`) - 220, width: w, height: 440, background: `radial-gradient(closest-side, ${color}, transparent)`}} />;
      })}
    </AbsoluteFill>
  );
};

// A light that opens from one point of the picture (x, y in % of it)
const Bloom = ({s, d, x, y, r = 900, color = '#c8ff9a', peak = 0.9}) => {
  const t = useT();
  if (t < s || t > s + d) return null;
  const p = (t - s) / d;
  return <AbsoluteFill style={{mixBlendMode: 'screen', opacity: peak * Math.sin(Math.PI * Math.min(1, p * 1.25 + 0.12)) ** 1.2, background: `radial-gradient(circle ${r * (0.25 + 0.75 * Math.sqrt(p))}px at ${x}% ${y}%, ${color}, transparent)`}} />;
};

// A thread of light that grows along a curve (points in % of the picture) and then keeps glimmering
const Thread = ({path, s, d = 1.3, w = 1}) => {
  const t = useT();
  const p = lerp(t, s, s + d, 0, 1);
  if (!p) return null;
  const line = {d: path, pathLength: 1, fill: 'none', strokeDasharray: `${p} 2`, strokeLinecap: 'round'};
  const g = 0.85 + 0.15 * Math.sin(t * 5 + s * 9);
  return (
    <g style={{mixBlendMode: 'screen'}}>
      <path {...line} stroke="#4dff8f" strokeWidth={3.2 * w} opacity={0.14 * g} />
      <path {...line} stroke="#7dffae" strokeWidth={1.5 * w} opacity={0.35 * g} />
      <path {...line} stroke="#eaffdf" strokeWidth={0.42 * w} opacity={0.95} />
      <path {...line} strokeDasharray="0.012 0.13" strokeDashoffset={-t * 0.5} stroke="#fff" strokeWidth={0.8 * w} opacity={p < 1 ? 0 : 0.9} />
    </g>
  );
};
const Threads = ({list}) => (
  <svg viewBox="0 0 90 160" width="1080" height="1920" style={{position: 'absolute', inset: 0}}>
    {list.map((x, i) => <Thread key={i} {...x} />)}
  </svg>
);

// The words: few and quiet, in the sky above the heads, clear of the buttons TikTok and Instagram put at the bottom
const Line = ({a, b, y = 250, size = 66, children}) => {
  const t = useT();
  if (t < a || t > b) return null;
  const p = lerp(t, a, a + 0.55, 0, 1);
  return (
    <div style={{position: 'absolute', left: 80, right: 80, top: y + (1 - p) * 20, opacity: Math.min(p, lerp(t, b - 0.35, b, 1, 0)), filter: p < 1 ? `blur(${(1 - p) * 7}px)` : undefined, direction: 'rtl', textAlign: 'center', fontFamily: 'Alex', fontWeight: 700, fontSize: size, lineHeight: 1.35, color: '#fffaf0', textShadow: '0 2px 5px #000b, 0 0 28px #000a, 0 0 60px #0007'}}>
      {children}
    </div>
  );
};

const Title = ({a, b}) => {
  const t = useT();
  if (t < a || t > b) return null;
  const p = lerp(t, a, a + 0.9, 0, 1);
  return (
    <div style={{position: 'absolute', left: 0, right: 0, top: 1210, textAlign: 'center', direction: 'rtl', fontFamily: 'Rakkas', fontSize: 230, lineHeight: 1.1, color: '#fff6e0', opacity: Math.min(p, lerp(t, b - 0.3, b, 1, 0)), transform: `scale(${1.1 - 0.1 * p})`, filter: p < 1 ? `blur(${(1 - p) * 14}px)` : undefined, textShadow: '0 6px 30px #0009, 0 0 90px #ffd98a88'}}>
      آخر قطرة
    </div>
  );
};

// The last card: the app's real shopping list, one line from each of the three, and a thread of light into each line
const ROWS = [780, 1025, 1270]; // the middle of each line on the screen
const End = () => {
  const t = useT();
  const p = lerp(t, 0.35, 1.05, 0, 1);
  const q = lerp(t, 0.65, 1.2, 0, 1); // the voice says «زاد» at 0.7, «بيت واحد» at 1.6, «على نفس الصفحة» at 2.75
  return (
    <AbsoluteFill>
      <AbsoluteFill style={{background: 'radial-gradient(ellipse 90% 70% at 50% 42%, #1d6a48cc, #0b3323f2 62%, #05150ff8)', opacity: lerp(t, 0, 0.8, 0, 1)}} />
      <Dust n={34} seed={11} />
      <div style={{position: 'absolute', left: 90, top: 650 + (1 - p) * 420, width: 900, height: 740, opacity: p, borderRadius: 54, overflow: 'hidden', transform: `perspective(1800px) rotateX(${(1 - p) * 24}deg) scale(${lerp(t, 1, 5, 0.985, 1.02)})`, boxShadow: '0 0 0 9px #7ae3b6, 0 0 120px #7ae3b655, 0 60px 120px #000b'}}>
        <Img src={staticFile('app/shopping_home.png')} style={{width: 1379, position: 'absolute', left: -415, top: -2324}} />
        {ROWS.map((y, i) => {
          const g = lerp(t, 1.45 + i * 0.3, 1.75 + i * 0.3, 0, 1) * lerp(t, 2.5 + i * 0.1, 3.3 + i * 0.1, 1, 0.35);
          return <div key={i} style={{position: 'absolute', left: 16, right: 16, top: y - 650 - 110, height: 220, borderRadius: 40, opacity: g, boxShadow: 'inset 0 0 0 5px #35c98a, inset 0 0 60px #7ae3b677'}} />;
        })}
      </div>
      <Threads list={ROWS.map((y, i) => ({s: 0.95 + i * 0.3, d: 0.75, path: [`M -4 ${30 + i * 8} C 10 ${44 + i * 8}, -6 ${y / 12 - 12}, 8.2 ${y / 12}`, `M 94 ${46 + i * 6} C 78 ${60 + i * 4}, 98 ${y / 12 - 8}, 81.8 ${y / 12}`, `M -4 ${138 + i} C 12 ${136}, -6 ${y / 12 + 12}, 8.2 ${y / 12}`][i]}))} />
      <Img src={file('sprout.png')} style={{position: 'absolute', left: 540 - 190, top: 451 + (1 - p) * 420, width: 380, opacity: p, transformOrigin: '49% 100%', transform: `rotate(${2.2 * Math.sin(t * 2.1)}deg) scale(${lerp(t, 0.9, 1.5, 0.6, 1)})`, filter: 'drop-shadow(0 0 34px #c8ff9a88)'}} />
      <Line a={1.5} b={9} y={170} size={124}>بيت واحد</Line>
      <Line a={2.65} b={9} y={332} size={78}>على نفس الصفحة</Line>
      <div style={{position: 'absolute', left: 0, right: 0, top: 1428, opacity: q, transform: `translateY(${(1 - q) * 24}px)`, display: 'flex', justifyContent: 'center', alignItems: 'center', gap: 26, direction: 'rtl'}}>
        <div style={{width: 118, height: 118, borderRadius: 32, background: '#fcf9f0', display: 'grid', placeItems: 'center'}}><Logo w={98} /></div>
        <div style={{fontFamily: 'Alex', color: '#fcf9f0', fontWeight: 800, fontSize: 54, lineHeight: 1.25}}>زاد<div style={{fontWeight: 500, fontSize: 38, opacity: 0.85}}>على Google Play</div></div>
      </div>
    </AbsoluteFill>
  );
};

const GRAIN = `url("data:image/svg+xml;utf8,${encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="300" height="300"><filter id="n"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="2" stitchTiles="stitch"/><feColorMatrix values="0 0 0 0 .5 0 0 0 0 .5 0 0 0 0 .5 1.2 0 0 0 -.25"/></filter><rect width="300" height="300" filter="url(#n)"/></svg>')}")`;
const Finish = () => {
  const f = Math.floor(useCurrentFrame() / 2); // the grain changes on twos, like the drawings
  return (
    <>
      <AbsoluteFill style={{background: 'radial-gradient(ellipse 78% 72% at 50% 48%, transparent 55%, #1a0c0666)'}} />
      <AbsoluteFill style={{backgroundImage: GRAIN, backgroundPosition: `${(f * 97) % 300}px ${(f * 61) % 300}px`, mixBlendMode: 'overlay', opacity: 0.22}} />
    </>
  );
};

const over = 0.6; // how long a dissolve is
// id, in, out, camera from, camera to, dissolve in?
const CUTS = [
  ['eye', 0, 3, [0, 1, 1.16], [0, -1, 1.04]],
  ['storm', 3, 7, [2, 1, 1.1], [-2, -1, 1.2]],
  ['find', 7, 10, [0, 2, 1.04], [0, -5, 1.2], over],
  ['drop', 10, 13, [3, 3, 1.06], [7, -6, 1.26]],
  ['before', 13, 14.6, [0, 2, 1.04], [0, 4, 1.1]],
  ['rise', 14.6, 18, [0, 7, 1.18], [0, 1, 1.03]],
  ['threads', 18, 22, [0, 0, 1.03], [0, 2, 1.14], over],
  ['house', 22, 25, [0, 0, 1.02], [0, -2, 1.12], over], // the flight into the house (c7) is one take over both of these
  ['home', 25, 28, [0, -3, 1.2], [0, 0, 1.03], over],
];

const FX = {
  eye: () => <><Bank k={0.3} speed={0.5} /><Sand n={40} speed={0.35} k={0.6} /></>,
  storm: () => <><Bank k={0.62} speed={2.2} n={7} /><Sand n={150} speed={1.25} /></>,
  find: () => <Dust n={30} seed={3} color="#ffe9b0" />,
  drop: () => <><Dust n={24} seed={5} color="#ffe9b0" /><Bloom s={1.5} d={1.5} {...SRC.at.drop} r={1100} /></>,
  before: () => <><Bloom s={0.1} d={1.5} {...SRC.at.rise} r={1300} /><Bank k={0.5} speed={1.2} y0={1100} /></>,
  rise: () => <><Bank k={0.55} speed={0.9} n={6} y0={1000} color="#f0c98a" /><Dust n={40} seed={8} color="#fff0b8" /></>,
  threads: () => <><Threads list={SRC.at.threads} /><Dust n={30} seed={2} color="#a8ffc8" /></>,
  house: () => <Dust n={24} seed={6} color="#a8ffc8" />,
  home: () => <Dust n={22} seed={7} color="#ffd98a" />,
};

export const Film = () => (
  <AbsoluteFill style={{background: '#05150f'}}>
    <style>{`@font-face{font-family:Alex;src:url(${staticFile('f/alex.ttf')});font-weight:100 900}@font-face{font-family:Rakkas;src:url(${staticFile('f/rakkas.ttf')})}`}</style>
    {CUTS.map(([id, a, b, from, to, inn], i) => {
      const tail = CUTS[i + 1]?.[5] ?? (i === CUTS.length - 1 ? 5 : 0); // stays under the dissolve that follows; the last one stays under the end card
      const Fx = FX[id];
      return (
        <Sequence key={id} name={id} from={F(a)} durationInFrames={F(b + tail) - F(a)}>
          <Shot src={SRC.shots[id]} d={b + tail - a} from={from} to={to} inn={inn} shake={id === 'storm' ? 0.35 : id === 'before' ? (t) => 0.25 + t * 0.5 : id === 'rise' ? (t) => 0.9 * Math.exp(-t * 1.6) : 0} />
          <Fx />
        </Sequence>
      );
    })}
    <Sequence name="end" from={F(28)}><End /></Sequence>
    <Finish />
    <Title a={11.75} b={13} />
    <Line a={0.35} b={2.8}>نايم من سنين...<br />وش اللي صحّاه؟</Line>
    <Line a={3.5} b={6.7}>العاصفة فرّقت أهلها</Line>
    <Line a={7.6} b={9.8}>ما بقي لها إلا هذي</Line>
    <Line a={18.7} b={21.7}>خيط واحد يوصل لكل واحد فيهم</Line>
    <Audio src={file('score.wav')} volume={(f) => interpolate(f / FPS, [28.5, 28.8, 31.9, 32.4], [1, 0.5, 0.5, 1], cl)} />
    <Sequence from={F(28.7)}><Audio src={file('slogan.wav')} /></Sequence>
  </AbsoluteFill>
);

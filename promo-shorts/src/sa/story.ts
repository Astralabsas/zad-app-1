// «المكيّف في أغسطس»: التوقيت والتمثيل واللقطات. أرقام بس؛ الرسم في Scene.tsx.
import rows from './lines.json';
import voiceData from './voice.json';
import type {Line, Who as BaseWho} from '../3d/script';
import type {Beat, HandPose, Word} from '../diorama/rig';

export const FPS = 30;
export const VOICE = voiceData as Record<string, number[]>;
export type Id = 'dad' | 'mom' | 'teta' | 'lulu' | 'mishal' | 'fanni';
export type Who = Id | 'zado';

/** سكوت فيه حركة، بعد الجملة دي */
const PAUSE: Record<string, number> = {a04: 1.5, a05: 0.5, a07: 0.4, a13: 11.4, a14: 0.4, a17: 0.7, a19: 1.7, a20: 3.2};
const GAP = 0.22;

let at = 0.9;
export const LINES = rows.map((r) => {
  // «..» لوحدها وقفة مش كلمة
  const words = r.text.split(' ').filter((w) => w !== '..');
  const length = VOICE[r.id] ? VOICE[r.id].length / 60 : 0.35 + words.length * 0.36;
  const start = at;
  const end = start + length;
  at = end + GAP + (PAUSE[r.id] ?? 0);
  return {id: r.id, who: r.who as unknown as BaseWho, start, end, words, hot: words.length - 1} satisfies Line;
});
export const SECONDS = LINES[LINES.length - 1].end + PAUSE.a20;
export const line = (id: string) => LINES.find((l) => l.id === id)!;
export const whoOf = (l: Line) => l.who as unknown as Who;

/** المونتاج: بعد «اكتبوها» بنص ثانية ونظرة العيلة */
const LOOK = line('a13').end + 0.15;
export const ARRIVE = LOOK + 1.8;
export const FIX = ARRIVE + 3;
export const AC_ON = FIX + 3;

export type SetName = 'majlis' | 'door';
/** [س، ع (عمق)، اتجاه الوش] */
export type Spot = [number, number, -1 | 0 | 1];
export type Shot = {
  from: number;
  set: SetName;
  cast: Partial<Record<Id, Spot>>;
  /** [س، ع، الحجم] */
  zado?: [number, number, number];
  /** [س، ع، بُعد الكاميرا، ارتفاع نقطة النظر] */
  cam: [number, number, number, number];
  card?: CardName;
  /** دخلة من الشمال */
  enter?: Id;
  /** مروحة الجدة */
  fan?: boolean;
  notebook?: 'blank' | 'flipped' | 'writing';
  /** زادو بينط من على المكيّف */
  hop?: boolean;
  /** شماغ أبو فهد طاير */
  wind?: boolean;
  ladder?: boolean;
  toolbox?: boolean;
};
export type CardName = 'warranty' | 'next' | 'end';

const cut = (id: string, after = false) => (after ? line(id).end + 0.15 : line(id).start - 0.14);

const PARENTS: Shot['cast'] = {mom: [-0.6, -0.75, 1], dad: [0.6, -0.7, -1]};
const FAMILY: Shot['cast'] = {teta: [-0.86, -0.65, 1], mom: [-0.3, -1.05, 1], dad: [0.32, -0.95, -1], lulu: [0.86, -0.55, -1]};
const NEIGHBOUR: Shot['cast'] = {mishal: [-0.38, -0.8, 1], lulu: [0.52, -0.55, -1]};

export const SHOTS: Shot[] = [
  {from: 0, set: 'majlis', cast: {dad: [0, -0.7, 0]}, cam: [0, -0.7, 5.6, 1.42], enter: 'dad'},
  {from: cut('a02'), set: 'majlis', cast: {mom: [0, -0.8, 0]}, cam: [0, -0.8, 4.4, 1.3]},
  {from: cut('a03'), set: 'majlis', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.75, 4.4, 1.15], fan: true},
  {from: cut('a04'), set: 'majlis', cast: {lulu: [0, -0.6, 0]}, cam: [0, -0.6, 4.4, 0.98]},
  {from: cut('a04', true), set: 'majlis', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.75, 3.2, 1.38], fan: true},
  {from: cut('a05'), set: 'majlis', cast: {dad: [0, -0.7, 0]}, cam: [0, -0.7, 4.5, 1.3]},
  {from: cut('a06'), set: 'door', cast: {mishal: [0, -0.9, 0]}, cam: [0, -0.9, 4.9, 1.18], notebook: 'blank'},
  {from: cut('a07'), set: 'majlis', cast: {mom: [0, -0.8, 0]}, cam: [0, -0.8, 3.7, 1.36]},
  {from: cut('a08'), set: 'majlis', cast: PARENTS, zado: [0, 0.55, 0.62], cam: [0, -0.2, 6.6, 1.32], hop: true},
  {from: cut('a09'), set: 'majlis', cast: {dad: [0, -0.7, 0]}, cam: [0, -0.7, 3.5, 1.38]},
  {from: cut('a10'), set: 'majlis', cast: PARENTS, zado: [0, 0.55, 0.6], cam: [0, -0.4, 6.9, 0.72], card: 'warranty'},
  {from: cut('a11'), set: 'majlis', cast: {mom: [0, -0.8, 0]}, cam: [0, -0.8, 4.2, 1.3]},
  {from: cut('a12'), set: 'majlis', cast: {dad: [0, -0.7, 0]}, cam: [0, -0.7, 4.2, 1.28]},
  {from: cut('a13'), set: 'majlis', cast: {teta: [0, -0.75, 0]}, cam: [0, -0.75, 3.9, 1.24], fan: true},
  {from: LOOK, set: 'majlis', cast: FAMILY, cam: [0, -0.8, 7.5, 1.15]},
  {from: ARRIVE, set: 'door', cast: {fanni: [0, -0.85, 0]}, cam: [0, -0.85, 5.2, 1.1], enter: 'fanni', toolbox: true},
  {from: FIX, set: 'majlis', cast: {fanni: [-0.25, -1.45, 1]}, cam: [0, -1.4, 5.4, 1.6], ladder: true},
  {from: AC_ON, set: 'majlis', cast: {dad: [0, -0.7, 0]}, cam: [0.05, -0.7, 5.4, 1.4], wind: true},
  {from: cut('a14'), set: 'majlis', cast: PARENTS, zado: [0, 0.55, 0.6], cam: [0, -0.4, 6.9, 0.72], card: 'next'},
  {from: cut('a15'), set: 'door', cast: {mishal: [0, -0.9, 0]}, cam: [0, -0.9, 4.4, 1.18], notebook: 'writing'},
  {from: cut('a16'), set: 'door', cast: NEIGHBOUR, cam: [0.05, -0.7, 5.8, 1.05], notebook: 'flipped'},
  {from: cut('a17'), set: 'door', cast: {mishal: [0, -0.9, 0]}, cam: [0, -0.9, 3.9, 1.24], notebook: 'flipped'},
  {from: cut('a18'), set: 'door', cast: {mishal: [-0.4, -1.0, 1]}, zado: [0.34, 0.4, 0.68], cam: [0.02, -0.2, 5.8, 0.98], notebook: 'flipped'},
  {from: cut('a19'), set: 'majlis', cast: {dad: [0, -0.7, 0]}, cam: [0, -0.7, 4.3, 1.28]},
  {from: cut('a19', true), set: 'majlis', cast: FAMILY, cam: [0, -0.8, 7.5, 1.15]},
  {from: cut('a20'), set: 'majlis', cast: FAMILY, zado: [0, 0.6, 0.62], cam: [0, -0.4, 7.8, 0.95]},
  {from: cut('a20', true), set: 'majlis', cast: FAMILY, zado: [0, 0.6, 0.62], cam: [0, -0.4, 8.2, 0.78], card: 'end'},
];

export const shotAt = (t: number) => {
  let i = 0;
  while (i + 1 < SHOTS.length && t >= SHOTS[i + 1].from) i++;
  return {shot: SHOTS[i], end: SHOTS[i + 1]?.from ?? SECONDS};
};

const f = (s: number) => Math.round(s * FPS);

/** [وش المتكلم، إيده، وشوش اللي بيسمعوا] */
const ACT: Record<string, [string, HandPose, Partial<Record<Id, string>>?]> = {
  a01: ['overwhelmed', 'up'],
  a02: ['vexed', 'hip'],
  a03: ['content', 'palm'],
  a04: ['smirk', 'shrug'],
  a05: ['smug', 'up'],
  a06: ['smile', 'palm'],
  a07: ['deadpan', 'palm'],
  a08: ['grin', 'rest', {mom: 'awe', dad: 'shock'}],
  a09: ['delighted', 'shrug'],
  a10: ['grin', 'rest', {mom: 'content', dad: 'awe'}],
  a11: ['smug', 'hip'],
  a12: ['sheepish', 'chin'],
  a13: ['smug', 'palm'],
  a14: ['grin', 'rest', {mom: 'delighted', dad: 'relief'}],
  a15: ['sheepish', 'palm'],
  a16: ['deadpan', 'point', {mishal: 'puzzled'}],
  a17: ['determined', 'palm'],
  a18: ['grin', 'rest', {mishal: 'awe'}],
  a19: ['laugh', 'up'],
  a20: ['grin', 'rest', {teta: 'delighted', mom: 'smile', dad: 'grin', lulu: 'delighted'}],
};

/** ردود فعل في السكوت: [الزمن، مين، الوش، بيبص فين] */
const REACT: [number, Id, string, number][] = [
  [0.1, 'dad', 'tired', 0],
  [line('a04').end + 0.15, 'teta', 'unamused', 0.8],
  [LOOK, 'teta', 'smug', 0],
  [LOOK, 'mom', 'smirk', -0.8],
  [LOOK, 'dad', 'awe', -0.8],
  [LOOK, 'lulu', 'grin', -0.8],
  [ARRIVE, 'fanni', 'smile', 0],
  [FIX, 'fanni', 'determined', 0.6],
  [AC_ON, 'dad', 'relief', 0],
  [cut('a19', true), 'teta', 'laugh', 0.4],
  [cut('a19', true), 'mom', 'laugh', 0.4],
  [cut('a19', true), 'dad', 'laugh', 0],
  [cut('a19', true), 'lulu', 'laugh', -0.4],
];

export const acting = (id: Id) => {
  const events: {t: number; beat: Beat; face: [number, any]}[] = [];
  for (const l of LINES) {
    const who = whoOf(l);
    const [expr, pose, others] = ACT[l.id];
    const from = f(l.start - 0.14);
    const {shot} = shotAt(l.start);
    if (who === id) {
      events.push({t: from, beat: {f: from, R: pose, L: pose === 'shrug' ? 'shrug' : 'rest', look: 0, lean: pose === 'point' ? -5 : 0, shoulder: pose === 'shrug' ? 12 : 0}, face: [from, expr]});
      continue;
    }
    const mine = shot.cast[id];
    if (!mine) continue;
    const target = who === 'zado' ? shot.zado?.[0] : shot.cast[who]?.[0];
    events.push({t: from, beat: {f: from, R: 'rest', L: 'rest', lean: 0, shoulder: 0, look: target === undefined ? 0 : Math.sign(target - mine[0]) * 0.8}, face: [from + 6, others?.[id] ?? 'neutral']});
  }
  for (const [t, who, face, look] of REACT) {
    if (who !== id) continue;
    const from = f(t);
    const pose: HandPose = id === 'fanni' && t === FIX ? 'up' : 'rest';
    events.push({t: from, beat: {f: from, R: pose, L: pose, look, lean: 0, shoulder: 0}, face: [from + 2, face]});
  }
  events.sort((a, b) => a.t - b.t);
  const beats: Beat[] = [{f: 0, R: 'rest', L: 'rest', look: 0}, ...events.map((e) => e.beat)];
  const faces: [number, any, number?][] = [[0, id === 'teta' ? 'content' : 'neutral'], ...events.map((e) => e.face)];
  return {beats, faces};
};

export const wordsOf = (who: Who): Word[] =>
  LINES.filter((l) => whoOf(l) === who).flatMap((l) => {
    const len = (l.end - l.start) / l.words.length;
    return l.words.map((_, i): Word => [f(l.start + i * len), f(len), i === l.hot ? 1 : 0.4]);
  });

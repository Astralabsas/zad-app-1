// «الحماة جاية»: التوقيت والتمثيل واللقطات. أرقام بس؛ الرسم في Scene.tsx.
import rows from './lines.json';
import voiceData from './voice.json';
import type {Line, Who as BaseWho} from '../3d/script';
import type {Beat, HandPose, Word} from '../diorama/rig';

export const FPS = 30;
export const VOICE = voiceData as Record<string, number[]>;
export type Id = 'mona' | 'hossam' | 'youssef' | 'hagga';
export type Who = Id | 'zado';

/** سكوت فيه حركة، بعد الجملة دي */
const PAUSE: Record<string, number> = {h05: 2.2, h09: 0.35, h10: 1.4, h11: 0.4, h12: 0.45, h14: 0.9, h16: 0.35, h18: 2.8, h22: 0.3, h23: 0.4, h25: 2.6};
const GAP = 0.22;

let at = 0.5;
export const LINES = rows.map((r) => {
  const words = r.text.split(' ');
  const length = VOICE[r.id] ? VOICE[r.id].length / 60 : 0.35 + words.length * 0.36;
  const start = at;
  const end = start + length;
  at = end + GAP + (PAUSE[r.id] ?? 0);
  return {id: r.id, who: r.who as unknown as BaseWho, start, end, words, hot: words.length - 1} satisfies Line;
});
export const SECONDS = LINES[LINES.length - 1].end + PAUSE.h25;
export const line = (id: string) => LINES.find((l) => l.id === id)!;
export const whoOf = (l: Line) => l.who as unknown as Who;

export type SetName = 'salon' | 'kitchen' | 'market' | 'dining' | 'night';
/** [س، ع (عمق)، اتجاه الوش] */
export type Spot = [number, number, -1 | 0 | 1];
export type Shot = {
  from: number;
  set: SetName;
  noTable?: boolean;
  cast: Partial<Record<Id, Spot>>;
  /** [س، ع، الحجم] */
  zado?: [number, number, number];
  /** [س، ع، بُعد الكاميرا، ارتفاع نقطة النظر] */
  cam: [number, number, number, number];
  phone?: Id[];
  /** ماسك الموبايل قدامه بيقرا */
  reading?: Id;
  card?: CardName;
};
export type CardName = 'photo' | 'recipe' | 'list' | 'pharmacy' | 'dose' | 'end';

const cut = (id: string, after = false) => (after ? line(id).end + 0.15 : line(id).start - 0.14);
const solo = (z = -0.7): [number, number, number, number] => [0, z, 4.3, 1.24];

const KITCHEN: Shot['cast'] = {mona: [-0.45, -0.7, 1], youssef: [0.55, -0.55, -1]};
const TABLE: Shot['cast'] = {hagga: [-0.62, -0.75, 1], mona: [0.18, -0.95, -1], youssef: [0.85, -0.7, -1]};
const NIGHT: Shot['cast'] = {hagga: [-0.75, -0.75, 1], mona: [0.05, -0.95, 0], hossam: [0.82, -0.65, -1]};

export const SHOTS: Shot[] = [
  {from: 0, set: 'salon', cast: {mona: [0, -0.7, 0]}, cam: solo(), phone: ['mona']},
  {from: cut('h02'), set: 'market', cast: {hossam: [0, -0.7, 0]}, cam: solo(), phone: ['hossam']},
  {from: cut('h03'), set: 'salon', cast: {mona: [0, -0.7, 0]}, cam: [0, -0.7, 3.7, 1.34], phone: ['mona']},
  {from: cut('h04'), set: 'kitchen', cast: KITCHEN, cam: [0.1, -0.6, 6.0, 1.15]},
  {from: cut('h05'), set: 'kitchen', cast: KITCHEN, zado: [0.06, 0.7, 0.62], cam: [0.05, 0, 6.2, 0.78]},
  {from: cut('h05', true), set: 'kitchen', cast: {mona: [-0.2, -0.7, 1]}, cam: [-0.1, -0.7, 4.6, 1.2], phone: ['mona'], card: 'photo'},
  {from: cut('h06'), set: 'kitchen', cast: KITCHEN, zado: [0.05, 0.7, 0.62], cam: [0.05, 0, 6.4, 0.7], card: 'recipe'},
  {from: cut('h07'), set: 'kitchen', cast: {mona: [0, -0.7, 0]}, cam: solo()},
  {from: cut('h08'), set: 'kitchen', cast: KITCHEN, zado: [0.05, 0.7, 0.62], cam: [0.05, 0, 6.4, 0.7], card: 'list'},
  {from: cut('h09'), set: 'market', cast: {hossam: [0, -0.7, 0]}, cam: [0, -0.7, 5.2, 0.9], reading: 'hossam', card: 'list'},
  {from: cut('h10'), set: 'kitchen', cast: {mona: [0, -0.7, 0]}, cam: [0, -0.7, 3.4, 1.42]},
  {from: cut('h10', true), set: 'dining', cast: TABLE, cam: [0.05, -0.5, 8.4, 0.98]},
  {from: cut('h11'), set: 'dining', cast: {hagga: [0, -0.75, 0]}, cam: [0, -0.75, 4.3, 1.1]},
  {from: cut('h12'), set: 'dining', cast: {mona: [-0.3, -0.85, 1]}, zado: [0.42, 0.55, 0.55], cam: [0.04, -0.2, 5.6, 0.92]},
  {from: cut('h13'), set: 'dining', cast: {mona: [0, -0.85, 0]}, cam: [0, -0.85, 3.8, 1.16]},
  {from: cut('h14'), set: 'dining', cast: {hagga: [0, -0.75, 0]}, cam: [0, -0.75, 3.8, 1.16]},
  {from: cut('h14', true), set: 'dining', cast: TABLE, cam: [0.05, -0.5, 7.8, 1.0]},
  {from: cut('h15'), set: 'dining', cast: {mona: [0, -0.85, 0]}, cam: [0, -0.85, 3.0, 1.26]},
  {from: cut('h16'), set: 'night', cast: {hagga: [0, -0.75, 0]}, cam: [0, -0.75, 4.2, 1.12]},
  {from: cut('h17'), set: 'night', noTable: true, cast: {hossam: [0, -0.7, 0]}, cam: solo()},
  {from: cut('h18'), set: 'night', cast: NIGHT, zado: [0.02, 0.8, 0.65], cam: [0, 0.1, 7.6, 0.85]},
  {from: cut('h18', true), set: 'night', noTable: true, cast: {hossam: [0, -0.65, 0]}, cam: [0, -0.65, 5.4, 0.85], reading: 'hossam', card: 'pharmacy'},
  {from: cut('h19'), set: 'night', cast: {youssef: [0, -0.6, 0]}, cam: [0, -0.6, 4.3, 1.02]},
  {from: cut('h20'), set: 'night', cast: {hagga: [-0.35, -0.75, 1]}, zado: [0.42, 0.5, 0.55], cam: [0.03, -0.2, 6.0, 0.68], card: 'dose'},
  {from: cut('h21'), set: 'night', cast: {hagga: [0, -0.75, 0]}, cam: [0, -0.75, 3.9, 1.16]},
  {from: cut('h22'), set: 'night', noTable: true, cast: {hossam: [0, -0.7, 0]}, cam: [0, -0.7, 3.3, 1.36]},
  {from: cut('h23'), set: 'night', cast: {hagga: [0, -0.75, 0]}, cam: [0, -0.75, 4.2, 1.12]},
  {from: cut('h24'), set: 'night', cast: {mona: [0, -0.85, 0]}, cam: [0, -0.85, 3.8, 1.16]},
  {from: cut('h25'), set: 'night', cast: NIGHT, zado: [0.02, 0.8, 0.7], cam: [0, 0.1, 8.2, 0.9]},
  {from: cut('h25', true), set: 'night', cast: NIGHT, zado: [0.02, 0.8, 0.7], cam: [0, 0.1, 8.8, 0.82], card: 'end'},
];

export const shotAt = (t: number) => {
  let i = 0;
  while (i + 1 < SHOTS.length && t >= SHOTS[i + 1].from) i++;
  return {shot: SHOTS[i], end: SHOTS[i + 1]?.from ?? SECONDS};
};

const f = (s: number) => Math.round(s * FPS);

/** [وش المتكلم، إيده، وشوش اللي بيسمعوا] */
const ACT: Record<string, [string, HandPose, Partial<Record<Id, string>>?]> = {
  h01: ['shock', 'ear'],
  h02: ['sheepish', 'ear'],
  h03: ['overwhelmed', 'ear'],
  h04: ['deadpan', 'palm', {mona: 'worried'}],
  h05: ['idea', 'rest', {mona: 'awe', youssef: 'awe'}],
  h06: ['grin', 'rest', {mona: 'awe', youssef: 'delighted'}],
  h07: ['worried', 'shrug'],
  h08: ['grin', 'rest', {mona: 'relief', youssef: 'smirk'}],
  h09: ['confused', 'rest'],
  h10: ['smug', 'hip'],
  h11: ['smug', 'up', {mona: 'fake_smile', youssef: 'cringe'}],
  h12: ['grin', 'rest', {mona: 'unamused'}],
  h13: ['deadpan', 'palm'],
  h14: ['smile', 'palm', {mona: 'shock', youssef: 'cringe'}],
  h15: ['terror', 'up'],
  h16: ['unbothered', 'shrug', {mona: 'overwhelmed'}],
  h17: ['alarmed', 'up', {mona: 'tired'}],
  h18: ['determined', 'rest', {hossam: 'awe', mona: 'relief'}],
  h19: ['smirk', 'point'],
  h20: ['grin', 'rest', {hagga: 'delighted'}],
  h21: ['delighted', 'palm'],
  h22: ['vexed', 'point'],
  h23: ['plotting', 'chin'],
  h24: ['tired', 'palm'],
  h25: ['grin', 'rest', {hagga: 'laugh', mona: 'deadpan', hossam: 'laugh'}],
};

export const acting = (id: Id) => {
  const beats: Beat[] = [{f: 0, R: 'rest', L: 'rest', look: 0}];
  const faces: [number, any, number?][] = [[0, id === 'hagga' ? 'content' : 'neutral']];
  for (const l of LINES) {
    const who = whoOf(l);
    const [expr, pose, others] = ACT[l.id];
    const from = f(l.start - 0.14);
    const {shot} = shotAt(l.start);
    if (who === id) {
      beats.push({f: from, R: pose, L: pose === 'shrug' ? 'shrug' : 'rest', look: 0, lean: pose === 'point' ? -5 : 0, shoulder: pose === 'shrug' ? 12 : 0});
      faces.push([from, expr]);
      continue;
    }
    const mine = shot.cast[id];
    if (!mine) continue;
    const target = who === 'zado' ? shot.zado?.[0] : shot.cast[who]?.[0];
    beats.push({f: from, R: 'rest', L: 'rest', lean: 0, shoulder: 0, look: target === undefined ? 0 : Math.sign(target - mine[0]) * 0.8});
    faces.push([from + 6, others?.[id] ?? 'neutral']);
  }
  return {beats, faces};
};

export const wordsOf = (who: Who): Word[] =>
  LINES.filter((l) => whoOf(l) === who).flatMap((l) => {
    const len = (l.end - l.start) / l.words.length;
    return l.words.map((_, i): Word => [f(l.start + i * len), f(len), i === l.hot ? 1 : 0.4]);
  });

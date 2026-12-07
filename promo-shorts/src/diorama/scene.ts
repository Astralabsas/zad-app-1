// أول مشهد من «يوم أبو فهد» بستايل الديوراما: الكلام، والتمثيل، والكاميرا. أرقام بس.
import type {Line, Who} from '../3d/script';
import type {Beat, Word} from './rig';
import voiceData from './voice.json';

export const FPS = 30;
export const VOICE = voiceData as Record<string, number[]>;
const GAP = 0.25;

const SCRIPT: [string, Who, string, number][] = [
  ['m1', 'sara', 'موعد المدرسة عليك الساعة عشرة!', 2],
  ['m2', 'dad', 'وأنا حاجز الورشة عشرة!', 3],
  ['m3', 'teta', 'من أول أقول: اكتبوها.', 3],
  ['m4', 'zado', 'لحظة! موعدين لك في نفس الساعة.', 1],
  ['m5', 'zado', 'سجّلوا مواعيدكم في «زاد»، وينبهكم لو تعارضت.', 3],
];

let at = 0.3;
export const LINES: Line[] = SCRIPT.map(([id, who, text, hot]) => {
  const start = at;
  const end = start + VOICE[id].length / 60;
  at = end + GAP;
  return {id, who, start, end, words: text.split(' '), hot};
});
export const SECONDS = LINES[LINES.length - 1].end + 1.2;

const f = (s: number) => Math.round(s * FPS);
const [m1, m2, m3, m4, m5] = LINES;

export const wordsOf = (who: Who): Word[] =>
  LINES.filter((l) => l.who === who).flatMap((l) => {
    const len = (l.end - l.start) / l.words.length;
    return l.words.map((_, i): Word => [f(l.start + i * len), f(len), i === l.hot ? 1 : 0.4]);
  });

export type Acting = {beats: Beat[]; faces: [number, any, number?][]};

export const ACTING: Record<'sara' | 'dad' | 'teta', Acting> = {
  sara: {
    beats: [
      {f: 0, R: 'hip', L: 'hip', look: -1, lean: -3},
      {f: f(m1.start), R: 'point', L: 'hip', lean: -6},
      {f: f(m2.start), R: 'hip', lean: 0},
      {f: f(m4.start), look: -0.4},
      {f: f(m5.start + 1.5), R: 'rest', L: 'rest', look: 0},
    ],
    faces: [[0, 'stern'], [f(m2.start), 'skeptic'], [f(m4.start), 'awe'], [f(m5.start + 1.2), 'grin']],
  },
  dad: {
    beats: [
      {f: 0, R: 'rest', L: 'rest', look: 1},
      {f: f(m1.start + 1.2), shoulder: 10, look: 1},
      {f: f(m2.start) - 4, R: 'shrug', L: 'shrug', shoulder: 14, look: 0.6},
      {f: f(m3.start), R: 'chin', L: 'rest', shoulder: 0, look: -1},
      {f: f(m4.start), R: 'rest', look: 0, lean: 5},
      {f: f(m5.start + 1.5), R: 'palm', lean: 0},
    ],
    faces: [[0, 'neutral'], [f(m1.start + 1.2), 'shock'], [f(m2.start), 'nervous'], [f(m3.start + 0.5), 'sheepish'], [f(m4.start), 'awe'], [f(m5.start + 1.5), 'relief']],
  },
  teta: {
    beats: [
      {f: 0, R: 'rest', L: 'rest', look: 0.6},
      {f: f(m2.start), look: 1},
      {f: f(m3.start) - 4, R: 'up', look: 0.8, lean: 3},
      {f: f(m4.start), R: 'rest', lean: 0, look: 1},
    ],
    faces: [[0, 'relief'], [f(m1.start + 1.5), 'skeptic'], [f(m3.start), 'smug'], [f(m4.start + 0.4), 'awe'], [f(m5.start + 1), 'grin']],
  },
};

/** [من، لحد، مكان الكاميرا في الأول، في الآخر، نقطة النظر، عزل الخلفية بالبكسل] */
export type Shot = [number, number, [number, number, number], [number, number, number], [number, number, number], number];
export const SHOTS: Shot[] = [
  [0, m2.start - 0.12, [0.6, 1.75, 3.9], [0.82, 1.7, 3.35], [0.98, 1.22, -0.7], 7],
  [m2.start - 0.12, m3.start - 0.12, [0.1, 1.8, 3.3], [0, 1.75, 2.95], [0, 1.28, -0.95], 7],
  [m3.start - 0.12, m4.start - 0.12, [-0.6, 1.7, 3.5], [-0.82, 1.65, 3.15], [-0.98, 1.15, -0.75], 7],
  [m4.start - 0.12, m5.start - 0.12, [0.35, 2.3, 7.0], [0.25, 2.15, 6.4], [0.05, 0.98, 0], 3],
  [m5.start - 0.12, SECONDS, [0, 2.6, 7.8], [0, 2.9, 9.0], [0, 1.12, 0], 2],
];
export const ZADO_IN = m4.start - 0.12;

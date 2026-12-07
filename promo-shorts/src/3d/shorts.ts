// تلات شورتس تعريف بزادو (سعودي): توقيتات ووضعيات بس. الشخصيات والمطبخ جاهزين.
// من غير شاشات تطبيق لحد ما يبقى عندنا شاشات بالريال.
import type {CameraKey} from './Camera';
import type {PersonPose, ZadoName} from './poselib';
import {toLines, type Line} from './script';
import type {Track} from './track';
import l1 from './s1.lines.json';
import l2 from './s2.lines.json';
import l3 from './s3.lines.json';
import v1 from './voice.s1.json';
import v2 from './voice.s2.json';
import v3 from './voice.s3.json';

export const SHORT_FPS = 30;
export const LAND = 3.0;

export type ShortSpec = {
  seconds: number;
  lines: Line[];
  voice: Record<string, number[]>;
  dad: Track<PersonPose>;
  zado: Track<ZadoName>;
  sara?: {at: number; track: Track<PersonPose>};
  money?: number;
  pan?: number;
  screen?: {file: string; from: number; to: number};
  end: number;
  camera: CameraKey[];
};

const at = (t: number, k: number[]): CameraKey => [t, ...k];
const DAD_CLOSE = [-0.2, 2.82, 6.2, -0.08, 2.42];
const ZOOM = [-0.05, 2.78, 5.3, -0.1, 2.6];
const TALK = [0.45, 2.7, 6.5, 0.15, 2.22];
const FOOD = [-0.05, 3.05, 6.0, -0.05, 2.15];
const WIDE = [0.7, 2.85, 8.6, 0.45, 2.35];
const CARD = [0.4, 3.0, 9.0, 0.4, 2.35];

export const SHORTS = {
  // «مين زادو؟»
  s1: {
    seconds: 18.4,
    lines: toLines(l1.sa),
    voice: v1.sa as Record<string, number[]>,
    dad: [[0, 'scratch'], [2.9, 'toZado'], [5.3, 'startled'], [7.0, 'listen'], [10.4, 'watch'], [14.4, 'waveHi']],
    zado: [[3.0, 'cheer'], [5.2, 'surprised'], [7.0, 'proud'], [10.4, 'explain'], [14.4, 'cheer']],
    screen: {file: '10_home.png', from: 10.4, to: 14.3},
    end: 14.4,
    camera: [at(0, DAD_CLOSE), at(2.6, ZOOM), at(3.2, TALK), at(10.2, [0.3, 2.7, 6.2, 0.15, 2.22]), at(14.0, TALK), at(14.8, CARD), at(18.4, CARD)],
  },
  // «ما في شي ينطبخ»
  s2: {
    seconds: 18.6,
    lines: toLines(l2.sa),
    voice: v2.sa as Record<string, number[]>,
    dad: [[0, 'shock'], [2.9, 'toZado'], [6.1, 'scratch'], [8.5, 'listen'], [12.2, 'happy'], [13.0, 'scoop'], [13.6, 'bite'], [14.4, 'happy'], [14.8, 'waveHi']],
    zado: [[3.0, 'surprised'], [4.0, 'point'], [6.0, 'idle'], [8.5, 'explain'], [12.2, 'proud'], [14.8, 'cheer']],
    pan: 12.2,
    end: 14.7,
    camera: [at(0, ZOOM), at(2.7, DAD_CLOSE), at(3.2, TALK), at(11.9, TALK), at(12.5, FOOD), at(14.5, FOOD), at(15.1, CARD), at(18.6, CARD)],
  },
  // «الراتب طار»
  s3: {
    seconds: 21.8,
    lines: toLines(l3.sa),
    voice: v3.sa as Record<string, number[]>,
    dad: [[0, 'happy'], [1.3, 'shock'], [3.0, 'toZado'], [5.6, 'happy'], [7.6, 'listen'], [9.4, 'watch'], [13.6, 'guilty'], [15.8, 'toZado'], [17.9, 'waveHi']],
    zado: [[3.0, 'explain'], [5.6, 'surprised'], [7.6, 'idle'], [9.4, 'explain'], [13.6, 'surprised'], [17.9, 'cheer']],
    sara: {at: 13.1, track: [[13.1, 'enter'], [13.6, 'accuse'], [15.8, 'enter'], [17.9, 'waveHi']]},
    money: 1.3,
    screen: {file: '11_money.png', from: 9.4, to: 13.4},
    end: 17.9,
    camera: [at(0, DAD_CLOSE), at(1.2, DAD_CLOSE), at(1.5, ZOOM), at(2.8, ZOOM), at(3.2, TALK), at(12.9, TALK), at(13.6, WIDE), at(17.7, WIDE), at(18.3, CARD), at(21.8, CARD)],
  },
} satisfies Record<string, ShortSpec>;

export type ShortId = keyof typeof SHORTS;

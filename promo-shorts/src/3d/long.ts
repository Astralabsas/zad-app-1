// «يوم أبو فهد»: خمس مشاهد من الصبح للمغرب. توقيتات ومواقع وكاميرا بس.
import type {CameraKey} from './Camera';
import raw from './long.lines.json';
import type {PersonPose, ZadoName} from './poselib';
import {toLines, type Who} from './script';
import {AFTERNOON, MAGHRIB, MALL, MORNING, NOON, type Light} from './Sets';
import type {Track} from './track';
import voiceData from './voice.long.json';
import type {Vec} from './math';
import {warp} from './warp';

export const LONG_SECONDS = 96;
export const LONG_LINES = toLines(raw.sa);
export const LONG_VOICE = voiceData.sa as Record<string, number[]>;

export const LONG_WARP = warp(LONG_LINES, LONG_VOICE, LONG_SECONDS, 5);

export type Person = Exclude<Who, 'zado'>;
export type Actor = {who: Person; position: Vec; scale?: number; yaw?: number; track: Track<PersonPose>};
export type Scene = {
  from: number;
  to: number;
  set: 'living' | 'car' | 'market' | 'kid' | 'evening';
  light: Light;
  title: string;
  outdoor?: boolean;
  actors: Actor[];
  zado: {from: number; position: Vec; scale?: number; track: Track<ZadoName>};
  screen?: {file: string; from: number; to: number};
  camera: CameraKey[];
};

/** [x، y، z، نقطة النظر x، y] */
const WIDE = [0.3, 3.1, 9.4, 0.1, 2.3];
const MID = [0.45, 2.9, 7.4, 0.15, 2.25];
const cam = (t: number, k: number[]): CameraKey => [t, ...k];
/** لقطة قريبة على وش واقف عند x */
const face = (x: number, y = 2.7): number[] => [x * 0.7, y + 0.15, 5.0, x, y];

export const SCENES: Scene[] = [
  {
    from: 0,
    to: 19,
    set: 'living',
    light: MORNING,
    title: 'الصبح',
    actors: [
      {who: 'sara', position: [-1.05, 0.1, -0.5], yaw: 0.2, track: [[0, 'accuse'], [3.2, 'listen'], [9, 'watch'], [17, 'waveHi']]},
      {who: 'dad', position: [0.2, 0, -0.55], track: [[0, 'startled'], [3.2, 'shock'], [6, 'guilty'], [9, 'toZado'], [14, 'listen'], [17, 'happy']]},
      {who: 'teta', position: [1.5, 0.0, -1.1], scale: 0.9, yaw: -0.3, track: [[0, 'listen'], [6, 'accuse'], [9, 'watch']]},
    ],
    zado: {from: 8.8, position: [0.85, 1.19, 0.65], track: [[8.8, 'surprised'], [10, 'explain'], [13, 'point'], [16.5, 'cheer']]},
    camera: [cam(0, face(-0.9)), cam(2.9, face(-0.8)), cam(3.3, face(0.15)), cam(5.8, face(0.15)), cam(6.2, face(1.25, 2.55)), cam(8.5, face(1.25, 2.55)), cam(9.2, MID), cam(13, MID), cam(18.9, WIDE)],
  },
  {
    from: 19,
    to: 37,
    set: 'car',
    light: NOON,
    title: 'في المشوار',
    outdoor: true,
    actors: [
      {who: 'dad', position: [-0.4, 0, -0.35], track: [[19, 'happy'], [22.3, 'startled'], [25.7, 'toZado'], [28.6, 'shock'], [31.7, 'listen'], [35, 'happy']]},
      {who: 'lulu', position: [1.05, 0.75, -1.0], scale: 0.68, yaw: -0.25, track: [[19, 'listen'], [22.3, 'accuse'], [25.7, 'enter'], [31.7, 'watch'], [35, 'waveHi']]},
    ],
    zado: {from: 28.4, position: [0.95, 1.27, 0.75], scale: 0.5, track: [[28.4, 'surprised'], [29.5, 'explain'], [31.7, 'point'], [35.5, 'proud']]},
    camera: [cam(19, [0, 2.9, 7.6, 0.1, 2.4]), cam(22, [0.1, 2.85, 7.0, 0.1, 2.4]), cam(22.6, face(0.85, 2.4)), cam(25.4, face(0.85, 2.4)), cam(26, face(-0.35)), cam(28.2, face(-0.35)), cam(28.8, [0.5, 2.7, 7.0, 0.2, 2.2]), cam(36.9, [0.2, 3.0, 8.4, 0.15, 2.35])],
  },
  {
    from: 37,
    to: 55,
    set: 'market',
    light: MALL,
    title: 'السوبرماركت',
    outdoor: true,
    actors: [
      {who: 'dad', position: [-0.45, 0, -0.45], track: [[37, 'scratch'], [41.1, 'startled'], [44.5, 'toZado'], [47.6, 'listen'], [52, 'happy']]},
      {who: 'sara', position: [1.15, 0.1, -0.6], yaw: -0.25, track: [[37, 'listen'], [41.1, 'accuse'], [44.5, 'enter'], [47.6, 'watch'], [52, 'waveHi']]},
    ],
    zado: {from: 47.3, position: [0.55, 1.19, 0.7], track: [[47.3, 'explain'], [50, 'point'], [53, 'cheer']]},
    camera: [cam(37, WIDE), cam(40.7, face(-0.4)), cam(41.3, face(1.0, 2.7)), cam(44.1, face(1.0, 2.7)), cam(44.7, face(-0.4)), cam(47.2, face(-0.4)), cam(47.9, MID), cam(54.9, [0.2, 3.0, 8.2, 0.15, 2.3])],
  },
  {
    from: 55,
    to: 72,
    set: 'kid',
    light: AFTERNOON,
    title: 'العصر',
    actors: [
      {who: 'dad', position: [-0.75, 0, -0.55], yaw: 0.2, track: [[55, 'listen'], [58.9, 'shock'], [61.5, 'toZado'], [66, 'watch'], [69.2, 'happy']]},
      {who: 'kid', position: [0.9, 0.45, -0.25], scale: 0.74, yaw: -0.25, track: [[55, 'accuse'], [58.9, 'listen'], [65.9, 'watch'], [69.2, 'waveHi']]},
    ],
    zado: {from: 61.2, position: [0.05, 1.19, 0.75], scale: 0.52, track: [[61.2, 'cheer'], [62, 'explain'], [66, 'point'], [69.2, 'proud']]},
    camera: [cam(55, face(0.8, 2.35)), cam(58.5, face(0.8, 2.35)), cam(59.1, face(-0.65)), cam(61.1, face(-0.65)), cam(61.8, MID), cam(68.9, MID), cam(69.4, face(0.75, 2.35)), cam(71.9, face(0.75, 2.35))],
  },
  {
    from: 72,
    to: 96,
    set: 'evening',
    light: MAGHRIB,
    title: 'المغرب',
    actors: [
      {who: 'sara', position: [-1.15, 0.1, -0.5], yaw: 0.2, track: [[72, 'accuse'], [75.8, 'watch'], [84.3, 'listen'], [87.4, 'waveHi']]},
      {who: 'dad', position: [0.05, 0, -0.6], track: [[72, 'guilty'], [75.8, 'watch'], [84.3, 'happy'], [87.4, 'waveHi']]},
      {who: 'teta', position: [1.3, 0.0, -1.05], scale: 0.9, yaw: -0.3, track: [[72, 'listen'], [80.8, 'happy'], [87.4, 'waveHi']]},
      {who: 'kid', position: [-0.65, 0.35, 0.0], scale: 0.55, track: [[72, 'listen'], [84.3, 'happy'], [87.4, 'waveHi']]},
      {who: 'lulu', position: [1.75, 0.55, -0.1], scale: 0.52, yaw: -0.3, track: [[72, 'watch'], [87.4, 'waveHi']]},
    ],
    zado: {from: 72, position: [0.45, 1.19, 0.75], scale: 0.52, track: [[72, 'idle'], [75.8, 'explain'], [78, 'point'], [80.8, 'proud'], [87.4, 'cheer']]},
    screen: {file: '11_money.png', from: 76.2, to: 80.4},
    camera: [cam(72, face(-1.0)), cam(75.4, face(-0.9)), cam(76, MID), cam(80.4, MID), cam(81, face(1.15, 2.55)), cam(83.9, face(1.15, 2.55)), cam(84.5, face(0.05)), cam(86.8, face(0.05)), cam(88, WIDE), cam(96, [0.2, 3.2, 10.2, 0.1, 2.3])],
  },
];

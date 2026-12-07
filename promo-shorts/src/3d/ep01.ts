// الحلقة ١ «الفلوس راحت فين؟»: توقيتات وبس. الشخصيات والوضعيات جاهزة.
import type {CameraKey} from './Camera';
import raw from './ep01.lines.json';
import type {PersonPose, ZadoName} from './poselib';
import {toLines, type Dialect, type Line, type Voice} from './script';
import type {Track} from './track';
import voiceData from './voice.ep01.json';

export const EP_FPS = 30;
export const EP_SECONDS = 45;
export const EP_LINES: Record<Dialect, Line[]> = {eg: toLines(raw.eg), sa: toLines(raw.sa)};
export const EP_VOICE = voiceData as Voice;

export const AT = {shock: 1.35, land: 3.0, phone: 7.0, snatch: 11.0, screens: 14.0, pan: 31.0, sara: 36.0, end: 40.0, loop: 44.3};

export const DAD: Track<PersonPose> = [
  [0, 'scratch'], [1.35, 'shock'], [2.9, 'toZado'], [4.6, 'listen'], [7.0, 'phone'], [11.0, 'startled'],
  [12.2, 'listen'], [14.0, 'watch'], [19.2, 'listen'], [25.2, 'watch'], [31.0, 'happy'], [31.8, 'scoop'],
  [32.4, 'bite'], [33.1, 'scoop'], [33.7, 'bite'], [34.4, 'happy'], [36.4, 'guilty'], [40.0, 'waveHi'], [44.3, 'scratch'],
];

export const SARA: Track<PersonPose> = [[36.0, 'enter'], [36.7, 'accuse'], [39.2, 'enter'], [40.0, 'waveHi']];

export const ZADO: Track<ZadoName> = [
  [3.0, 'surprised'], [4.4, 'explain'], [5.6, 'cheer'], [7.2, 'idle'], [10.7, 'surprised'], [11.0, 'snatch'],
  [14.0, 'cheer'], [15.6, 'explain'], [19.0, 'point'], [25.0, 'point'], [31.0, 'proud'], [36.5, 'surprised'], [40.0, 'explain'], [42.4, 'cheer'],
];

export const SCREENS = [
  {file: '005_home.png', from: 14.6, to: 19.0},
  {file: '074_house_pantry.png', from: 19.0, to: 22.0},
  {file: 'j_chef_03_open-a-recipe.png', from: 22.0, to: 24.9},
  {file: '010_money.png', from: 25.2, to: 30.8},
];

const TALK: [number, number, number, number, number] = [0.45, 2.7, 6.5, 0.15, 2.22];
const SHOW: [number, number, number, number, number] = [0.15, 2.75, 7.0, 0.05, 2.25];
const at = (t: number, k: number[]): CameraKey => [t, ...k];

export const CAMERA: CameraKey[] = [
  [0.0, -0.35, 2.85, 6.7, -0.08, 2.42], [1.2, -0.2, 2.82, 6.4, -0.08, 2.42], [1.5, -0.05, 2.78, 5.2, -0.1, 2.62], [2.5, 0.05, 2.78, 5.35, -0.08, 2.6],
  at(3.1, [0.55, 2.7, 6.7, 0.15, 2.22]), at(6.8, TALK),
  [7.3, -0.5, 2.8, 6.3, 0.02, 2.3], [10.7, -0.35, 2.75, 6.1, 0.02, 2.3],
  [11.3, 0.8, 2.55, 5.5, 0.3, 2.05], [13.8, 0.65, 2.55, 5.8, 0.25, 2.1],
  at(14.6, SHOW), at(18.8, [0.0, 2.75, 6.7, 0.05, 2.25]), at(19.2, SHOW), at(30.7, [0.05, 2.75, 6.6, 0.05, 2.25]),
  [31.3, -0.2, 3.1, 6.2, -0.1, 2.15], [35.8, 0.1, 3.0, 5.8, -0.1, 2.2],
  [36.5, 0.7, 2.85, 8.7, 0.45, 2.35], [39.8, 0.55, 2.85, 8.4, 0.45, 2.35],
  [41.0, 0.4, 3.0, 9.0, 0.4, 2.35], [44.2, 0.3, 3.0, 9.0, 0.4, 2.35],
  [45.0, -0.35, 2.85, 6.7, -0.08, 2.42],
];

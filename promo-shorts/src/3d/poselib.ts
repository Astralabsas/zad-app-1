// الوضعيات الجاهزة: أي حلقة جديدة بتركّب منها.
import type {ArmPose, DadPose} from './Dad';
import type {ZadoPose} from './Zado';

const REST: ArmPose = [0.12, 0.5, 1.1, 0];
const base: DadPose = {headYaw: 0, headTilt: 0, headNod: 0, look: 0, browUp: 0, eyeWide: 0, mouthOpen: 0, smile: 0, armL: REST, armR: REST, lean: 0, blink: 1};
const dad = (p: Partial<DadPose>): DadPose => ({...base, ...p});

export const PEOPLE = {
  idle: dad({}),
  scratch: dad({headYaw: -0.42, headTilt: 0.14, headNod: 0.08, look: -0.8, armR: [2.0, 0.1, 0.25, 1.9]}),
  shock: dad({browUp: 1, eyeWide: 1, headNod: -0.08, lean: -0.11, armL: [1.75, 0.35, 0.5, 0.75], armR: [1.75, 0.35, 0.5, 0.75]}),
  toZado: dad({headYaw: 0.5, headNod: 0.14, look: 1}),
  phone: dad({headYaw: 0.2, headNod: 0.28, look: 0.4, armR: [0.18, 0.75, 1.65, 0]}),
  startled: dad({headYaw: 0.45, browUp: 1, eyeWide: 0.8, look: 1, lean: -0.08, armR: [0.9, 0.5, 1.2, 0]}),
  listen: dad({headYaw: 0.25, headTilt: -0.08, look: 0.7, browUp: 0.3}),
  watch: dad({headYaw: 0.08, headNod: 0.05, browUp: 0.7, eyeWide: 0.4}),
  happy: dad({smile: 1, browUp: 0.6, headTilt: -0.1, armL: [0.9, 0.6, 1.9, 0]}),
  scoop: dad({headNod: 0.22, smile: 0, mouthOpen: 0, lean: 0.12, armR: [0.1, 0.65, 0.85, 0]}),
  bite: dad({headNod: -0.05, mouthOpen: 0.9, browUp: 0.8, armR: [0.2, 0.9, 2.2, -0.2]}),
  guilty: dad({headYaw: 0.55, look: 1, browUp: 1, eyeWide: 0.9, mouthOpen: 0.2, lean: -0.06}),
  // سارة
  enter: dad({headYaw: -0.4, look: -0.9, browUp: -0.4, armL: [0.55, 0.1, 0.1, -1.5], armR: [0.55, 0.1, 0.1, -1.5]}),
  accuse: dad({headYaw: -0.35, headTilt: 0.12, look: -0.9, browUp: 0.8, armL: [1.35, 0.6, 0.2, 0], armR: [0.55, 0.1, 0.1, -1.5]}),
  waveHi: dad({smile: 1, browUp: 0.5, armR: [2.3, 0.2, 0.2, 0.6]}),
};
export type PersonPose = keyof typeof PEOPLE;

const z = (p: Partial<ZadoPose>): ZadoPose => ({eyes: 'open', mouth: 0.1, squash: 0, armL: -0.35, armR: 0.3, blink: 1, sway: 0, ...p});

export const ZADOS = {
  idle: z({}),
  cheer: z({eyes: 'happy', mouth: 0.7, armL: -1.1, armR: 1.1, squash: -0.1}),
  surprised: z({eyes: 'wide', armL: -0.8, armR: 0.8}),
  snatch: z({eyes: 'wide', armL: 0.5, armR: 1.1, sway: -0.18}),
  explain: z({armR: 1.0, sway: 0.07}),
  point: z({armL: 0.7, armR: -0.1, sway: -0.12}),
  proud: z({eyes: 'happy', mouth: 0.4, armL: -0.6, armR: 0.6, sway: 0.1}),
};
export type ZadoName = keyof typeof ZADOS;

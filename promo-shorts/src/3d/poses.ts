// التمثيل: كل لحظة في المشهد بتترجم لوضعية للأب ولزادو.
import {blink, clamp, ease, lerp, wobble} from './math';
import type {ArmPose, DadPose} from './Dad';
import type {ZadoPose} from './Zado';
import {talk, type Dialect} from './script';

export const SHOCK = 1.35; // الفلوس تطير
export const LAND = 2.75; // زادو ينزل

const mix = (a: ArmPose, b: ArmPose, t: number): ArmPose => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t)];

const REST: ArmPose = [0.12, 0.5, 1.1, 0];
const SCRATCH: ArmPose = [2.0, 0.1, 0.25, 1.9];
const THROWN: ArmPose = [1.75, 0.35, 0.5, 0.75];

export const dadPose = (d: Dialect, t: number): DadPose => {
  const brace = ease(t, SHOCK - 0.22, SHOCK - 0.05) * (1 - ease(t, SHOCK - 0.02, SHOCK + 0.1)); // استعداد
  const shock = ease(t, SHOCK, SHOCK + 0.12) * (1 - ease(t, 3.9, 4.25));
  const thrown = ease(t, SHOCK, SHOCK + 0.14) * (1 - ease(t, 2.65, 3.0));
  const turn = ease(t, 2.72, 3.05); // يلف لزادو
  const relief = ease(t, 4.15, 4.4);
  const scratch = 1 - ease(t, SHOCK - 0.3, SHOCK - 0.05);
  const rub = scratch * Math.sin(t * 17) * 0.09;
  return {
    headYaw: lerp(lerp(-0.42 * scratch, 0, shock), 0.5, turn),
    headTilt: 0.14 * scratch + wobble(t, SHOCK, 20) * 0.12,
    headNod: brace * 0.18 + 0.08 * scratch - shock * (1 - turn) * 0.08 + turn * 0.14 + talk(d, 'dad', t) * 0.04,
    look: lerp(-0.8 * scratch, 1, turn),
    browUp: Math.max(shock, relief * 0.6) - brace * 0.5,
    eyeWide: shock,
    mouthOpen: Math.max(talk(d, 'dad', t), shock * (t > 2.4 ? 0.75 : 0)),
    smile: relief,
    armL: mix(REST, THROWN, thrown),
    armR: mix(mix(REST, [SCRATCH[0], SCRATCH[1], SCRATCH[2], SCRATCH[3] + rub], scratch), THROWN, thrown),
    lean: brace * 0.1 - thrown * 0.11,
    blink: shock > 0.5 ? 1 - brace : blink(t, 0.7),
  };
};

export type ZadoState = {pose: ZadoPose; y: number; spin: number; visible: boolean};

export const zadoState = (d: Dialect, t: number): ZadoState => {
  const fall = clamp((t - (LAND - 0.5)) / 0.5);
  const air = t < LAND;
  const wave = ease(t, 4.0, 4.2);
  return {
    visible: t > LAND - 0.5,
    y: (1 - fall * fall) * 2.6 + Math.max(0, wobble(t, 3.8, 10, 5)) * 0.5,
    spin: (1 - ease(t, LAND - 0.5, LAND)) * Math.PI * 4, // شقلبتين
    pose: {
      eyes: air ? 'happy' : t < 3.75 ? 'wide' : t > 4.65 ? 'happy' : 'open',
      mouth: Math.max(talk(d, 'zado', t), air ? 0.8 : 0.1),
      squash: air ? -0.12 : wobble(t, LAND, 17, 6) * -0.3 + (t < LAND + 0.1 ? 0.22 : 0) + Math.sin(t * 4) * 0.012,
      armL: air ? -1.1 : -0.35,
      armR: air ? 1.1 : lerp(0.3, 1.0 + Math.sin(t * 15) * 0.4, wave),
      blink: blink(t),
      sway: air ? 0 : wobble(t, 3.8, 11, 4) * 0.12,
    },
  };
};

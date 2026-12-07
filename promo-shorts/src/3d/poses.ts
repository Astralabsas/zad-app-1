// التمثيل: كل لحظة في المشهد بتترجم لوضعية للأب ولزادو.
import {blink, clamp, ease, lerp, wobble} from './math';
import type {DadPose} from './Dad';
import type {ZadoPose} from './Zado';
import {talk, type Dialect} from './script';

export const SHOCK = 1.35; // الفلوس تطير
export const LAND = 2.75; // زادو ينزل

export const dadPose = (d: Dialect, t: number): DadPose => {
  const shock = ease(t, SHOCK, SHOCK + 0.15) * (1 - ease(t, 3.7, 4.1));
  const relief = ease(t, 4.1, 4.5);
  const turn = ease(t, 2.7, 3.05); // يلف لزادو
  const scratch = 1 - ease(t, 1.15, SHOCK);
  return {
    headYaw: lerp(lerp(-0.55 + Math.sin(t * 3.2) * 0.12, 0, shock), 0.55, turn),
    headTilt: lerp(0.18 * scratch, 0, turn) + wobble(t, SHOCK, 22) * 0.15,
    look: lerp(-0.8 * (1 - shock), 1, turn),
    browUp: Math.max(shock, relief * 0.6),
    eyeWide: shock,
    mouthOpen: Math.max(talk(d, 'dad', t), shock * (t > 2.4 ? 0.8 : 0)),
    smile: relief,
    armL: [lerp(0.2, 1.5, shock * (1 - turn)), 0.1, lerp(0.3, 0.9, shock)],
    // إيده اليمين بتحك راسه، وبعد الصدمة تترمي لبرّه
    armR: [
      lerp(lerp(0.2, 2.15 + Math.sin(t * 16) * 0.07, scratch), 1.35 * (1 - turn) + 0.15, shock),
      0.25 * scratch,
      lerp(0.3, 2.2 + Math.sin(t * 16) * 0.12, scratch),
    ],
    lean: lerp(0.07 * scratch, -0.1, shock * (1 - turn)),
    blink: shock > 0.5 ? 1 : blink(t, 0.7),
  };
};

export type ZadoState = {pose: ZadoPose; y: number; spin: number; visible: boolean};

export const zadoState = (d: Dialect, t: number): ZadoState => {
  const fall = clamp((t - (LAND - 0.5)) / 0.5);
  const air = t < LAND;
  const wave = ease(t, 4.0, 4.2);
  return {
    visible: t > LAND - 0.5,
    y: (1 - fall * fall) * 3.4 + Math.max(0, wobble(t, 3.8, 10, 5)) * 0.5,
    spin: (1 - ease(t, LAND - 0.5, LAND)) * Math.PI * 4, // شقلبتين
    pose: {
      eyes: air ? 'happy' : t < 3.75 ? 'wide' : t > 4.65 ? 'happy' : 'open',
      mouth: Math.max(talk(d, 'zado', t), air ? 0.8 : 0.1),
      squash: air ? -0.12 : wobble(t, LAND, 17, 6) * -0.3 + (t < LAND + 0.1 ? 0.22 : 0) + Math.sin(t * 7) * 0.025,
      armL: air ? -1.1 : -0.35 + Math.sin(t * 5) * 0.15,
      armR: air ? 1.1 : lerp(0.25 + Math.sin(t * 5 + 1) * 0.15, 1.0 + Math.sin(t * 15) * 0.4, wave),
      blink: blink(t),
      sway: air ? 0 : Math.sin(t * 4) * 0.05,
    },
  };
};

// بيحوّل مسارات الحلقة لوضعيات في لحظة معينة، ويضيف الرمش والكلام.
import {AT, DAD, EP_LINES, EP_VOICE, SARA, ZADO} from './ep01';
import {blink, clamp, ease, lerp, wobble, type Vec} from './math';
import {PEOPLE, ZADOS} from './poselib';
import {mouthOf, type Dialect, type Who} from './script';
import {poseAt, type Track} from './track';

const mouth = (d: Dialect, who: Who, t: number) => mouthOf(EP_LINES[d], EP_VOICE[d], who, t);

const person = (d: Dialect, who: Who, track: typeof DAD, t: number) => {
  const pose = poseAt(track, PEOPLE, t);
  const talking = mouth(d, who, t);
  return {...pose, mouthOpen: Math.max(pose.mouthOpen, talking), smile: talking > 0 ? 0 : pose.smile, headNod: pose.headNod + talking * 0.05, blink: pose.eyeWide > 0.5 ? 1 : blink(t, who === 'sara' ? 1.1 : 0.7)};
};

export const dadAt = (d: Dialect, t: number) => person(d, 'dad', DAD, t);
export const saraAt = (d: Dialect, t: number) => person(d, 'sara', SARA, t);

export const zadoAt = (d: Dialect, t: number) => {
  const air = t < AT.land;
  const fall = clamp((t - (AT.land - 0.5)) / 0.5);
  const pose = poseAt(ZADO as Track<keyof typeof ZADOS>, ZADOS, t);
  const talking = mouth(d, 'zado', t);
  // قفزة صغيرة مع كل نقلة مهمة
  const hops = [AT.snatch, AT.screens, 19, 25.2, AT.end].reduce((sum, h) => sum + Math.max(0, wobble(t, h, 10, 5)) * 0.4, 0);
  const waving = t > AT.end + 2.4 ? Math.sin(t * 14) * 0.35 : 0;
  const position: Vec = [lerp(0.76, 0.9, ease(t, AT.screens, AT.screens + 0.5) * (1 - ease(t, AT.pan, AT.pan + 0.5))), 1.19 + (1 - fall * fall) * 2.6 + hops, 0.6];
  return {
    visible: t > AT.land - 0.5 && t < AT.loop,
    position,
    spin: (1 - ease(t, AT.land - 0.5, AT.land)) * Math.PI * 4,
    pose: {
      ...pose,
      eyes: air ? ('happy' as const) : pose.eyes,
      mouth: Math.max(talking, air ? 0.8 : pose.mouth * (talking ? 0 : 1)),
      armR: pose.armR + waving,
      squash: pose.squash + (air ? -0.12 : wobble(t, AT.land, 17, 6) * -0.3) + Math.sin(t * 4) * 0.012,
      blink: blink(t),
    },
  };
};

/** الموبايل بعد ما زادو يخطفه */
export const phoneAt = (t: number): Vec | null => {
  if (t < AT.snatch || t >= AT.screens) return null;
  const u = ease(t, AT.snatch, AT.snatch + 0.35);
  return [lerp(-0.85, 0.28, u), lerp(1.8, 1.62, u) + Math.sin(u * Math.PI) * 0.8, lerp(0.35, 1.05, u)];
};

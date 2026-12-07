// مسار وضعيات: [الزمن، اسم الوضعية]، والانتقال بينهم ناعم.
import {ease, lerp} from './math';

export type Track<N extends string> = [number, N][];

const mix = (a: unknown, b: unknown, u: number): unknown => {
  if (typeof a === 'number' && typeof b === 'number') return lerp(a, b, u);
  if (Array.isArray(a) && Array.isArray(b)) return a.map((v, i) => mix(v, b[i], u));
  return b;
};

export const poseAt = <N extends string, P extends object>(track: Track<N>, library: Record<N, P>, t: number, blend = 0.2): P => {
  let i = 0;
  while (i < track.length - 1 && t >= track[i + 1][0]) i++;
  const [at, name] = track[i];
  const to = library[name];
  const from = library[track[Math.max(0, i - 1)][1]];
  const u = ease(t, at, at + blend);
  return Object.fromEntries(Object.keys(to).map((k) => [k, mix(from[k as keyof P], to[k as keyof P], u)])) as P;
};

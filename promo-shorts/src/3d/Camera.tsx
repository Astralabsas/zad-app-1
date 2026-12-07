import {useThree} from '@react-three/fiber';
import {ease, lerp, wobble} from './math';

/** [الزمن، موضع الكاميرا x y z، نقطة النظر x y] */
export type CameraKey = number[];

export const Camera = ({t, keys, hits = []}: {t: number; keys: CameraKey[]; hits?: [number, number][]}) => {
  const camera = useThree((s) => s.camera);
  let i = 0;
  while (i < keys.length - 2 && t > keys[i + 1][0]) i++;
  const a = keys[i];
  const b = keys[i + 1];
  const u = ease(t, a[0], b[0]);
  const v = (k: number) => lerp(a[k], b[k], u);
  const shake = hits.reduce((sum, [at, power]) => sum + wobble(t, at, 58, 9) * power, 0);
  camera.position.set(v(1) + shake, v(2) + shake * 0.7, v(3));
  camera.lookAt(v(4), v(5), 0);
  return null;
};

export const HOOK_CAMERA: CameraKey[] = [
  [0.0, -0.35, 2.85, 6.7, -0.08, 2.42],
  [1.2, -0.2, 2.82, 6.4, -0.08, 2.42], // ثبات مع زحف خفيف
  [1.5, -0.05, 2.78, 5.2, -0.1, 2.62], // زووم على الصدمة
  [2.4, 0.05, 2.78, 5.35, -0.08, 2.6],
  [2.85, 0.55, 2.7, 6.7, 0.15, 2.22],
  [3.9, 0.45, 2.7, 6.45, 0.15, 2.22],
  [5.0, -0.1, 2.95, 7.3, 0.04, 2.3], // نبعد ونكشف الحل
];

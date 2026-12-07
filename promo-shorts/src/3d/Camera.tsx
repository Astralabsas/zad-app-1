import {useThree} from '@react-three/fiber';
import {ease, lerp, wobble} from './math';
import {LAND, SHOCK} from './poses';

// [الزمن، موضع الكاميرا x y z، نقطة النظر x y]
const KEYS = [
  [0.0, -0.9, 3.0, 6.3, -0.25, 2.5],
  [1.2, 0.2, 2.9, 6.8, -0.2, 2.45],
  [1.65, 0.0, 2.9, 4.9, -0.1, 2.8], // زووم على الصدمة
  [2.3, 0.3, 3.0, 6.4, 0.0, 2.5],
  [2.8, 1.5, 2.5, 7.6, 0.3, 2.0],
  [3.6, 1.2, 2.4, 6.9, 0.3, 2.05],
  [5.0, -0.5, 3.1, 9.4, 0.05, 2.45], // نبعد ونكشف الحل
];

export const Camera = ({t}: {t: number}) => {
  const camera = useThree((s) => s.camera);
  let i = 0;
  while (i < KEYS.length - 2 && t > KEYS[i + 1][0]) i++;
  const a = KEYS[i];
  const b = KEYS[i + 1];
  const u = ease(t, a[0], b[0]);
  const v = (k: number) => lerp(a[k], b[k], u);
  const shake = wobble(t, SHOCK, 60, 9) * 0.07 + wobble(t, LAND, 55, 8) * 0.12;
  camera.position.set(v(1) + shake, v(2) + shake * 0.7, v(3));
  camera.lookAt(v(4), v(5), 0);
  return null;
};

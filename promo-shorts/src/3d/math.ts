// أدوات التوقيت: كل الحركة دالة في الزمن، من غير حالة، عشان الرندر يطلع هو هو.
export const clamp = (v: number, a = 0, b = 1) => Math.max(a, Math.min(b, v));
export const lerp = (a: number, b: number, t: number) => a + (b - a) * t;
/** تقدّم ناعم من 0 لـ1 بين ثانيتين */
export const ease = (t: number, from: number, to: number) => {
  const x = clamp((t - from) / (to - from));
  return x * x * (3 - 2 * x);
};
/** ارتداد كرتوني بيبدأ عند start: يعدّي الواحد وبعدين يثبت */
export const pop = (t: number, start: number) =>
  t <= start ? 0 : 1 - Math.exp(-8 * (t - start)) * Math.cos(15 * (t - start));
/** اهتزازة بتخمد بعد خبطة */
export const wobble = (t: number, hit: number, speed = 18, decay = 7) =>
  t < hit ? 0 : Math.exp(-decay * (t - hit)) * Math.sin((t - hit) * speed);
/** رمشة كل شوية */
export const blink = (t: number, offset = 0) => ((t + offset) % 2.3 < 0.09 ? 0.1 : 1);
/** رقم شبه عشوائي ثابت */
export const rand = (i: number) => {
  const x = Math.sin(i * 127.1 + 311.7) * 43758.5453;
  return x - Math.floor(x);
};
export type Vec = [number, number, number];

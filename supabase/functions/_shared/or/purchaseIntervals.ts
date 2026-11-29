/**
 * P3.8: فترات الشرا لكل صنف. الإشارات: مرات الشرا من الباب (فاتورة أو بنك، كلها بتكتب قراية source='purchase')،
 * والصنف المفتوح على القايمة كإشارة قرب بس (مش شرا). حساب صافي: مابيقراش ومابيكتبش.
 *
 * وعد الـ٤٨ ساعة بيطلع بس لو خطأ الصنف نفسه المقاس (backtest متدحرج على فتراته هو) تحت `PROMISE_MAX_MAPE`.
 * من غير تاريخ كفاية أو بخطأ عالي: مفيش وعد، مش وعد ضعيف.
 */

import { backtest, type BacktestEvent, type HouseholdMetrics, type Predictor } from "./backtest.ts";

const DAY_MS = 86_400_000;
const HOUR_MS = 3_600_000;

/** شرا الفاتورة والبنك لنفس الرحلة في نفس اليوم = شرا واحد. */
export const SAME_TRIP_DAYS = 1;
/** عدد الفترات الأخيرة اللي بتدخل الوسيط. */
export const RECENT_INTERVALS = 6;
/** أقل عدد فترات (مرات شرا - ١) عشان يبقى فيه تنبؤ: ٢ للتدريب + ٢ يتقاس عليهم الخطأ. */
export const MIN_INTERVALS = 4;
const MIN_TRAIN = 2;
/** الخطأ النسبي (MAPE) الأقصى اللي يتوعد تحته. قرار تصميم: أضيق من خط الأساس P0.6 (runs_out ٣٨٫٨٪). */
export const PROMISE_MAX_MAPE = 0.25;
/** نافذة الوعد. */
export const PROMISE_HOURS = 48;

export interface PurchaseSignals {
  /** مرات الشرا (ISO). */
  purchases: readonly string[];
  /** الصنف مفتوح على قايمة الشرا دلوقتي (إشارة قرب بس). */
  onList: boolean;
}

/** أوقات الشرا بالـms، الأقدم الأول، بعد ما التواريخ الغلط (مش مفهومة أو في المستقبل) بتتشال وشرا نفس اليوم بيتدمج. */
export function purchaseTimes(purchases: readonly string[], nowMs: number): number[] {
  const ts = purchases.map((p) => Date.parse(p)).filter((t) => Number.isFinite(t) && t <= nowMs).sort((a, b) => a - b);
  const out: number[] = [];
  for (const t of ts) {
    if (out.length === 0 || t - out[out.length - 1] >= SAME_TRIP_DAYS * DAY_MS) out.push(t);
  }
  return out;
}

/** الفترات بالأيام بين شراءين متتاليين. */
export function intervalsDays(times: readonly number[]): number[] {
  const out: number[] = [];
  for (let i = 1; i < times.length; i++) out.push((times[i] - times[i - 1]) / DAY_MS);
  return out;
}

export function median(xs: readonly number[]): number {
  const s = [...xs].sort((a, b) => a - b);
  const m = s.length >> 1;
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
}

/** المتنبّئ: وسيط آخر `RECENT_INTERVALS` فترة. الوسيط عشان أسبوع شاذ (ضيوف، سفر) مايشدّش الرقم. */
export const medianIntervalPredictor: Predictor = (history) => ({
  predicted: history.length === 0 ? 0 : median(history.slice(-RECENT_INTERVALS).map((e) => e.value)),
});

/** تنبؤ بآخر فترة بس (للمقارنة). */
export const lastIntervalPredictor: Predictor = (history) => ({
  predicted: history.length === 0 ? 0 : history[history.length - 1].value,
});

/** متوسط كل الفترات (للمقارنة). */
export const meanIntervalPredictor: Predictor = (history) => ({
  predicted: history.length === 0 ? 0 : history.reduce((s, e) => s + e.value, 0) / history.length,
});

/** فترات الصنف كأحداث للـbacktest (t = رقم الشرا). */
export function intervalEvents(days: readonly number[]): BacktestEvent[] {
  return days.map((value, t) => ({ t, value }));
}

/** دقة الصنف المقاسة: backtest متدحرج للوسيط على فتراته. */
export function intervalAccuracy(days: readonly number[], predictor: Predictor = medianIntervalPredictor): HouseholdMetrics {
  return backtest([{ id: "item", events: intervalEvents(days) }], predictor, { minTrain: MIN_TRAIN }).aggregate;
}

export interface PurchasePromise {
  /** الفترة المتوقعة بين شراءين بالأيام. */
  intervalDays: number;
  /** الشرا الجاي المتوقع (ISO). */
  nextAt: string;
  /** الخطأ النسبي المقاس للصنف. */
  mape: number;
  /** عدد التنبؤات اللي اتقاس عليها الخطأ. */
  scored: number;
  /** الشرا الجاي في الـ٤٨ ساعة الجاية (أو فات ميعاده). */
  within48h: boolean;
  /** الصنف على القايمة دلوقتي. */
  onList: boolean;
}

/**
 * وعد صنف واحد. null = مفيش وعد: تاريخ قليل، أو خطأ مقاس فوق الحد.
 * اللي فات ميعاده ولسه ماتشراش = within48h برضه.
 */
export function purchasePromise(sig: PurchaseSignals, nowMs: number): PurchasePromise | null {
  const times = purchaseTimes(sig.purchases, nowMs);
  const days = intervalsDays(times);
  if (days.length < MIN_INTERVALS) return null;
  const acc = intervalAccuracy(days);
  if (acc.mape === null || acc.mape > PROMISE_MAX_MAPE) return null;
  const interval = median(days.slice(-RECENT_INTERVALS));
  if (!(interval > 0)) return null;
  const nextMs = times[times.length - 1] + interval * DAY_MS;
  return {
    intervalDays: Math.round(interval * 10) / 10,
    nextAt: new Date(nextMs).toISOString(),
    mape: Math.round(acc.mape * 1000) / 1000,
    scored: acc.n,
    within48h: nextMs - nowMs <= PROMISE_HOURS * HOUR_MS,
    onList: sig.onList,
  };
}

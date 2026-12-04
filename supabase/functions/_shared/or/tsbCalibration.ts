/**
 * P4.7 موصّل: معايرة ألفا TSB لصنف واحد من سلسلة طلبه اليومية، بـbacktest متدحرج (`calibrateWeeklyWeights`).
 * حتمي. بيرجع الافتراضي (`TSB_DEFAULTS`) لو السلسلة قصيرة أو التحسين أقل من [MIN_GAIN] (عشان مانتبعش الضوضاء).
 * المقياس MAE على الطلب اليومي؛ مش دليل إنه أحسن على الحي (بوابة ٤ محتاجة بيانات حقيقية).
 */
import { calibrateWeeklyWeights } from "./backtest.ts";
import { tsbFit, TSB_DEFAULTS, type TsbParams, tsbRate } from "./tsb.ts";

export const MIN_CALIBRATION_DAYS = 28;
export const MIN_GAIN = 0.05;

export function calibratedTsbParams(daily: readonly number[], base: TsbParams = TSB_DEFAULTS): TsbParams {
  if (daily.length < MIN_CALIBRATION_DAYS) return base;
  try {
    const events = daily.map((value, t) => ({ t, value }));
    const r = calibrateWeeklyWeights(
      events,
      (w) => (history) => ({ predicted: tsbRate(tsbFit(history.map((e) => e.value), { alpha: w, beta: base.beta })) }),
      { defaultWeight: base.alpha },
    );
    return r.after.mae <= r.before.mae * (1 - MIN_GAIN) ? { alpha: r.weight, beta: base.beta } : base;
  } catch {
    return base;
  }
}

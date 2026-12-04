// P4.4/P4.5/P4.7: توصيل الدوال الصافية (`utilityBills.ts` + `seasonMultipliers.ts` + `tsbCalibration.ts`) بفلاجين مقفولين افتراضياً.
//   ZAD_SEASONAL_BILLS=1  → رادار الفواتير (billAnomaly.ts) بيقارن بـbaseline موسمي بدل الوسيط، لما نفس الشهر السنة اللي فاتت موجود.
//   ZAD_CALIBRATED_TSB=1  → ألفا TSB في توقع المخزن بتتعاير من تاريخ الصنف (backtest متدحرج، وبتفضل الافتراضية لو مفيش تحسين واضح).
// مقفول = السلوك القديم بالظبط (التست بيثبّت ده). مفيش أسعار ولا تعريفات هنا: التعريفة (P4.4) لسه مش متوصّلة لأنها محتاجة حزمة بلد من مصدرها.
import { predictUtilityBill } from "../_shared/or/utilityBills.ts";

export const SEASONAL_BILLS_FLAG = "ZAD_SEASONAL_BILLS";
export const CALIBRATED_TSB_FLAG = "ZAD_CALIBRATED_TSB";

function on(name: string, get: (k: string) => string | undefined): boolean {
  const v = (get(name) ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

export function seasonalBillsOn(get: (k: string) => string | undefined = (k) => Deno.env.get(k)): boolean {
  return on(SEASONAL_BILLS_FLAG, get);
}

export function calibratedTsbOn(get: (k: string) => string | undefined = (k) => Deno.env.get(k)): boolean {
  return on(CALIBRATED_TSB_FLAG, get);
}

/**
 * baseline موسمي لشهر `latest` (YYYY-MM) من مجاميع الشهور السابقة [YYYY-MM, مبلغ]. null = المنادي يرجع للوسيط
 * (تاريخ أقل من ٣ شهور، أو ناتج مش رقم موجب). من غير peers ومن غير تعريفة: مبالغ مباشرة.
 */
export function seasonalBaseline(months: ReadonlyArray<readonly [string, number]>, latest: string): number | null {
  const idx = (m: string) => {
    const [y, mo] = m.split("-").map(Number);
    return y * 12 + (mo - 1);
  };
  const events = months.map(([m, v]) => ({ t: idx(m), value: v })).sort((a, b) => a.t - b.t);
  if (events.length < 3) return null;
  try {
    const p = predictUtilityBill(events, idx(latest)).predicted;
    return Number.isFinite(p) && p > 0 ? p : null;
  } catch {
    return null;
  }
}

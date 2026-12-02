// «لا قبضت يوم ٢٦» وفيه سجل فلوس معلّق: الترتيب ثابت. (١) السجل المعلّق يتلغي كأنه «لا» عادية،
// (٢) بعدين تصحيح بداية الدورة بيعدي على المسار الموجود (update_customer_profile.pay_day وتأكيده العادي)،
// (٣) رد واحد. مفيش موافقة على أي حاجة هنا أبداً: الدالة بتاخد دوال إلغاء بس.
import { parsePaydayCorrectionDay, startsWithNegation } from "./telegram.ts";

export const PENDING_CANCELLED_NOTE = "ملغيت التسجيل المعلّق.";

export type NegatedPaydayPlan = { correctionDay: number; cancelled: boolean } | null;

/**
 * لو الرسالة نفي + يوم قبض: بتلغي أحدث سجل معلّق (أول دالة بترجع true بتوقف الباقي، زي الـ«لا» العادية)
 * وبترجع اليوم المطلوب. غير كده null ومفيش حاجة بتتلغي (الرسالة تكمّل مساراتها).
 */
export async function cancelThenPlanCorrection(
  text: string,
  cancelers: Array<() => Promise<boolean>>,
): Promise<NegatedPaydayPlan> {
  if (!startsWithNegation(text)) return null;
  const correctionDay = parsePaydayCorrectionDay(text);
  if (correctionDay === null) return null;
  let cancelled = false;
  for (const cancel of cancelers) {
    if (await cancel()) { cancelled = true; break; }
  }
  return { correctionDay, cancelled };
}

/** السطر الأول من الرد الواحد: إلغاء السجل (لو حصل) قبل رد التصحيح. */
export function withCancelNote(lines: string[], cancelled: boolean): string[] {
  return cancelled ? [PENDING_CANCELLED_NOTE, ...lines] : lines;
}

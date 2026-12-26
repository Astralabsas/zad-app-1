// رصيد الدوا ونقطة إعادة الطلب في مكان واحد (ZAD_OR_PLAN م٣.٤)، فوق `_shared/or/pharmacyStock.ts`.
//
// قبل كده كان فيه تلات عتبات: اللقطة «٣ أيام»، ووصول الصيدلية والملخص الأسبوعي «٥ أيام»، والاتنين بيقسموا على
// daily_dose_count بس ومتجاهلين units_per_dose (حبايتين في الجرعة = الرصيد بيخلص في نص الوقت).
// دلوقتي: الاستهلاك اليومي = الجرعات × الوحدات، ونقطة إعادة الطلب = (٣ أيام توريد + يومين أمان) × الاستهلاك.
// ده نفس الـ٥ أيام بتاعة الملخص الأسبوعي (_agent_home_weekly_digest_for_user)، بس بالوحدات الصح.
// remaining_quantity بيتخصم منه أصلاً عند كل جرعة (doseDoor)، فهو الرصيد نفسه: dosesTakenSince = 0.
// اتقاس على الحي ٢١/١١: ٤ أدوية، كلهم units_per_dose = 1، وكلهم «قليل» بالقاعدة القديمة والجديدة.

import { dailyUse, daysOfSupply, doseSize, shouldReorder, type PharmacyStockInput } from "../_shared/or/pharmacyStock.ts";

export interface MedicineRow {
  remaining_quantity: number | null;
  daily_dose_count: number | null;
  units_per_dose?: number | null;
}

function input(m: MedicineRow): PharmacyStockInput | null {
  const remaining = Number(m.remaining_quantity);
  if (m.remaining_quantity === null || m.remaining_quantity === undefined || !Number.isFinite(remaining)) return null;
  const times = Number(m.daily_dose_count ?? 0);
  return {
    restockQty: Math.max(0, remaining),
    dosesTakenSince: 0,
    unitsPerDose: doseSize(m.units_per_dose).units,
    timesPerDay: Number.isFinite(times) && times > 0 ? times : 0,
  };
}

/** أيام الرصيد الكاملة. null = مفيش رصيد متسجل، أو مفيش جدول جرعات، أو مش معروف الجرعة كام وحدة. */
export function medicineDaysLeft(m: MedicineRow): number | null {
  const i = input(m);
  if (!i || (i.restockQty > 0 && !doseSize(m.units_per_dose).known)) return null;
  const d = daysOfSupply(i);
  return d === null ? null : Math.floor(d);
}

/** محتاج يتطلب دلوقتي: الرصيد خلص، أو وصل لنقطة إعادة الطلب (٥ أيام استهلاك). من غير جدول = بس لو خلص. */
export function medicineLow(m: MedicineRow): boolean {
  const i = input(m);
  if (!i) return false;
  if (i.restockQty <= 0) return true;
  return dailyUse(i) > 0 && shouldReorder(i);
}

/** سطر الدوا في رسالة «أنت جنب الصيدلية»: الاسم، لمين، وفاضله كام يوم. */
export function medicineArrivalLine(m: MedicineRow & { name: string }, forPerson: string | null): string {
  const days = medicineDaysLeft(m);
  const left = Number(m.remaining_quantity) <= 0 ? "خلص"
    : days === null ? "قرب يخلص"
    : days === 0 ? "فاضله أقل من يوم"
    : days === 1 ? "فاضله يوم"
    : days === 2 ? "فاضله يومين"
    : `فاضله ${days} أيام`;
  // الرسالة بتقص السطر عند ٦٠ حرف، فالقص من الاسم مش من صاحبه ولا من الأيام.
  return `${m.name.trim().slice(0, 25).trim()}${forPerson ? ` (${forPerson.slice(0, 14)})` : ""}${left ? `: ${left}` : ""}`;
}

// quietPush.ts — خطة ٤.٩: زاد بيحترم الموبايل. في ساعات الهدوء (نافذة النوم zad_users.sleep_bed/sleep_wake، وإلا ٢٣–٧
// بتوقيت العميل) الإشعار غير المستعجل بيوصل على قناة صامتة بدل ما يرن. المستعجل بيرن دايمًا. مابنسقطش حاجة.
import { isQuietHourIn, localHourIn, type QuietWindow } from "./shared.ts";

/** قناة أندرويد صامتة (Importance.low) بيعملها التطبيق في push_platform.dart. FCM بيرجع للقناة الافتراضية لو النسخة قديمة. */
export const QUIET_CHANNEL_ID = "zad_quiet_channel";

/** اللحظات اللي بترن حتى في الهدوء: جرعة، سكر، نداء طوارئ، ميعاد مستعجل. (تعارض المواعيد مالوش إشعار موبايل لسه.) */
export const URGENT_PUSH_MOMENTS: ReadonlySet<string> = new Set([
  "dose_due", "dose_nudge", "dose_missed", "dose_missed_again", "family_dose_missed", "guardian_dose_missed",
  "urgent_dose_unconfirmed", "urgent_appointment_unconfirmed", "child_appointment_check",
  "urgent_child_appointment_unconfirmed", "urgent_sos_unacked", "urgent_glucose_check", "urgent_glucose_unacked",
]);

/** صح لو الإشعار ده لازم يرن في الهدوء. `critical` من سقف الانتباه، و`route: glucose` من لحظات السكر. */
export function isUrgentPush(data?: Record<string, string>, critical = false): boolean {
  // A reminder the customer set for this hour rings; one that repeats every hour does not wake the house.
  if (data?.moment === "appointment_soon" && data.recurrence !== "hourly") return true;
  return critical || URGENT_PUSH_MOMENTS.has(data?.moment ?? "") || data?.route === "glucose";
}

/** هل الإشعار ده لازم يتبعت صامت دلوقتي؟ */
export function shouldSendQuiet(
  nowMs: number, tz: string, window: QuietWindow, data?: Record<string, string>, critical = false,
): boolean {
  return !isUrgentPush(data, critical) && isQuietHourIn(localHourIn(tz, nowMs), window);
}

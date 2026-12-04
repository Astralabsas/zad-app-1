// E33 7.5: أقول ولا أسكت. قرار واحد صافي: أهمية × ثقة × (١ − تكلفة المقاطعة). المستلم هو صاحب المهمة، والتوقيت
// نومه (quiet). المستعجل مايتسكتش عنه أبداً. اللي يعدّي من هنا بيدخل ميزانية الانتباه (attentionBudget.planMessages).

export interface SpeakInput {
  /** 0..1 */
  importance: number;
  /** 0..1: قد إيه متأكدين إنها تنفع البيت ده. */
  confidence: number;
  /** 0..1 */
  interruptCost: number;
  urgent: boolean;
  quiet: boolean;
}

export interface SpeakDecision {
  speak: boolean;
  why: "urgent" | "worth_it" | "quiet_hours" | "low_value";
  score: number;
}

export const SPEAK_MIN = 0.08;
/** ثقة نوع لسه مالوش نتايج كفاية. */
export const DEFAULT_CONFIDENCE = 0.8;
/** أقل عدد إرسال قبل ما نتيجة البيت تغيّر الثقة. */
export const CONFIDENCE_MIN_SENT = 10;

const clamp = (x: number) => Math.min(1, Math.max(0, x));
const round3 = (x: number) => Math.round(x * 1000) / 1000;

export function speakDecision(m: SpeakInput): SpeakDecision {
  const score = round3(clamp(m.importance) * clamp(m.confidence) * (1 - clamp(m.interruptCost)));
  if (m.urgent) return { speak: true, why: "urgent", score };
  if (m.quiet) return { speak: false, why: "quiet_hours", score };
  return score >= SPEAK_MIN ? { speak: true, why: "worth_it", score } : { speak: false, why: "low_value", score };
}

/** أولوية المنسّق (٠ الأهم .. ٤) ⇒ أهمية. */
export function importanceOfPriority(priority: number): number {
  return [1, 0.9, 0.7, 0.5, 0.3][Math.min(4, Math.max(0, Math.round(priority)))];
}

/** نسبة اللي البيت اتعمل بيه من النوع ده (zad_kind_outcomes). */
export function confidenceOf(o: { sent: number; acted: number } | null | undefined): number {
  if (!o || !(o.sent >= CONFIDENCE_MIN_SENT)) return DEFAULT_CONFIDENCE;
  return (o.acted + 1) / (o.sent + 2);
}

/** كل رسالة وصلته النهارده ربع، وساعة مابيردش فيها ربع. */
export function interruptCostOf(sentToday: number, responsiveNow: boolean): number {
  return Math.min(0.75, 0.25 * Math.max(0, sentToday) + (responsiveNow ? 0 : 0.25));
}

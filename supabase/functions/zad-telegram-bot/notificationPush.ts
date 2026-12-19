// البوت بيتكلم مع كل إشعار: قرار الإرسال لإشعار واحد من app_notifications (التريجر بيبعته لـ?job=notification_push).
// من غير شبكة: اللقطة بتتحقن. القواعد: مفيش تكرار (إشعار = رسالة)، مفيش في ساعات النوم (الكتم بيتطبّق عند الكاتب: الريستوك مابيكتبش إشعار لو مكتوم)، وسقف يومي (حارس الكلفة).
// النص هو نص الإشعار نفسه: مابنضيفش مصدر ولا مين عمل إيه.
import { CROSS_PATH_GAP_MINUTES, isQuietHourIn, localHourIn, quietWindowOf } from "../zad-brain/shared.ts";

/** سقف رسايل الإشعارات في ٢٤ ساعة لكل عميل. فوقه الإشعار يفضل في التطبيق بس. */
export const DAILY_NOTIFICATION_PUSH_CAP = 12;

export interface PushContext {
  /** الإشعار ده اتسجّل قبل كده (المفتاح = id الإشعار). */
  alreadyClaimed: boolean;
  tz: string;
  sleepBed: string | null;
  sleepWake: string | null;
  sentLast24h: number;
  /** آخر رسالة طلعت للعميل من أي مسار (recentOutbound + latestOutboundMs)، أو null. */
  lastOutboundMs?: number | null;
}

/** أقل مسافة بين أي رسالتين من غير طلب العميل، مهما كان المسار (نفس رقم pacingDecision). */
export const PUSH_GAP_MS = CROSS_PATH_GAP_MINUTES * 60_000;
/** إشعار اتأجل أكتر من كده بقى قديم: يفضل في التطبيق بس. */
export const HELD_PUSH_MAX_AGE_MS = 6 * 3_600_000;
/** الأسباب اللي بتتأجل (مش بتتلغي): الكرون كل دقيقتين بيعيد المحاولة. */
export const HELD_PUSH_REASONS = ["quiet_hours", "too_soon"] as const;

export type PushDecision =
  | { send: true }
  | { send: false; reason: "duplicate" | "quiet_hours" | "too_soon" | "daily_cap" };

/** ترحيب الباقة (zad_plan_welcome): رد على دفع العميل دلوقتي، فمابيستناش ساعات النوم ولا السقف. */
export function isPlanWelcome(title: string): boolean {
  return /^(أهلاً بيك في الباقة |Welcome to Zad |Zad \S+ paketine hoş geldin)/.test(title.trim());
}

/** جرعة دوا أو أمان الأولاد/طوارئ: مابتتأجلش ولا بتتلغي («الدوا قرب يخلص» مش منهم: بيستنى الصبح). */
export function isSafetyNotice(title: string): boolean {
  return /جرعة|جرعات|موعد دوا|طوارئ|SOS|خرج من المدرسة/.test(title);
}

export function decideNotificationPush(c: PushContext, nowMs: number, title = ""): PushDecision {
  if (c.alreadyClaimed) return { send: false, reason: "duplicate" };
  if (isPlanWelcome(title) || isSafetyNotice(title)) return { send: true };
  if (isQuietHourIn(localHourIn(c.tz, nowMs), quietWindowOf(c.sleepBed, c.sleepWake))) {
    return { send: false, reason: "quiet_hours" };
  }
  if (c.lastOutboundMs != null && nowMs - c.lastOutboundMs < PUSH_GAP_MS) return { send: false, reason: "too_soon" };
  if (c.sentLast24h >= DAILY_NOTIFICATION_PUSH_CAP) return { send: false, reason: "daily_cap" };
  return { send: true };
}

export function notificationText(title: string, body: string): string {
  const t = title.trim();
  const b = body.trim();
  return t && b ? `${t}\n\n${b}` : t || b;
}

/** معرّف الإشعار لازم UUID: ده مفتاح التكرار. */
export function validNotificationId(v: unknown): v is string {
  return typeof v === "string" && /^[0-9a-fA-F-]{36}$/.test(v);
}

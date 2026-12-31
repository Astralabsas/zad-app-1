// The commercial gate. One place, because agent_turn is the funnel every text request
// reaches — the app's chat screen and the Telegram bot both arrive here — so gating it
// here gates both surfaces without either of them holding a copy of the rule.
//
// The split this makes is the product's central bet: logging is free forever, thinking
// is what costs. "صرفت ٥٠ جنيه قهوة" must never be metered — it is the habit the whole
// app depends on, and a customer who hits a paywall while recording a coffee stops
// recording coffee. "حلل مصاريفي" is the expensive call and the one worth selling.
//
// The classification is deliberately a regex and not a model call. Asking a model whether
// a request is expensive costs a model call, which is the thing being rationed.
import { type AdInvitation, adInvitation } from "../_shared/ssvAdPolicy.ts";

/** What zad_entitlement_consume charges the request against. */
export type EntitlementKind = "brain" | "scan" | "chat" | "voice";
export type MessageEntitlementKind = EntitlementKind | "routine";

export interface EntitlementDecision {
  allowed: boolean;
  reason: string;
  tier?: string;
  left?: number;
  /** What the request costs in «محاولات» (chat 1, scan 2, brain 3). */
  cost?: number;
  ad_watch_count?: number;
  ads_per_session?: number;
  next_weekly_free_at?: string;
  cycle_reset_at?: string;
  session_expires_at?: string;
}

// Recording something that happened. Checked FIRST and wins outright: a sentence can
// easily contain both a verb of record and an analytical word ("سجل ٥٠ قهوة وقوللي رأيك")
// and charging the deep rate for that would meter the free path through the back door.
const ROUTINE_LOG = new RegExp(
  [
    "صرفت", "دفعت", "اشتريت", "خدت", "اتخصم", "حوّلت", "حولت", "قبضت", "استلمت",
    "سجل", "سجّل", "ضيف", "أضف", "اضف", "زوّد", "زود", "احذف", "امسح", "عدّل", "عدل",
    "خلص", "خلصت", "فاضل عندي", "اشترك",
  ].join("|"),
);

// Setting, moving or cancelling a reminder or an appointment (owner, 2026-10-28, ZAD_PLAN
// 8c.1): free like recording an expense — Zad is the customer's organiser before it is
// anything else. Asking about them ("عندي إيه بكرة؟") is a question and still costs.
const REMINDER = new RegExp(
  [
    "فكرني", "فكّرني", "فكرنى", "ذكرني", "ذكّرني", "نبهني", "نبّهني", "صحيني", "صحّيني",
    "remind me",
    "عندي ميعاد", "عندي موعد", "حطلي ميعاد", "حط ميعاد", "احجزلي ميعاد",
    "أجّل", "اجّل", "أجل الميعاد", "اجل الميعاد", "أجل الموعد", "اجل الموعد",
    "الغي الميعاد", "ألغي الميعاد", "الغي الموعد", "ألغي الموعد", "الغي التذكير", "ألغي التذكير",
    "شيل الميعاد", "شيل التذكير",
  ].join("|"),
  "i",
);

// Asking Zad to reason over the data rather than store a fact in it.
const DEEP_ANALYSIS = new RegExp(
  [
    "حلل", "حلّل", "تحليل", "حللي", "حلّلي",
    "توقع", "توقّع", "توقعات", "متوقع", "هيحصل", "الشهر الجاي", "الشهر القادم",
    "نصيحة", "انصحني", "رأيك", "ايه رأيك", "إيه رأيك",
    "خطة", "خطط", "خطّة", "استراتيجية",
    "قارن", "مقارنة", "الفرق بين",
    "أوفر", "اوفر", "التوفير", "وفرلي", "وفّرلي", "أقلل", "اقلل",
    "تقرير", "ملخص شامل", "نظرة شاملة",
    "ليه صرفت", "ليه فلوسي", "فين فلوسي", "راحت فين",
    "هل أقدر", "هل اقدر", "أعرف أشتري", "اعرف اشتري",
  ].join("|"),
);

/**
 * Which bucket this message spends from. Not a security decision on its own — the SQL
 * function is what actually authorizes — just which price to quote it at.
 */
/**
 * حسابات الاختبار مابتاخدش من «محاولات» العملاء: فحص القبول بعد كل نشر والتقييم الليلي بيلفّوا على
 * حساب الاختبار (وحساب الطفل بتاع التقييم). ٢٨/١٠ الحساب خلّص الـ`chat_left` بتاعه في نص الشهر، فكل حالة
 * محتاجة الموديل رجعت «🔒 خلصت محاولات باقتك» — الفحص بقى أحمر من غير ما الكود يتغير. سقفهم هو
 * `zad_test_turn_take` (ZAD_PLAN ٣.٧) مش الباقة.
 */
export function quotaExempt(userId: string, testUserIds: ReadonlyArray<string | null | undefined>): boolean {
  return testUserIds.some((id) => !!id && id.trim() === userId);
}

export function classifyMessage(message: string): MessageEntitlementKind {
  const text = (message ?? "").trim();
  if (!text) return "chat";
  if (ROUTINE_LOG.test(text) || REMINDER.test(text)) return "routine";
  if (DEEP_ANALYSIS.test(text)) return "brain";
  return "chat";
}

/**
 * Charges the request. Fails OPEN on an infrastructure error, deliberately: if the RPC
 * itself is broken, a customer who paid should still get their answer. The failure mode
 * of failing closed here is every user locked out of a working product by a bug in the
 * billing layer, which is strictly worse than a few unmetered calls. The error is logged
 * loudly so the bug is visible rather than silently absorbed.
 */
export async function consume(
  // deno-lint-ignore no-explicit-any
  sb: any,
  userId: string,
  kind: EntitlementKind,
  tz = "UTC",
): Promise<EntitlementDecision> {
  try {
    const { data, error } = await sb.rpc("zad_entitlement_consume", {
      p_user: userId,
      p_kind: kind,
      p_tz: tz,
    });
    if (error) {
      console.error("zad_entitlement_consume failed, failing open:", error.message);
      return { allowed: true, reason: "gate_unavailable" };
    }
    return data as EntitlementDecision;
  } catch (e) {
    console.error("zad_entitlement_consume threw, failing open:", e);
    return { allowed: true, reason: "gate_unavailable" };
  }
}

/**
 * The message a locked-out customer reads. Written to sell rather than to scold, and to
 * name the two ways out in the order the customer is most likely to take them.
 *
 * Since 20261012020000 every request is priced in one balance, «محاولات», so the
 * message says what this one costs, what is left, and when the free balance comes back —
 * a paywall with no time on it reads as "never". Since 20261234010000 the free plan
 * refills every day (30 messages), so no free message may say «الشهر ده» or a
 * fixed count: the server owns the numbers, the message gives the time.
 * `quota_exhausted` is the paid monthly wall; a free row only reaches it through an
 * older server, and then it reads as the daily refill too.
 * `tz` is the account's market zone, so the time is the one on the customer's wall.
 */
export function lockedReply(d: EntitlementDecision, tz = "UTC", ad?: AdInvitation, lang: "ar" | "en" | "tr" = "ar"): string {
  if (lang === "en") return lockedReplyEn(d, tz, ad);
  if (lang === "tr") return lockedReplyTr(d, tz, ad);
  if (d.reason === "retry_limit") {
    return "الرسالة دي اتعادت كتير — اكتبها من جديد.";
  }
  if (d.reason === "premium_only") {
    return "الميزة دي متاحة للمشتركين. افتح التطبيق واشترك عشان تفعّلها.";
  }
  if (d.reason === "quota_exhausted" && d.tier !== "free") {
    const when = d.cycle_reset_at ? ` رصيدك بيتجدد ${arabicDate(d.cycle_reset_at, tz)}.` : "";
    return `خلصت محاولات باقتك الشهر ده.${when} تقدر ترقّي باقتك من التطبيق.`;
  }
  const need = typeof d.cost === "number" && typeof d.left === "number"
    ? `الطلب ده محتاج ${attempts(d.cost)} وفاضل معاك ${attempts(d.left)}.`
    : "خلص رصيد محاولاتك دلوقتي.";
  const refill = d.cycle_reset_at
    ? ` رصيدك المجاني بيتجدد لوحده الساعة ${arabicTime(d.cycle_reset_at, tz)} (كل يوم).`
    : " رصيدك المجاني بيتجدد لوحده كل يوم.";
  const weekly = d.next_weekly_free_at
    ? `واستشارتك الأسبوعية المجانية الجاية ${arabicDate(d.next_weekly_free_at, tz)}.`
    : "";
  if (ad && !ad.show) {
    // ZAD_SSV_ONLY_ADS: no ad invitation here (child / care); the limit and the refill time stay.
    return [need + refill, "", "والاشتراك بيفتح زاد من غير الحد ده.", ...(weekly ? [weekly] : [])].join("\n");
  }
  const lines = [
    need + refill,
    "",
    (ad?.badge ? `${ad.badge} — ` : "") +
      "تقدر تشوف إعلان قصير من التطبيق وتاخد محاولات على طول، أو تشترك وتستخدم زاد من غير إعلانات.",
  ];
  if (weekly) lines.push(weekly);
  return lines.join("\n");
}

function lockedReplyEn(d: EntitlementDecision, tz: string, ad?: AdInvitation): string {
  if (d.reason === "retry_limit") return "This message was retried too many times — please send it again.";
  if (d.reason === "premium_only") return "This feature is for subscribers. Open the app to subscribe and unlock it.";
  if (d.reason === "quota_exhausted" && d.tier !== "free") {
    const when = d.cycle_reset_at ? ` Your balance resets on ${formatDate(d.cycle_reset_at, tz, "en-US", "soon")}.` : "";
    return `You've used all your plan's attempts for this month.${when} You can upgrade in the app.`;
  }
  const need = typeof d.cost === "number" && typeof d.left === "number"
    ? `This request needs ${attemptsEn(d.cost)} and you have ${attemptsEn(d.left)} left.`
    : "You're out of attempts for now.";
  const refill = d.cycle_reset_at
    ? ` Your free balance refills at ${formatTime(d.cycle_reset_at, tz, "en-US", "soon")} (daily).`
    : " Your free balance refills daily.";
  const weekly = d.next_weekly_free_at ? `Your next free weekly consultation is on ${formatDate(d.next_weekly_free_at, tz, "en-US", "soon")}.` : "";
  if (ad && !ad.show) return [need + refill, "", "Subscribing unlocks Zad without this limit.", ...(weekly ? [weekly] : [])].join("\n");
  const lines = [
    need + refill,
    "",
    (ad?.badge ? `${ad.badge} — ` : "") + "Watch a short ad in the app for instant attempts, or subscribe to use Zad ad-free.",
  ];
  if (weekly) lines.push(weekly);
  return lines.join("\n");
}

function lockedReplyTr(d: EntitlementDecision, tz: string, ad?: AdInvitation): string {
  if (d.reason === "retry_limit") return "Bu mesaj çok fazla tekrarlandı — lütfen yeniden gönderin.";
  if (d.reason === "premium_only") return "Bu özellik abonelere özel. Etkinleştirmek için uygulamayı açıp abone olun.";
  if (d.reason === "quota_exhausted" && d.tier !== "free") {
    const when = d.cycle_reset_at ? ` Hakkınız ${formatDate(d.cycle_reset_at, tz, "tr-TR", "yakında")} tarihinde yenilenir.` : "";
    return `Bu ayki paket hakkınızı kullandınız.${when} Uygulamadan paketinizi yükseltebilirsiniz.`;
  }
  const need = typeof d.cost === "number" && typeof d.left === "number"
    ? `Bu istek ${Math.max(0, Math.floor(d.cost))} hak gerektiriyor, kalan hakkınız ${Math.max(0, Math.floor(d.left))}.`
    : "Şu an kullanım hakkınız kalmadı.";
  const refill = d.cycle_reset_at
    ? ` Ücretsiz hakkınız ${formatTime(d.cycle_reset_at, tz, "tr-TR", "yakında")} saatinde yenilenir (günlük).`
    : " Ücretsiz hakkınız her gün yenilenir.";
  const weekly = d.next_weekly_free_at ? `Bir sonraki ücretsiz haftalık danışmanlığınız ${formatDate(d.next_weekly_free_at, tz, "tr-TR", "yakında")} tarihinde.` : "";
  if (ad && !ad.show) return [need + refill, "", "Abone olarak Zad'ı bu sınır olmadan kullanabilirsiniz.", ...(weekly ? [weekly] : [])].join("\n");
  const lines = [
    need + refill,
    "",
    (ad?.badge ? `${ad.badge} — ` : "") + "Anında hak kazanmak için uygulamada kısa bir reklam izleyin veya reklamsız kullanmak için abone olun.",
  ];
  if (weekly) lines.push(weekly);
  return lines.join("\n");
}

function attemptsEn(n: number): string {
  const k = Math.max(0, Math.floor(n));
  return k === 1 ? "1 attempt" : `${k} attempts`;
}

function formatDate(iso: string, tz: string, locale: string, fallback: string): string {
  try {
    return new Date(iso).toLocaleDateString(locale, { day: "numeric", month: "long", timeZone: tz });
  } catch {
    return fallback;
  }
}

function formatTime(iso: string, tz: string, locale: string, fallback: string): string {
  try {
    return new Date(iso).toLocaleTimeString(locale, { hour: "numeric", minute: "2-digit", timeZone: tz });
  } catch {
    return fallback;
  }
}

export { type AdInvitation, adInvitation };

/** «محاولة واحدة»، «محاولتين»، «٣ محاولات»، «١١ محاولة» — the noun agrees with the count. */
export function attempts(n: number): string {
  const k = Math.max(0, Math.floor(n));
  if (k === 0) return "ولا محاولة";
  if (k === 1) return "محاولة واحدة";
  if (k === 2) return "محاولتين";
  const num = k.toLocaleString("ar-EG");
  return k <= 10 ? `${num} محاولات` : `${num} محاولة`;
}

function arabicDate(iso: string, tz = "UTC"): string {
  try {
    return new Date(iso).toLocaleDateString("ar-EG", { day: "numeric", month: "long", timeZone: tz });
  } catch {
    return "قريب";
  }
}

function arabicTime(iso: string, tz = "UTC"): string {
  try {
    return new Date(iso).toLocaleTimeString("ar-EG", { hour: "numeric", minute: "2-digit", timeZone: tz });
  } catch {
    return "قريب";
  }
}

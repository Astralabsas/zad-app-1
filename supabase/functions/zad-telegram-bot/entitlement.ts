// قفل الصوت والصور على تليجرام.
//
// النص بيتحاسب في zad-brain (نفس البوابة اللي شات التطبيق بيعدي منها)، فالملف ده
// مسؤول عن الحاجتين اللي البوت بينفذهم بنفسه من غير ما يعدي على العقل: الرسالة
// الصوتية وصورة الفاتورة. الاتنين بيروحوا لـ zad-core-intelligence مباشرة، يعني من
// غير الفحص ده مفيش أي حاجة بتمنع مستخدم مجاني من تفريغ صوت ومسح فواتير بلا حدود
// من برّه التطبيق.
//
// ودول بالظبط أغلى وأهم ميزتين للعميل وهو برّه البيت — تسجيل صوتي وهو ماشي، أو تصوير
// فاتورة في المطعم — فهما اللي بيبيعوا الاشتراك.

import { isMinorAccount } from "../_shared/minor.ts";
import { adInvitation, ssvOnlyAdsEnabled } from "../_shared/ssvAdPolicy.ts";

// deno-lint-ignore no-explicit-any
type Sb = any;

export type MediaKind = "voice" | "scan";

export interface MediaGate {
  allowed: boolean;
  reply?: string;
  /** اتخصم من الرصيد — يرجع لو الصورة مااتقرتش. */
  charged?: boolean;
  /** اتعدّت من صور اليوم المجانية. */
  freePhoto?: boolean;
}

const LOCKED_VOICE =
  "الرسايل الصوتية على تليجرام متاحة لمشتركي باقات زاد المميزة — أو تقدر تفتحها بإعلان واحد!\n\n" +
  "افتح تطبيق زاد → عقل زاد → \"افتح الصوت بإعلان\" — الإعلان الواحد بيفتحلك الصوت والصور 24 ساعة كاملة.\n" +
  "والكتابة العادية شغالة زي ما هي ومجاناً — ابعتلي \\\"صرفت ٥٠ قهوة\\\" وهسجلها فوراً.";

const LOCKED_PHOTO =
  "مسح الفواتير بالصور على تليجرام متاح لمشتركي الباقات — أو افتحه بإعلان واحد!\n\n" +
  "افتح تطبيق زاد → عقل زاد → \"افتح الصور بإعلان\" — إعلان واحد = يوم كامل فويس + صور.\n" +
  "وتقدر برضه تكتب الفاتورة هنا عادي ومجاناً.";

const EXHAUSTED_VOICE = "خلص رصيد الرسايل الصوتية في باقتك الشهرية. تقدر ترقّي باقتك من التطبيق.";
// voice_daily_cap بيرجع للباقات المدفوعة اللي ليها حد يومي بس (المجاني بقى كل ساعتين، VOICE_CYCLE_DONE).
const VOICE_TODAY_DONE = "خلصت أسئلتك الصوتية النهارده في باقتك — بترجع بكرة. اكتبلي عادي لحد ما ترجع.";
// المجاني كل ساعتين (20261110210000): ٣ أسئلة صوتية وصورتين، والإعلان في التطبيق بيزوّدهم.
const VOICE_CYCLE_DONE = "خلصت أسئلتك الصوتية (٣ كل ساعتين في الباقة المجانية) — بترجع لوحدها. اكتبلي عادي، أو افتح التطبيق وشاهد إعلان تاخد سؤال صوتي زيادة.";
const IMAGES_CYCLE_DONE = "خلصت صورك المجانية (٢ كل ساعتين) — بترجع لوحدها. تقدر تكتب الفاتورة هنا، أو تشاهد إعلان في التطبيق وتاخد صورة زيادة.";
const IMAGES_TODAY_DONE = "خلصت صور النهارده المجانية (٣ في اليوم) — بترجع بكرة. تقدر تكتب الفاتورة هنا، أو تشاهد إعلان في التطبيق وتاخد صورة زيادة.";
// مسح الصورة بمحاولتين من الرصيد الواحد (20261012020000).
const EXHAUSTED_PHOTO = "مسح الفاتورة محتاج محاولتين، ومحاولات باقتك خلصت الشهر ده. تقدر ترقّي باقتك من التطبيق.";

// 6.2 (ZAD_SSV_ONLY_ADS): نفس الحد وموعد الرجوع، من غير دعوة إعلان (قاصر).
const LOCKED_VOICE_NO_AD =
  "الرسايل الصوتية على تليجرام متاحة لمشتركي باقات زاد المميزة. والكتابة العادية شغالة زي ما هي ومجاناً.";
const LOCKED_PHOTO_NO_AD =
  "مسح الفواتير بالصور على تليجرام متاح لمشتركي الباقات. وتقدر تكتب الفاتورة هنا عادي ومجاناً.";
const VOICE_CYCLE_DONE_NO_AD = "خلصت أسئلتك الصوتية (٣ كل ساعتين في الباقة المجانية) — بترجع لوحدها. اكتبلي عادي لحد ما ترجع.";
const IMAGES_CYCLE_DONE_NO_AD = "خلصت صورك المجانية (٢ كل ساعتين) — بترجع لوحدها. تقدر تكتب الفاتورة هنا لحد ما ترجع.";
const IMAGES_TODAY_DONE_NO_AD = "خلصت صور النهارده المجانية (٣ في اليوم) — بترجع بكرة. تقدر تكتب الفاتورة هنا لحد ما ترجع.";

/**
 * 6.2: الرد اللي فيه دعوة إعلان. الفلاج مقفول = نفس النص بالحرف من غير أي قراية. مفتوح: قاصر = النص من غير
 * إعلان؛ غيره = نفس النص وبادج «إعلان» بلغة العميل في الأول. (مفيش نص هنا — صوت/صورة — فمفيش سياق رعاية.)
 */
async function adWording(sb: Sb, userId: string, withAd: string, noAd: string): Promise<string> {
  if (!ssvOnlyAdsEnabled()) return withAd;
  const minor = await isMinorAccount(sb, userId);
  let lang: string | null = null;
  if (!minor) {
    // اللغة مش مقروءة = البادج بالعربي؛ الرد نفسه لازم يوصل.
    try {
      const { data } = await sb.from("zad_users").select("ui_language").eq("id", userId).maybeSingle();
      lang = (data as { ui_language?: string | null } | null)?.ui_language ?? null;
    } catch { /* lang = null */ }
  }
  const ad = adInvitation(minor, "", lang);
  if (!ad) return withAd;
  return ad.show ? `${ad.badge} — ${withAd}` : noAd;
}

/**
 * بيتنادى **قبل** تنزيل الملف من تليجرام، مش بعده: التنزيل نفسه بيستهلك وقت وباندويدث
 * على مستخدم مقفول أصلاً، والأهم إنه بيوصل بايتات لـ zad-core-intelligence لو حد نسي
 * يفحص الرد.
 *
 * بيفشل **مقفول** هنا، بعكس بوابة zad-brain اللي بتفشل مفتوحة. السبب إن ده مسار مدفوع
 * بحت: لو الفحص وقع، إتاحته للكل معناها إن الميزة اللي بنبيعها بقت مجانية لأي حد
 * بيحاول في اللحظة دي. النص لسه شغال مجاناً في الحالة دي، فالعميل مش مقطوع.
 */
export async function mediaGate(sb: Sb, userId: string, kind: MediaKind): Promise<MediaGate> {
  const locked = kind === "voice" ? LOCKED_VOICE : LOCKED_PHOTO;
  const lockedWording = () =>
    adWording(sb, userId, locked, kind === "voice" ? LOCKED_VOICE_NO_AD : LOCKED_PHOTO_NO_AD);
  let status: Record<string, unknown> | null = null;
  try {
    const { data, error } = await sb.rpc("zad_entitlement_status", { p_user: userId });
    if (error) {
      console.error("zad_entitlement_status failed, failing closed:", error.message);
      return { allowed: false, reply: await lockedWording() };
    }
    status = data as Record<string, unknown>;
  } catch (e) {
    console.error("zad_entitlement_status threw, failing closed:", e);
    return { allowed: false, reply: await lockedWording() };
  }

  // الباقة المجانية مالهاش صور على تليجرام — رسالة ترقية. الفويس بقى زي التطبيق (قرار المالك ٣/١١): أسئلة
  // صوتية في اليوم من نفس العدّاد (zad_tiers.voice_daily)، فالفويس نوت بيتسمع ويترد عليه بدل رسالة الترقية.
  // من ١٠/١١ المجاني ليه صورتين كل ساعتين من نفس رصيد التطبيق (20261110210000)، فالصورة بتعدّي على
  // العدّاد بدل رسالة الترقية؛ باقة من غير وسائط لسه مقفولة.
  const free = status?.tier === "free";
  if (status?.telegram_media !== true && kind !== "voice" && !free) return { allowed: false, reply: await lockedWording() };

  // مشترك: الرصيد الشهري هو اللي بيتخصم منه. الخصم بيحصل هنا عشان نفس السبب — قبل
  // ما نصرف على تنزيل الملف والنداء على الموديل.
  try {
    const { data, error } = await sb.rpc("zad_entitlement_consume", { p_user: userId, p_kind: kind });
    if (error) {
      console.error("zad_entitlement_consume failed, failing closed:", error.message);
      return { allowed: false, reply: await lockedWording() };
    }
    const d = data as { allowed?: boolean; reason?: string; free_photo?: boolean };
    if (d?.allowed === true) return { allowed: true, charged: d.reason === "quota", freePhoto: d.free_photo === true };
    // المجاني ٦ أسئلة صوتية في اليوم (20261103230000؛ كانت ٣ من 20261028020000) — حتى بتصريح الإعلان القديم.
    if (d?.reason === "voice_daily_cap") return { allowed: false, reply: VOICE_TODAY_DONE };
    if (d?.reason === "voice_cycle_cap") {
      return { allowed: false, reply: await adWording(sb, userId, VOICE_CYCLE_DONE, VOICE_CYCLE_DONE_NO_AD) };
    }
    if (d?.reason === "image_day_cap") {
      return { allowed: false, reply: await adWording(sb, userId, IMAGES_TODAY_DONE, IMAGES_TODAY_DONE_NO_AD) };
    }
    if (d?.reason === "image_cycle_cap") {
      return { allowed: false, reply: await adWording(sb, userId, IMAGES_CYCLE_DONE, IMAGES_CYCLE_DONE_NO_AD) };
    }
    if (d?.reason === "quota_exhausted") {
      return { allowed: false, reply: kind === "voice" ? EXHAUSTED_VOICE : EXHAUSTED_PHOTO };
    }
    return { allowed: false, reply: await lockedWording() };
  } catch (e) {
    console.error("zad_entitlement_consume threw, failing closed:", e);
    return { allowed: false, reply: await lockedWording() };
  }
}

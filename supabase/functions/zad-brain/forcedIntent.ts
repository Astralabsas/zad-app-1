// forcedIntent.ts — «فكرني بكرة الساعة 9 الصبح اكلم الدكتور» والموديل رد «سويت لك تذكير» من غير أداة (ZAD_PLAN ٣.٣).
//
// التقييم ٢٥/١٠–٢/١١: log_reminder وdia_gulf_reminder فشلوا كل ليلة، وlog_appointment_relative وdia_saudi_reminder
// أغلب الليالي — وكيل العيلة (gemini-3.5-flash-lite) ردّ بكلام في اللفة الأولى وفي إعادة النية بأدوات المواعيد بس
// (callAgentModel مش بيجبر النداء)، فحارس unbackedReminderClaim بدّل الرد بـ«لسه ماسجلتش». الإعادة الإجبارية هنا
// زي forcedLog.ts: تذكير جديد صريح (كلمة تذكير أو ميعاد + وقت أو يوم)، مش سؤال ولا تعديل ولا مسح ⇒ محاولة واحدة
// بأداة add_appointment بس والنداء إجباري. الأداة نفسها بتتحقق من الوقت (validateTool) زي أي نداء.

import { ERRAND_SOMEONE } from "../_shared/errandWhy.ts";
import { occasionKindFrom } from "./occasionOps.ts";
import { saysMedicineCourse } from "./specialists.ts";

const normalize = (text: string) =>
  text.replace(/[ً-ٰٟـ]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه")
    .replace(/چ/g, "ج").toLowerCase();

/** طلب تذكير أو ميعاد جديد. */
const NEW_REMINDER = /(فكر|ذكر|نبه|صحي)(ني|يني|نى)|عندي (ميعاد|موعد|اجتماع|مشوار)|\bremind me\b/;
/** وقت أو يوم: «الساعة ٩»، «٧ الصبح»، «بكرة»، «باجر»، «الخميس»، «بعد ساعتين». */
const WHEN = /الساعه\s*[0-9٠-٩]|[0-9٠-٩]{1,2}(:[0-9٠-٩]{2})?\s*(الصبح|الظهر|العصر|المغرب|بالليل|صباحا|مساء|ص|م)(\s|$)|(^|\s)(بكره|بكرا|باكر|باجر|بعد بكره|النهارده|اليوم|الليله|السبت|الحد|الاحد|الاتنين|الاثنين|التلات|الثلاثاء|الاربع|الاربعاء|الخميس|الجمعه)(\s|$)|(بعد|كمان)\s*([0-9٠-٩]+|ساعه|ساعتين|نص ساعه|ربع ساعه)|\b(tomorrow|tonight|at \d)/;
/** سؤال، أو تعديل/إلغاء ميعاد موجود — مكانه find/update/delete مش add. */
const NOT_NEW = /[؟?]|(^|\s)(امتي|امتى|ايه|كام|هل|فين)(\s|$)|الغي|امسح|احذف|شيل|اجل|غير|عدل|بدل|خليه|خليها|كنسل/;

/** اللفة دي تستاهل محاولة إجبار add_appointment؟ */
export function wantsForcedReminder(message: string): boolean {
  const m = normalize(message ?? "").trim();
  if (!m || m.length > 160 || NOT_NEW.test(m)) return false;
  return NEW_REMINDER.test(m) && WHEN.test(m);
}

/** «ضيف شراب كحة لبنتي في الصيدلية»، «زود عيش ع اللسته» (التقييم ٢/١١): نفس النمط — الوكيل ادّعى الإضافة من غير أداة. */
const ADD_REQUEST = /(^|\s)(ضيف|ضف|اضف|اضيف|زود|حط|سجل)(\s|$)/;

/** الأدوات اللي بتتجبر، والرد لو اتنفذت — الإيصال (✅) تحته بيقول اللي اتسجل بالظبط. */
export const FORCED_REPLIES = {
  add_appointment: "تمام، هفكّرك في وقته.",
  add_pharmacy_item: "تمام، ضفته.",
  add_shopping_item: "تمام، ضفته للقايمة.",
  relay_to_partner: "وصّلت الرسالة.",
  remind_member: "تمام، بعت الطلب لأهل البيت.",
  remember: "تمام، حفظتها.",
  plan_occasion: "",
} as const;
export type ForcedTool = keyof typeof FORCED_REPLIES;

/** ملحوظة «الصرف مستني موافقة صاحب فلوس البيت» من نتيجة remind_member، أو undefined. */
export function moneyNoteIn(result: unknown): string | undefined {
  return typeof result === "string" ? result.match(/المبلغ [^.]*?: الصرف مستني موافقة صاحب فلوس البيت قبل ما يتدفع\./)?.[0] : undefined;
}

/** رد الإجبار + ملحوظة موافقة الصرف لو نتيجة الأداة فيها (moneyNote في execMemberHandoff): العميل لازم يعرف إن الدفع مستني. */
export function forcedReply(tool: ForcedTool, result: unknown): string {
  const note = moneyNoteIn(result);
  return note ? `${FORCED_REPLIES[tool]} ${note}` : FORCED_REPLIES[tool];
}

/** فيه رسالة تتبعت فعلاً: مش «أقول لماما إيه؟» ولا «ابعت لأحمد ٥٠٠ جنيه» (تحويل فلوس). */
function relayHasText(message: string): boolean {
  const m = normalize(message ?? "").trim();
  if (m.length > 400 || m.split(/\s+/).length < 4) return false;
  return !/(^|\s)(ايه|اي حاجه)\s*[؟?]?$/.test(m) && !/[0-9٠-٩]\s*(جنيه|ريال|درهم|دينار|ليره|دولار)|حول|تحويل/.test(m);
}

/** «افتكر إن اسم قطتي…»: الموديل كان بيرد «عدلتها وسجلت» من غير remember (فحص الإنتاج ٢١/١٢، والأم جوه عيلة). */
const OCCASION_PLAN_ASK = /(جهز|نجهز|خطه|خطط|نخطط|رتب|نرتب|وزع|استعد|نستعد)/;
const THAT = "(ان|اني|انه|انها|اننا|انك|انكم|انهم|انو)\\s";
const REMEMBER_REQUEST = new RegExp(`^(لو سمحت\\s+)?(افتكر|احفظ|خلي في بالك|خليك فاكر)(ي)?\\s+${THAT}`);
/** «خد بالك إن…»، «متنساش إن…»، «تذكر إننا…»، «افتكر: …» — دول كمان تذكير لو فيهم ميعاد («متنساش تفكرني بكره»). */
const REMEMBER_OR_REMIND = new RegExp(
  `^(لو سمحت\\s+)?(((خد|خدي) بالك|حط(ي)? في بالك|متنساش|ماتنساش|متنسيش|ماتنسيش|لا تنسي?|تذكري?)(\\s+كده)?\\s+${THAT}|(افتكر|احفظ|تذكر)(ي)?(\\s+كده(\\s*:|\\s)|\\s*:)\\s*\\S)`,
);

/** طلب «افتكر الحقيقة دي»، مش تذكير بوقت. */
function asksToRemember(r: string): boolean {
  if (REMEMBER_REQUEST.test(r)) return true;
  return REMEMBER_OR_REMIND.test(r) && !WHEN.test(r) && !NEW_REMINDER.test(r);
}

/**
 * الأداة اللي تتجبر لو اللفة خلصت من غير ولا كتابة، أو null. [hints] = intentToolHints للرسالة: الصيدلية والقايمة
 * بييجوا منها (MEDICINE_ADD_INTENT / SHOPPING_ADD_INTENT)، بشرط طلب إضافة صريح ومش سؤال ولا مسح.
 */
export function forcedIntentTool(message: string, hints: readonly string[]): ForcedTool | null {
  if (wantsForcedReminder(message)) return "add_appointment";
  const r = normalize(message ?? "").trim();
  if (r.length <= 300 && !/[؟?]/.test(r) && asksToRemember(r)) return "remember";
  // «جهّزلنا خطة العيد ووزّع المهام»: الموديل رد «بعت لكل واحد» من غير plan_occasion (فحص الإنتاج ٢١/١٢).
  if (r.length <= 300 && OCCASION_PLAN_ASK.test(r) && occasionKindFrom(r)) return "plan_occasion";
  if (hints.includes("relay_to_partner") && relayHasText(message)) return "relay_to_partner";
  const m = normalize(message ?? "").trim();
  // «محتاجين لبن، حد يجيبه وهو راجع»: الموديل كان بيرد بكلام أو يضيف للقايمة، والطلب ماكانش بيوصل لحد (تست الإنتاج ٢١/١٢).
  if (m && m.length <= 160 && hints.includes("remind_member") && ERRAND_SOMEONE.test(m)) return "remind_member";
  if (!m || m.length > 160 || NOT_NEW.test(m)) return null;
  if (hints.includes("add_pharmacy_item") && saysMedicineCourse(message)) return "add_pharmacy_item";
  if (!ADD_REQUEST.test(m)) return null;
  if (hints.includes("add_pharmacy_item")) return "add_pharmacy_item";
  if (hints.includes("add_shopping_item")) return "add_shopping_item";
  return null;
}

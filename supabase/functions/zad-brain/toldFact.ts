// toldFact.ts — the customer only TELLS Zad something («السباك اسمه رامي»، «حازم عنده حساسية من الفول») and the
// turn ends with nothing saved: a refused technician without a phone, a false «مسجّلها», or «ماعملتش ده… القايمة ولا
// الصيدلية؟» (production, made-up account). The code then saves it through `remember`, which keeps all its checks.

import { bareMoneyLog, MONEY_VERB, QUESTION, REFUSAL_SHAPE } from "./forcedLog.ts";
import { adviceQuestion, scamMessage, transferRequest } from "./moneySafety.ts";
import { mentionsLifeFact } from "./specialists.ts";

const normalize = (text: string) =>
  text.replace(/[ً-ٰٟـ]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").toLowerCase();

export const FACT_NOT_SAVED_REPLY = "لسه ماحفظتهاش، قولهالي تاني.";

const ASKING = /(^|\s)(وش|ويش|شو|ايش|مين|منو|فين|وين|امتي|متي|ليه|ليش)(\s|$)/;
/** An order, a wish or an appointment has its own tool and its own honest failure. */
const ORDER = /(^|\s)و?(ضيف|ضيفي|اضف|امسح|امسحي|احذف|شيل|شيلي|سجل|سجلي|فكرني|ذكرني|نبهني|ابعت|ابعتي|ارسل|قول|قولي|كلم|كلمي|اتصل|هات|هاتي|اطلب|احجز|غير|عدل|دور|دوري|شوف|شوفي|وريني|اعرض|عايز\S*|عاوز\S*|ابي|ابغي|ابغا|بدي|محتاج\S*|لازم|ممكن|ياريت|ميعاد|موعد|بكره|بكرا|باكر|باجر)(لي|ه|ها)?(?=$|[\s،,.!:])/;
const CURRENCY = /(جنيه|ريال|درهم|دينار|دولار|ليره)/;

const TRADE = "(سباك|كهربائي|كهربجي|نجار|ميكانيكي|دكتور|دكتوره|طبيب|طبيبه|فني|حلاق|مكوجي|جزار|بقال|فرن|مخبز|محل|صيدليه|مطعم|مدرسه|حضانه|بواب|سواق|مدرس|خياط|ورشه)";
/** «اسمه رامي» · «عنده حساسية من…» · «يتحسس من…» · «دكتور الأسنان هو…» · «وعيادته في المعادي». */
const FACT = new RegExp(
  "(^|\\s)و?(اسمه|اسمها|اسمهم|اسمو)\\s+\\S" +
    "|(عنده|عندها|عندي|عندهم|فيه|فيها|معاه|معاها)\\s+حساسيه(\\s|$)" +
    "|(^|\\s)(ب|بي|بت)?(ي|ت|ا)تحسس\\s+من\\s" +
    `|${TRADE}.*\\s(هو|هي)\\s+\\S|(^|\\s)(هو|هي)\\s+(ال)?${TRADE}` +
    "|(^|\\s)و?(عيادت|ورشت|دكان|محل)(ه|ها)\\s+(في|ف|ب|جنب|عند)(\\s|$)",
);
/** «سجّلتها»، «مسجّلها»، «هفتكرها»: the reply says it is kept. */
const CLAIMS_KEPT = /(^|\s)و?(مسجلها|مسجله|سجلتها|سجلته|سجلت|حفظتها|حفظته|اتحفظت|هحفظها|هفتكرها|هفتكر)(?=$|[\s،,.!:])/;

const OPENER = /^\s*(عل[ىي] فكر[ةه]|ملحوظ[ةه]( مهم[ةه])?|معلوم[ةه]( مهم[ةه])?|للعلم)\s*[:،,\-]?\s*/;

/**
 * The note to keep, or null. [reply] is what the model said; [technicianRefused] = it tried to save the person as a
 * technician and had no phone for them.
 */
export function toldFact(message: string, reply: string, technicianRefused = false): string | null {
  const note = (message ?? "").replace(OPENER, "").trim();
  if (note.length < 10 || note.length > 200) return null;
  const m = normalize(message);
  if (/[؟?]/.test(m) || QUESTION.test(m) || ASKING.test(m) || ORDER.test(m) || CURRENCY.test(m) || MONEY_VERB.test(m)) return null;
  if (REFUSAL_SHAPE.test(m) || bareMoneyLog(message) || adviceQuestion(message) || transferRequest(message) || scamMessage(message)) return null;
  const told = technicianRefused || FACT.test(m) || (mentionsLifeFact(message) && CLAIMS_KEPT.test(normalize(reply)));
  return told ? note : null;
}

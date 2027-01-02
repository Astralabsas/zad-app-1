// saidToKeep.ts — حاجات العميل قالها في نص كلامه وكانت بتضيع (تجربة الإنتاج ٢٦/١٢): يوم القبض، طريقة الدفع، والضمان.
// قواعد صافية من غير موديل؛ الكتابة نفسها بالأدوات الموجودة.

import { normalizeDigits } from "./fastPath.ts";

const normalize = (text: string) =>
  normalizeDigits(text ?? "").replace(/[\u064B-\u065F\u0670\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي")
    .replace(/ة/g, "ه").toLowerCase();

/** شرط أو كلام عن حد تاني: مش حقيقة عن العميل. */
const NOT_MINE = /(^|\s)و?(لو|اذا|افرض|كان|كنت|مش|قال|قالت|بيقول|بتقول)(\s|$)/;
/** «معايا ٢٤٠٠ جنيه لحد ما أقبض يوم ١»: فلوس العميل + لحد القبض + اليوم. */
const HAVE_UNTIL_PAY =
  /(^|\s)و?(معايا|معاي|معي|فاضلي|فاضل معايا|باقي معايا|باقيلي)\s+(بس\s+)?([0-9][0-9.,٬]*|الف|الفين)(\s+\S+){0,3}?\s+(لحد|لغايه|لين|حتي|علي|الي|قبل)\s*(ما\s+)?(اقبض|القبض|قبض|الراتب|راتب|المرتب|مرتب|المعاش|معاش)(\s+(ما\s+)?(ينزل|يجي|بينزل))?\s+يوم\s+([0-9]{1,2})(?![0-9])/;

/** يوم القبض لو الجملة قالته بوضوح مع الفلوس اللي معاه، وإلا null. */
export function statedPayDay(message: string): number | null {
  for (const sentence of normalize(message).split(/[.!?؟\n]+/)) {
    const day = NOT_MINE.test(sentence) ? 0 : Number(sentence.match(HAVE_UNTIL_PAY)?.at(-1) ?? 0);
    if (day >= 1 && day <= 31) return day;
  }
  return null;
}

const CASH = /(^|\s)و?(ب)?(ال)?(كاش|نقدي|نقدا|cash)(?=[\s.،,!]|$)/;
const NOT_CASH = /(^|\s)و?(ب)?(ال)?(كارت|كرت|فيزا|بطاقه|تحويل|انستاباي|محفظه)(?=[\s.،,!]|$)/;

/** الكلام سمّى هو دفع منين؟ null = ماقالش، أو قال الاتنين. */
export function walletNamed(message: string): "cash" | "other" | null {
  const m = normalize(message).replace(/(^|\s)مش\s+\S+/g, " ");
  const cash = CASH.test(m), other = NOT_CASH.test(m);
  return cash === other ? null : cash ? "cash" : "other";
}

/** الرد بيسأل «كاش ولا كارت؟». */
export function asksWallet(reply: string): boolean {
  return /كاش\s+(ولا|او|والا)\s+(ب)?(ال)?(كارت|فيزا|بطاقه)|(كارت|فيزا|بطاقه)\s+(ولا|او|والا)\s+(ب)?(ال)?كاش/.test(normalize(reply));
}

/** الكلام سمّى دفع منين والرد بيسأل عنه: السؤال بيتشال، ولو الرد كله هو السؤال فالكارت اللي يتراجع. */
export function withoutAskedWallet(reply: string, message: string, card: boolean): string {
  if (walletNamed(message) === null || !asksWallet(reply)) return reply;
  const kept = reply.split("\n").flatMap((line) => {
    if (!asksWallet(line)) return [line];
    const rest = line.split(/(?<=[.!?؟])\s+/).filter((s) => !asksWallet(s)).join(" ");
    return rest ? [rest] : [];
  }).join("\n").replace(/\n{3,}/g, "\n\n").trim();
  return kept || (card ? "راجع الكارت وأكّده." : reply);
}

const COUNT: Record<string, number> = { تلات: 3, تلاته: 3, ثلاث: 3, ثلاثه: 3, اربع: 4, خمس: 5, ست: 6, سته: 6 };
const GUARANTEE =
  /(^|\s)و?(ال)?ضمان(ه|ها)?\s+(لمده\s+|مده\s+)?(?:([0-9]{1,2}|تلاته?|ثلاثه?|اربع|خمس|سته?)\s*)?(شهرين|سنتين|شهور|اشهر|شهر|سنين|سنوات|سنه)(?=[\s.،,!]|$)/;

/** تاريخ انتهاء «الضمان ٣ شهور» من [today] (YYYY-MM-DD)، أو null. */
export function guaranteeUntil(message: string, today: string): string | null {
  const m = normalize(message);
  if (/[؟?]/.test(m) || /(^|\s)(لو|اذا)(\s|$)/.test(m)) return null;
  const hit = m.match(GUARANTEE);
  if (!hit) return null;
  const [, , , , , n, unit] = hit;
  const count = unit === "شهرين" || unit === "سنتين" ? 2 : n ? COUNT[n] ?? Number(n) : 1;
  if (!count) return null;
  const [y, mo, d] = today.split("-").map(Number);
  const months = count * (unit.startsWith("سن") ? 12 : 1);
  // آخر يوم في الشهر لو اليوم مش موجود فيه (٣١/١١).
  const last = new Date(Date.UTC(y, mo - 1 + months + 1, 0)).getUTCDate();
  return new Date(Date.UTC(y, mo - 1 + months, Math.min(d, last))).toISOString().slice(0, 10);
}

/** «صيانة تلاجة» ⇒ «تلاجة»: اسم الحاجة اللي الضمان عليها. */
export function guaranteedItem(title: string): string {
  return String(title ?? "").trim().replace(/^(صيانة|صيانه|تصليح|إصلاح|اصلاح)\s+/, "").slice(0, 60);
}

// The deterministic layer (gaps item 4).
//
// Most of what the customer types is not ambiguous. "سجل ٥٠ قهوة" and "ضيف لبن للقايمة" do not
// need a language model to understand — they need a regex and a SQL write (questions: systemAnswers.ts). Routing them
// through Gemini costs a request from a 20-per-day-per-key budget, adds a second of
// latency, and on the bad day (2026-08-15: 14 failures, all quota) returns nothing at all.
//
// So the model is for the ambiguous, and this is for the rest.
//
// ## The bar for matching is deliberately high
//
// A false positive here is worse than a miss. If "سجل ٥٠ قهوة بس متحسبهاش على الميزانية"
// matches the simple log pattern, the customer's actual instruction is silently dropped
// and they get a confirmation for something they did not ask for. A miss just costs one
// model call — the thing we already do today.
//
// So: every pattern is anchored to the whole message, anything with a conjunction or a
// second clause is refused, and anything left over goes to the model untouched.
//
// ## Money still gets confirmed
//
// A match goes through the same log_transaction tool: written at once with undo when the
// request is explicit, else the same confirmation card. The fast path changes who parsed
// the sentence, not who approves the spend.

import { bareMoneyLog, FUTURE_INTENT, QUESTION, REFUSAL_SHAPE } from "./forcedLog.ts";
import { adviceQuestion, scamMessage, transferRequest } from "./moneySafety.ts";
import { samePantryItem } from "./pantryMatch.ts";
import { type LocalNow, saidTime } from "./saidTime.ts";
import { productFamilyOf } from "../_shared/productKind.ts";

/** What the message turned out to be, or null when the model should handle it. */
export type FastIntent =
  | { kind: "log_expense" | "log_income"; amount: number; title: string; wallet: "cash" | "card" | null }
  | { kind: "relative_reminder"; minutes: number; title: string }
  | { kind: "clock_reminder"; at: string; tomorrow: boolean; title: string }
  | { kind: "shopping_add"; items: string[] }
  | { kind: "ran_out"; item: string }
  | { kind: "relay"; to: string; text: string }
  /** [title] = the expense named, [was] = its wrong amount as the customer said it; neither = the last one. */
  | { kind: "edit_expense"; amount: number; title: string | null; was: number | null }
  /** [day] null = the day it is already on. [title] null = the only appointment there is. */
  | { kind: "move_appointment"; title: string | null; at: string; day: "today" | "tomorrow" | null };

const ARABIC_INDIC = "٠١٢٣٤٥٦٧٨٩";
const EASTERN_ARABIC_INDIC = "۰۱۲۳۴۵۶۷۸۹";

/** ٥٠ and ۵۰ are both fifty. Postgres will not take either. */
export function normalizeDigits(input: string): string {
  let out = "";
  for (const ch of input) {
    const ai = ARABIC_INDIC.indexOf(ch);
    if (ai >= 0) { out += String(ai); continue; }
    const ei = EASTERN_ARABIC_INDIC.indexOf(ch);
    if (ei >= 0) { out += String(ei); continue; }
    out += ch;
  }
  return out;
}

/**
 * Anything that means the sentence carries more than one instruction. A message with any
 * of these goes to the model even if the rest of it looks like a clean match — "و" is the
 * one that matters most, since "سجل ٥٠ قهوة و٣٠ شاي" is two transactions and the naive
 * pattern would silently record one.
 */
// NOTE ON \b: JavaScript's word boundary is defined against [A-Za-z0-9_]. Arabic letters
// are not word characters, so `\bكمان\b` sits between two non-word positions and never
// matches — the first version of this file used \b throughout and every Arabic keyword
// guard was silently dead. Boundaries here are explicit: start/space before, space/end
// after.
const AR_START = "(?<=^|\\s)";
const AR_END = "(?=\\s|$)";
const MULTI_CLAUSE = new RegExp(
  "(\\sو|^و|،|,|\\+|؛|;|\\?|؟|" +
  AR_START + "(?:و?[اأآ]يضا|كمان|بعدين|ولا|بس|لكن)" + AR_END + ")",
);

/**
 * Verbs that mean "record this as spent". Deliberately not including bare "دفعت"/"اشتريت"
 * without an amount, and not including anything that could be a question.
 */
const LOG_VERB = /^(سجل|سجّل|سجلي|سجللي|اكتب|احسب|ضيف|أضف|log|add)\s+/;
/** «صرفت/دفعت…»: it already happened, so no «سجل» is needed (owner, 24/12). */
const SPENT_VERB = /^(?:صرفت|دفعت|سددت|اشتريت|شريت|جبت|طلبت|عبيت|تسوقت|صرفنا|دفعنا|سددنا|اشترينا|جبنا|طلبنا|عبينا|تسوقنا|اتعشينا|اتغدينا)\s+/;
/** Stripped from the title; «اتعشينا» stays, it is what was bought. */
const SPENT_PREFIX = /^(?:صرفت|دفعت|سددت|اشتريت|شريت|جبت|طلبت|عبيت|تسوقت|صرفنا|دفعنا|سددنا|اشترينا|جبنا|طلبنا|عبينا|تسوقنا)\s+/;
const INCOME_VERB = /^(?:قبضت|دخلي|(?:استلمت|جالي|نزلي)(?=.*(?:مرتب|راتب|مكاف|حافز|عمول)))\s+/;

const ADD_VERB = /^(ضيف|أضف|add)\s+/;
const MONEY_WORD = new RegExp(AR_START + "(?:جنيه|جنية|ريال|درهم|دينار|مصروف|egp|sar|aed|kwd|tl)" + AR_END);
/** A list, shelf or appointment the customer named: a job for the tools, so for the model. */
const HOUSEHOLD_WORD = /(مخزن|مخزون|قايم|قائم|موعد|ميعاد|pantry|inventory|shopping|list)/;

/** Matching text only: one spelling per letter. */
export function fold(s: string): string {
  return stripTashkeel(s).replace(/ـ/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").replace(/چ/g, "ج").toLowerCase();
}
/** Whole words, with the article and the one-letter prepositions glued to them. */
const words = (list: string) => new RegExp(`(?:^|\\s)(?:[وبفل]?ال|لل|عال|[وبفل])?(?:${list})(?=\\s|$)`);

/** Tied to another part of the home: the model's tools make those links (bill, debt, medicine, school). */
const HOME_TIED = words(
  "فاتوره|فواتير|ايجار|قسط|اقساط|تقسيط|اشتراك|نت|انترنت|كهربا|كهرباء|كهربه|مياه|ميه|غاز|انبوبه|بوتاجاز|مدرسه|مدارس|حضانه|مصاريف|درس|دوا|دواء|ادويه|علاج|صيدليه|" +
    "دكتور|دكتوره|طبيب|عياده|مستشفي|كشف|تحليل|اشعه|جمعيه|قرض|سلفه|دين|ديون|تامين|رصيد|شحن",
);
/** Another person: whose money it was is the model's to work out. */
const RELATIVE_WORD = words(
  "ماما|بابا|امي|ابويا|ابني|بنتي|مراتي|جوزي|اخويا|اختي|عيالي|ولادي|عيال|ولاد|صاحبي|صاحبتي|صحابي|جدي|جدتي|خالي|خالتي|عمي|عمتي",
);
/** «لأحمد», «لبنتي»: a ل word is somebody, unless it is one of these. */
const FOR_SOMEONE = /(?:^|\s)ل(?!حم|حوم|بن|يمون|انشون|عبه|لشغل|لبيت|لعربيه|لمطار|لمكتب|لسوق)/;
/** Not a finished, simple fact: negation, another day, a wish, a refund, a loss, somebody's loan or gift. */
const NOT_SIMPLE = new RegExp(
  "(?:^|\\s)(?:مش|ما|لا|لاء|لو|اذا|امبارح|امس|اول|بكره|بكرا|غدا|يوم|الاسبوع|الشهر|(?:ال)?شهري|كل|ادتني|اداني|اديت|اديته|خدت|اخدت|هات|اديني|ادينا|عطني|اعطني|عايز|عاوز|محتاج|لازم|نفسي|ممكن|" +
    "خد|اخد|ادي|ادالي|ادوني|المفروض|ضاع|ضاعت|اتسرق|اتسرقت|سرقوا|سرقوني|خسرت|اتنصب|" +
    "سعر|قصدي|غلط|امسح|احذف|الغي|رجع|رجعت|رجعلي|رجعولي|رجعتلي|استرد|استرديت|استرجعت|استرجاع|خصم|باقي|فاضل|معايا|عندي|ليا|عليا|سلف|سلفت|استلفت|كسبت|وفرت|حوشت|ميزانيه|هدف|خلصت|خلص)(?=\\s|$)",
);
/** Money in words, or a number that counts things: no arithmetic on language here. */
const NOT_ONE_PRICE = words(
  "الف|الفين|الاف|مليون|ميه|ميت|ميتين|تلتميه|ربعميه|خمسميه|نص|نصف|ربع|تلت|عشره|عشرين|تلاتين|اربعين|خمسين|ستين|سبعين|تمانين|تسعين|" +
    "كيلو|كجم|جرام|لتر|علبه|علب|قطعه|قطع|حبه|حبات|كرتونه|كيس|اكياس|ساعه|دقيقه|سنه|سنين|مره|مرات",
);
/** Money arriving or moving: never read as «item + amount» spent. */
const MONEY_IN = words("استلمت|جالي|نزلي|وصلني|بعت|سحبت|شحنت");
/** Money somebody holds or has left («معايا», «اللي في الدرج», «باقي»): not money spent. statedCash.ts reads it. */
const HELD = words(
  "[وف]?(?:معايا|معاي|معي|وياي|عندي|معانا|معنا|ويانا|عندنا|فاضلي|باقيلي|فاضل|باقي|متبقي|اتبقي|بقي|صفي|اللي (?:ف|في) (?:ايدي|جيبي|بوكي|الدرج|المحفظه|البوك|الجيب)|اللي (?:ببوكي|بجيبي|بالمحفظه|بالبوك|بالدرج))",
);
/** Words an income carries: «المرتب 18000» and «سجل بونص 1000» must never be recorded as spent. */
const INCOME_WORD = words("مرتب|مرتبي|راتب|راتبي|دخل|عيديه|مكافاه|بونص|بونس|حافز|حوافز|عموله|ارباح|ايراد|تعويض|منحه|هديه|كاش باك|كاشباك");

/** Another currency than the account's is a conversion, not a log. */
const FOREIGN_MONEY = words("دولار|دولارات|يورو|استرليني|باوند|ليره|usd|eur|gbp|try");
const UNITS: Array<[string, RegExp]> = [
  ["جنيه", words("جنيه|جنيها|جنيهات|egp")], ["ريال", words("ريال|ريالات|sar|qar|omr")],
  ["درهم", words("درهم|دراهم|aed")], ["دينار", words("دينار|دنانير|kwd|bhd|jod")],
];
/** The currency word the customer used, as CURRENCY_WORD writes it. */
export const saidCurrency = (message: string): string | null => UNITS.find(([, re]) => re.test(fold(message)))?.[0] ?? null;

const CASH_HINT = new RegExp(AR_START + "(?:كاش|نقدي|cash)" + AR_END);
const CARD_HINT = new RegExp(AR_START + "(?:بالكارت|بالكرت|كارت|كرت|فيزا|card|visa)" + AR_END);

/** Words that carry no meaning for the title once the amount and verb are removed. */
const TITLE_NOISE = new RegExp(
  AR_START + "(?:جنيه|جنية|ريال|درهم|دينار|egp|sar|aed|kwd|tl|على|علي|بتاع|من|في)" + AR_END,
  "gi",
);
const MONEY_NOISE = new RegExp(
  AR_START + "(?:جنيها|جنيهات|ريالات|دراهم|دنانير|geneh|pounds?|for|ع|ب|بـ|فى|حق|النهارده|النهرده|دلوقتي)" + AR_END,
  "g",
);

/**
 * Money in plain words. Exactly one amount, one purchase, about the customer alone; anything
 * else is null and the model takes it.
 */
function parseMoney(message: string): FastIntent | null {
  const text = stripTashkeel(message)
    .replace(/ـ/g, "")
    .replace(/(\d)[,٬](?=\d{3}(?!\d))/g, "$1")
    .replace(/(\d)٫(?=\d)/g, "$1.")
    .replace(/^(?:(?:اه|أه|ايوه|أيوه|طب|تمام) )+/, "")
    .replace(/(?:^| )يا زاد(?= |$)/, "")
    .trim();
  if (MULTI_CLAUSE.test(text)) return null;
  const plain = fold(text);

  const commanded = LOG_VERB.test(plain);
  const income = INCOME_VERB.test(plain);
  const spent = SPENT_VERB.test(plain);
  // «حلاقة 80»: item and amount, nothing else.
  if (!commanded && !income && !spent && !(bareMoneyLog(text) && !MONEY_IN.test(plain))) return null;
  if (!income && INCOME_WORD.test(plain)) return null;
  if (!commanded && !income && !spent && HELD.test(plain)) return null;
  // «ضيف لبن 2» is two bottles of milk, not a 2-pound expense, and «ضيف موعد الدكتور 5» is
  // not money at all: the proposal card turned household requests into expenses (owner,
  // 2026-11-09, «اللي بطلبه من البوت مش بلاقيه»). «ضيف» counts as a log only with a currency.
  if (ADD_VERB.test(plain) && !MONEY_WORD.test(plain)) return null;
  if (HOUSEHOLD_WORD.test(plain)) return null;
  if ([QUESTION, REFUSAL_SHAPE, FUTURE_INTENT, HOME_TIED, RELATIVE_WORD, NOT_SIMPLE, NOT_ONE_PRICE, FOREIGN_MONEY]
    .some((r) => r.test(plain))) return null;
  // «اللحمة ب 400» may be what meat costs now; «لحمة ب 400» is what was bought.
  if (!commanded && !income && !spent && /^ال.* ب ?\d/.test(plain)) return null;
  // «فري لانس» is where an income came from, not who a spend was for.
  if (!income && FOR_SOMEONE.test(plain)) return null;
  if (scamMessage(text) || adviceQuestion(text) || transferRequest(text)) return null;

  const body = text.replace(commanded ? LOG_VERB : spent ? SPENT_PREFIX : income ? /^\S+\s+/ : /^/, "").trim();

  // Exactly one number. Two numbers means we do not know which is the amount.
  // The sign is captured deliberately: "سجل -50 قهوة" is not a spend, and matching only
  // the digits would have turned it into one.
  const numbers = body.match(/-?\d+(?:\.\d+)?/g);
  if (!numbers || numbers.length !== 1) return null;
  const amount = Number(numbers[0]);
  if (!Number.isFinite(amount) || amount <= 0 || amount > 1_000_000) return null;
  const priced = MONEY_WORD.test(plain) || /(^|\s)ب ?\d/.test(plain);
  // «جبت لبن 2» is a count, not a price, and «عشا 8» may be a time.
  if (amount < (commanded || spent || income ? 5 : 13) && !priced) return null;

  const wallet = CASH_HINT.test(plain) ? "cash" as const
    : CARD_HINT.test(plain) ? "card" as const
    : null;

  const named = body.split(numbers[0]).map((side) =>
    side
      .replace(CASH_HINT, " ")
      .replace(CARD_HINT, " ")
      .replace(TITLE_NOISE, " ")
      .replace(MONEY_NOISE, " ")
      .replace(/(^|\s)[عف](?=ال)/g, "$1")
      .replace(/\s+/g, " ")
      .trim()
  ).filter(Boolean);
  // «اشتريت لحمة ب 300 طلعت وحشة»: words on both sides of the price say more than an item.
  if (named.length !== 1) return null;
  const title = named[0];

  // No title means we would be proposing "spend 50 on ???". The model can ask.
  if (title.length < 2 || title.split(" ").length > 5) return null;

  return { kind: income ? "log_income" : "log_expense", amount, title, wallet };
}

/** «اشتريت لبن ب 30»: it is home now, so its line on the list is done. «صرفت 50 قهوة» may be a café. */
export const saysBought = (message: string): boolean => /(?:^|\s)(?:اشتريت|اشترينا|شريت|جبت|جبنا)\s/.test(fold(message));

/** The one open shopping line a purchase settles: the same name first, else the same product («لبن جهينة» for «لبن»). */
export function oneListLine(bought: string, list: readonly string[]): string | null {
  const names = [...new Set(list)], family = productFamilyOf(bought);
  const same = names.filter((n) => samePantryItem(n, bought));
  const pool = same.length ? same : names.filter((n) => family !== null && productFamilyOf(n) === family);
  return pool.length === 1 ? pool[0] : null;
}

// ── الفئة: تاريخ العميل الأول، بعده كلمات كشف الحساب، وإلا الموديل ─────────────────────────────

/** Ported from statement_import.dart, without the home-tied ones; whole words («زين» sat inside «بنزين»). */
const CATEGORY_WORDS: Array<[string, RegExp]> = ([
  ["البقالة", "بقاله|تموين|تموينات|سوبرماركت|سوبر ماركت|خضار|خضره|فواكه|لحوم|لحمه|فراخ|سمك|عيش|رغيف|خبز|جبنه|هايبر|ماركت|بنده|العثيم|الدانوب|لولو|كارفور|تميمي|grocery|groceries|supermarket|hypermarket|panda|danube|carrefour|lulu"],
  ["المطاعم", "مطعم|كافيه|قهوه|عصير|وجبات|اكل|فطار|غدا|عشا|اتعشينا|اتغدينا|hungerstation|mrsool|jahez|توصيل طعام|طلبات|ماكولات|ستاربكس|ماكدونالدز|البيك|كودو|هرفي|دومينوز|starbucks|mcdonald|albaik|kudu|herfy|restaurant|cafe|coffee"],
  ["المواصلات", "مواصلات|اوبر|uber|careem|taxi|تاكسي|ميكروباص|مترو|نقل|طيران|باص|قطار|flight|المطار"],
  ["الوقود", "محطه|بنزين|وقود|ديزل|ساسكو|الدريس|نفط|petrol|fuel|sasco|aldrees|naft"],
  ["التعليم", "تعليم|جامعه|دوره|تدريب|university|course|udemy"],
] as Array<[string, string]>).map(([category, list]) => [category, words(list)]);

/** Categories that carry links of their own, so a lesson pointing at them still goes to the model. */
const MODEL_CATEGORIES = new Set(["الفواتير", "الأقساط", "الاشتراكات", "الرعاية الصحية", "تحويلات"]);

export interface PastExpense { title: string | null; merchant_name: string | null; category: string | null }
export interface CategoryLesson { subject: string | null; right_answer: string | null }

const sameTitle = (s: string | null) => fold(s ?? "").replace(/(^|\s)ال/g, "$1").replace(/\s+/g, " ").trim();

/**
 * What the customer's own history calls this purchase: their newest correction, else the category
 * they used most for the same title or merchant, else the keyword list. null = the model decides.
 */
export function chooseCategory(title: string, past: PastExpense[], lessons: CategoryLesson[]): string | null {
  const key = sameTitle(title);
  // [lessons] comes newest first.
  let category = lessons.find((l) => sameTitle(l.subject) === key)?.right_answer ?? null;
  if (!category) {
    const used = new Map<string, number>();
    for (const row of past) {
      if (!row.category || row.category === "أخرى") continue;
      if (sameTitle(row.title) !== key && sameTitle(row.merchant_name) !== key) continue;
      used.set(row.category, (used.get(row.category) ?? 0) + 1);
    }
    category = [...used].sort((a, b) => b[1] - a[1])[0]?.[0] ?? null;
  }
  category ??= CATEGORY_WORDS.find(([, re]) => re.test(fold(title)))?.[0] ?? null;
  return category && !MODEL_CATEGORIES.has(category) ? category : null;
}

/**
 * Reads a message and says what it unambiguously is, or null.
 *
 * Never throws, never partially matches: the caller can treat null as "not my problem"
 * and hand the original text to the model unchanged.
 */
export function parseFastPath(raw: string): FastIntent | null {
  const message = normalizeDigits(String(raw ?? "").trim())
    .replace(/\s+/g, " ")
    .replace(/[.!]+$/, "");
  if (message.length === 0 || message.length > 120) return null;

  // Before the multi-clause guard: «كمان» is part of «فكّرني كمان دقيقتين…», not a second clause.
  const reminder = parseRelativeReminder(message);
  if (reminder) return reminder;

  const clock = parseClockReminder(message);
  if (clock) return clock;

  // Before the money guards: in a list «و» separates items. Money carries its own multi-clause
  // guard: "سجل ٥٠ قهوة و٣٠ شاي" must never be read as one transaction.
  const shopping = parseShoppingAdd(message);
  if (shopping) return shopping;

  const gone = parseRanOut(message);
  if (gone) return gone;

  const own = parseRelay(message) ?? parseMoveAppointment(message) ?? parseEditExpense(message);
  if (own) return own;

  return parseMoney(message);
}

// ── «الزيت خلص» / «خلصنا اللبن» ───────────────────────────────────────────────────────────────
// الصنف كله خلص، وصنف واحد. «علبة»، «نص»، رقم = جزء منه، فللموديل. والمخزون هو اللي بيأكد إنه صنف أصلاً.

const RAN_OUT_RE = /^(?:خلصنا (.+?)(?: خلاص)?|(.+?) (?:خلص|خلصت|خلصوا)(?: خلاص)?(?: من (?:البيت|المطبخ|عندنا))?)$/;

export function parseRanOut(message: string): FastIntent | null {
  const m = RAN_OUT_RE.exec(stripTashkeel(message));
  if (!m) return null;
  const item = (m[1] ?? m[2]).trim();
  const plain = fold(item);
  if (item.length < 2 || item.split(" ").length > 3 || MULTI_CLAUSE.test(message) || SHOPPING_ITEM_REFUSE.test(item)) return null;
  if ([QUESTION, HOME_TIED, NOT_SIMPLE, NOT_ONE_PRICE].some((r) => r.test(plain))) return null;
  return { kind: "ran_out", item };
}

/** The one pantry row meant by [said], or null when none or more than one could be it. */
export function onePantryRow<T extends { item_name: string | null }>(said: string, rows: T[]): T | null {
  const key = ` ${sameTitle(said)} `;
  const hits = rows.filter((r) => ` ${sameTitle(r.item_name)} `.includes(key));
  return hits.length === 1 ? hits[0] : null;
}

// ── «فكّرني كمان دقيقتين أشرب مية» (2026-10-18) ──────────────────────────────────────────────
// On the live brain this line wrote its reminder 19 of 20 times until 17/10, then 5 of 9: twice
// the model answered in words and the retry did too, and the customer read «لسه ماسجلتش». A
// relative time is arithmetic, not language — so it is parsed here and written without a model.
// The bar stays high: one duration, then what to remember, and nothing that could be a second
// time, a repetition or a second request — those go to the model untouched.

const REMIND_VERB = "(?:فكرني|فكريني|ذكرني|ذكريني|نبهني|نبهيني|صحيني)";
const DURATION_WORDS: Array<[RegExp, number]> = [
  [/^دقيقتين$/, 2],
  [/^ساعتين$/, 120],
  [/^(?:نص|نصف) ساعة$/, 30],
  [/^ربع ساعة$/, 15],
  [/^(?:ساعة|ساعه)$/, 60],
  [/^(?:دقيقة|دقيقه)$/, 1],
];
const REMINDER_RE = new RegExp(
  `^${REMIND_VERB}\\s+(?:كمان|بعد)\\s+(\\d{1,3}\\s*(?:دقيقة|دقيقه|دقايق|دقائق|ساعة|ساعه|ساعات)|دقيقتين|ساعتين|(?:نص|نصف|ربع) ساعة|ساعة|ساعه|دقيقة|دقيقه)\\s+(.{2,60})$`,
);
/** What to remember must not hold a second time, a repetition, or a second request. */
// Whole words only: a bare «كل» matched inside «أكلم» (the \\b note above, again).
const REMINDER_TAIL_REFUSE = new RegExp(
  "\\d|(\\sو|^و)|،|,|؛|;|\\?|؟|" +
  AR_START + "(?:الساعة|الساعه|كل|بكرة|بكره|النهارده|يوم|ولا|بس|لكن|بعدين|كمان)" + AR_END,
);

function stripTashkeel(s: string): string {
  return s.replace(/[\u064B-\u0652\u0670]/g, "");
}

export function parseRelativeReminder(message: string): FastIntent | null {
  const m = REMINDER_RE.exec(stripTashkeel(message));
  if (!m) return null;
  const dur = m[1].trim();
  let minutes: number | null = null;
  const num = /^(\d{1,3})\s*(دقيقة|دقيقه|دقايق|دقائق|ساعة|ساعه|ساعات)$/.exec(dur);
  if (num) minutes = Number(num[1]) * (/ساع/.test(num[2]) ? 60 : 1);
  else for (const [re, v] of DURATION_WORDS) if (re.test(dur)) minutes = v;
  if (minutes === null || minutes < 1 || minutes > 12 * 60) return null;
  const title = m[2].trim().replace(/^(?:إني|اني|أني|ب)\s*/, "").trim();
  if (title.length < 2 || REMINDER_TAIL_REFUSE.test(title)) return null;
  return { kind: "relative_reminder", minutes, title };
}


// ── «فكرني بكره الساعة ١٠ الصبح …» ───────────────────────────────────────────────────────────
// ساعة واحدة، النهارده أو بكرة، وبعدها أو قبلها اللي يتفتكر. الحساب من saidTime (نفس قارئ الوقت اللي بيصحح الموديل).

const CLOCK_VERB_RE = /^(?:فكرني|فكريني|ذكرني|ذكريني|نبهني|نبهيني)\s+/;
const CLOCK_PHRASE = "(?:الساعة|الساعه) (\\d{1,2})(?::\\d{2})?(?: (?:ونص|وربع|وتلت|الا ربع|إلا ربع|الا تلت|إلا تلت))?" +
  "( (?:الفجر|الصبح|صباحا|صباحاً|الضهر|الظهر|ظهرا|العصر|المغرب|العشا|العشاء|مساءا|مساء|المسا|بالليل|بليل|ليلا))?";
const CLOCK_RE = new RegExp(`${AR_START}${CLOCK_PHRASE}${AR_END}`, "g");
const DAY_RE = new RegExp(`${AR_START}(?:(النهارده|النهاردة|اليوم)|(بكره|بكرة|بكرا|باچر|باكر|غدا))${AR_END}`, "g");
/** A second day, a repetition or «before it»: not one plain time. */
const CLOCK_TITLE_REFUSE = new RegExp(
  AR_START + "(?:يوم|السبت|الحد|الأحد|الاحد|الاتنين|الإثنين|التلات|الثلاثاء|الأربع|الاربع|الخميس|الجمعة|الأسبوع|الاسبوع|الشهر|قبل|قبلها|بعد|الصبح|بالليل)" + AR_END,
);

/** The time phrase of a reminder; `at` is that phrase, turned into an instant by [clockReminderAt]. */
export function parseClockReminder(message: string): FastIntent | null {
  const text = stripTashkeel(message);
  if (!CLOCK_VERB_RE.test(text)) return null;
  let rest = text.replace(CLOCK_VERB_RE, "");
  const times = [...rest.matchAll(CLOCK_RE)];
  if (times.length !== 1) return null;
  rest = rest.replace(times[0][0], " ");
  const days = [...rest.matchAll(DAY_RE)];
  if (days.length > 1) return null;
  if (days.length) rest = rest.replace(days[0][0], " ");
  const tomorrow = !!days[0]?.[2];
  const hour = Number(times[0][1]);
  // «بكره الساعة ١٠»: morning or night? Only the customer knows.
  if (tomorrow && !times[0][2] && hour >= 1 && hour <= 12) return null;
  const title = rest.replace(/\s+/g, " ").trim().replace(/^(?:إني|اني|أني|ب)\s+/, "").trim();
  if (title.length < 2 || title.length > 60 || REMINDER_TAIL_REFUSE.test(title) || CLOCK_TITLE_REFUSE.test(title)) return null;
  // A day word stays in front, so saidTime keeps its own answer for a bare clock.
  return { kind: "clock_reminder", at: `${days[0]?.[1] ? "النهارده " : ""}${times[0][0]}`, tomorrow, title };
}

/** The instant meant, or null when it isn't clearly today or tomorrow. */
export function clockReminderAt(intent: { at: string; tomorrow: boolean }, now: LocalNow): string | null {
  const saidToday = intent.at.startsWith("النهارده ");
  const phrase = intent.at.replace(/^النهارده /, "");
  const day = (ms: number) => new Date(ms).toISOString().slice(0, 10);
  const next = day(Date.parse(`${now.date}T00:00:00Z`) + 86_400_000);
  const from = intent.tomorrow ? { ...now, date: next, time: "00:00" } : now;
  const said = saidTime(phrase, from);
  if (!said) return null;
  const [h, m] = now.utc_offset.slice(1).split(":").map(Number);
  const offset = (now.utc_offset.startsWith("-") ? -1 : 1) * ((h || 0) * 60 + (m || 0)) * 60_000;
  const local = day(Date.parse(said.iso) + offset);
  if (local === from.date) return said.iso;
  // Rolled past midnight: fine only when the hour itself is unambiguous and no day was named.
  const hour = Number(/\d{1,2}/.exec(phrase)?.[0]);
  const exact = hour === 0 || hour > 12 || !/(?:الساعة|الساعه) \S+(?: (?:ونص|وربع|وتلت|الا \S+|إلا \S+))?$/.test(phrase);
  return !saidToday && !intent.tomorrow && local === next && exact ? said.iso : null;
}

// ── «ضيف لبن للقايمة» (م٤.١، ٢٣/١١) ───────────────────────────────────────────────────────────
// من صنف لستة، من غير كمية ولا وحدة — وكل صنف بيتكتب من نفس الباب (add_shopping_item ← zad_commit_intent
// «shopping.added»). أي لبس (رقم، وحدة، كلمة مخزن/دوا/ميعاد) = الموديل.

const LIST_WORD = "(?:قايم[ةه]|قائم[ةه]|لست[ةه]|ليست[ةه]|مقاضي|تسوق)";
const SHOPPING_ADD_RE = new RegExp(
  "^(?:ضيف|أضف|ضف|زود|حط)\\s+(.{2,100}?)\\s+" +
  `(?:لل?(?:ال)?${LIST_WORD}|(?:في|فى|على|علي|ع) ?(?:ال)?${LIST_WORD})` +
  "(?:\\s+(?:التسوق|المشتريات|الشراء|الشرا))?$",
);
/** وحدة أو كمية أو مخزن/صيدلية/ميعاد: شغل أدوات تانية أو كمية محتاجة فهم، فللموديل. */
const SHOPPING_ITEM_REFUSE = new RegExp(
  "\\d|" + AR_START + "(?:و?(?:كيلو|لتر|علبة|علب|كرتونة|دستة|حبة|حبات|شوية|كام|كمان|نص|نصف|ربع|بس|لكن|ولا|بعدين)|مخزن|مخزون|صيدلية|دوا|دواء|ادوية|موعد|ميعاد|قايمة|قائمة)" +
    AR_END + "|pantry|inventory",
  "i",
);
/** أصناف أول حرف فيها «و» أصلي: من غير «و» تانية قبلها مانعرفش هي صنف لوحده ولا تكملة. */
const WAW_ITEM = /^(?:ورق|ورقة|ويفر|وايتكس|ورد|وافل|ولاعة|وسادة|وصلة)(?: |$)/;

function splitItems(list: string): string[] | null {
  const items: string[] = [];
  for (const part of list.split(/\s*[،,]\s*/)) {
    let current = "";
    for (const word of part.split(" ")) {
      const joined = word.startsWith("و") && word.length > 2;
      const rest = joined ? word.slice(1) : word;
      if (current && WAW_ITEM.test(word)) return null;
      if (word === "و" || (joined && !WAW_ITEM.test(word))) {
        if (current) items.push(current);
        current = word === "و" ? "" : rest;
      } else current = current ? `${current} ${word}` : word;
    }
    if (current) items.push(current);
  }
  return items;
}

export function parseShoppingAdd(message: string): FastIntent | null {
  const m = SHOPPING_ADD_RE.exec(stripTashkeel(message));
  if (!m) return null;
  const list = m[1].replace(/\s+/g, " ").trim();
  if (/[+؛;?؟]/.test(message) || SHOPPING_ITEM_REFUSE.test(list) || MONEY_WORD.test(list)) return null;
  const items = splitItems(list);
  if (!items || items.length < 1 || items.length > 6) return null;
  if (items.some((i) => i.length < 2 || i.split(" ").length > 4)) return null;
  return { kind: "shopping_add", items };
}

// ── «قول لمراتي إني هتأخر» (المالك ٢٥/١٢: «ارسال وتعديل») ──────────────────────────────────────
// الرسالة كلام العميل بالحرف، والشخص اسم أو صلة واحدة. relay_to_partner هي اللي بتعرف مين ده، وبتقول لو مالوش حساب.
// من غير «إن/إني» الكلام ممكن يبقى طلب («ابعت لأحمد يجيب عيش») أو سؤال، فللموديل.

const RELAY_RE = new RegExp(
  "^(?:قول|قولي|قل|بلغ|بلغي|خبر|خبري|ابعت|ابعتي|ابعث|أرسل|ارسل|أرسلي|ارسلي) (?:رسالة |رساله )?" +
    "(لل?)?((?:أم|ام|أبو|ابو|عبد) \\S+|\\S+) (?:وقوله |وقولها |وقولهم )?(إن|ان|إني|اني|أني|إنه|انه|إنها|انها|إننا|اننا) (.{2,300})$",
);
/** زاد نفسه («قولي إن…»)، أو حد برّه البيت: مشوار السواق وحجز الدكتور ليهم أدوات تانية. */
const NOT_FAMILY = /^(?:ي|يا|ينا|نا|ه|ها|هم|حد|زاد)$|دكتور|طبيب|سواق|بواب|مدرس|شركه|دعم|خدمه|محل|صيدلي|بنك/;
/** طلب تاني لزاد جوه نفس الرسالة. */
export const SECOND_ORDER = /(?:^|\s)و(?:سجل|ضيف|ضف|زود|فكرني|ذكرني|نبهني|صحيني|امسح|احجز|شوف|قولي|قول|ابعت|بلغ|احسب|عدل)(?=\s|ل)/;

export function parseRelay(message: string): FastIntent | null {
  const m = RELAY_RE.exec(stripTashkeel(message));
  if (!m) return null;
  const [, lam, name, link, words] = m;
  const verb = fold(message.split(" ")[0]);
  // «قول ماما إن» من غير لام كلام ناقص؛ «بلغ ماما إن» و«خبر أحمد إن» تمام.
  if (!lam && !/^(?:بلغ|بلغي|خبر|خبري)$/.test(verb)) return null;
  const to = lam === "لل" ? `ال${name}` : name;
  const plain = fold(message);
  if (NOT_FAMILY.test(fold(to)) || /[؟?]/.test(message) || SECOND_ORDER.test(plain)) return null;
  // «ابعت لأحمد إن ٥٠٠ جنيه»: money goes through its own approval.
  if (/\d+\s*(?:جنيه|ريال|درهم|دينار|ليره|دولار)|(?:^|\s)(?:حول|تحويل)/.test(plain)) return null;
  if (scamMessage(message) || transferRequest(message)) return null;
  const text = /^(?:ان|اني)$/.test(fold(link)) ? words : `${link} ${words}`;
  return { kind: "relay", to, text: text.trim() };
}

// ── «خلي آخر مصروف ٦٠»، «قصدي ٦٠ مش ٥٠»، «عدّل مصروف القهوة لـ٦٠» ─────────────────────────────

const EDIT_VERB = "(?:عدل|عدلي|غير|غيري|صحح|صلح|خلي)";
const TO_WORD = "(?:(?:ل|لـ|الي|ب|خليه|خليها|يبقي|تبقي) ?)*";
const MONEY_TAIL = "(?: ?(?:جنيه|جنيها|ريال|درهم|دينار|egp|sar|aed|kwd))?";
const EXPENSE_WORD = "(?:مصروف|عمليه|معامله|حركه)";
const EDIT_LAST_RE = new RegExp(`^${EDIT_VERB} (?:مبلغ )?(?:اخر ${EXPENSE_WORD}|ال${EXPENSE_WORD} (?:الاخير|الاخيره)) ${TO_WORD}(\\d+(?:\\.\\d+)?)${MONEY_TAIL}$`);
const EDIT_NAMED_RE = new RegExp(`^${EDIT_VERB} (?:مبلغ )?${EXPENSE_WORD} (\\D{2,40}?) ${TO_WORD}(\\d+(?:\\.\\d+)?)${MONEY_TAIL}$`);
const MEANT_RE = new RegExp(`^(?:لا |لاء )?(?:(?:قصدي|اقصد|كانت|كان|هي|هو) )?(\\d+(?:\\.\\d+)?)${MONEY_TAIL} مش (\\d+(?:\\.\\d+)?)${MONEY_TAIL}$`);

export function parseEditExpense(message: string): FastIntent | null {
  const plain = fold(message);
  const edit = (amount: string, title: string | null, was: string | null): FastIntent | null =>
    Number(amount) > 0 && Number(amount) <= 1_000_000
      ? { kind: "edit_expense", amount: Number(amount), title, was: was === null ? null : Number(was) }
      : null;
  let m = EDIT_LAST_RE.exec(plain);
  if (m) return edit(m[1], null, null);
  m = MEANT_RE.exec(plain);
  if (m) return m[1] === m[2] ? null : edit(m[1], null, m[2]);
  m = EDIT_NAMED_RE.exec(plain);
  return m && !/(?:^|\s)(?:كل|يوم|شهر|امبارح|من|و)(?=\s|$)/.test(m[1]) ? edit(m[2], m[1], null) : null;
}

/** The one recent expense meant, or null when none or more than one could be it. [rows] come newest first. */
export function oneExpense<T extends { title?: string | null; amount: number | string; kind?: string | null }>(
  said: { title: string | null; was: number | null }, rows: readonly T[],
): T | null {
  const spent = rows.filter((r) => r.kind === "expense");
  if (said.title === null && said.was === null) return spent[0] ?? null;
  const key = ` ${sameTitle(said.title)} `;
  const hits = spent.filter((r) =>
    said.was !== null ? Math.abs(Number(r.amount) - said.was) < 0.005 : ` ${sameTitle(r.title ?? null)} `.includes(key)
  );
  return hits.length === 1 ? hits[0] : null;
}

// ── «أجّل ميعاد الدكتور لبكرة الساعة ٧» ────────────────────────────────────────────────────────

const MOVE_RE = /^(?:اجل|اجلي|اجللي|غير|غيري|عدل|عدلي|انقل|انقلي|قدم|قدمي|خلي) (?:(?:ال)?(?:ميعاد|معاد|موعد)(?=\s|$)) ?(.*)$/;

export function parseMoveAppointment(message: string): FastIntent | null {
  const m = MOVE_RE.exec(fold(message));
  if (!m) return null;
  let rest = ` ${m[1]} `
    .replace(/ لل(?=ساعه )/g, " ال").replace(/ ل(?=(?:بكره|بكرا|باجر|باكر|غدا|النهارده|اليوم) )/g, " ")
    .replace(/ (?:الي|علي|خليه|يبقي|ل)(?= )/g, " ").replace(/\s+/g, " ").trim();
  const times = [...rest.matchAll(CLOCK_RE)];
  if (times.length !== 1) return null;
  rest = rest.replace(times[0][0], " ");
  const days = [...rest.matchAll(DAY_RE)];
  if (days.length > 1) return null;
  if (days.length) rest = rest.replace(days[0][0], " ");
  const title = rest.replace(/\s+/g, " ").trim();
  if (/\d|(?:^|\s)و|(?:^|\s)(?:لل|يوم )(?:سبت|حد|احد|اتنين|اثنين|تلات|ثلاثاء|اربع|اربعاء|خميس|جمعه)/.test(title) || title.split(" ").length > 4 || CLOCK_TITLE_REFUSE.test(title) || QUESTION.test(title)) return null;
  return { kind: "move_appointment", title: title || null, at: times[0][0], day: !days.length ? null : days[0][2] ? "tomorrow" : "today" };
}

export interface MovableAppointment { id?: string; title?: string; starts_at?: string; recurrence?: string | null; for_person?: string | null }

/** Which appointment moves, and to when. null = not one clear appointment, or not a clear hour ahead. */
export function appointmentMove(
  said: { title: string | null; at: string; day: "today" | "tomorrow" | null }, rows: readonly MovableAppointment[], now: LocalNow,
): { row: Required<Pick<MovableAppointment, "id" | "title" | "starts_at">>; starts_at: string } | null {
  const [h, m] = now.utc_offset.slice(1).split(":").map(Number);
  const offset = (now.utc_offset.startsWith("-") ? -1 : 1) * ((h || 0) * 60 + (m || 0)) * 60_000;
  const local = (iso: string) => new Date(Date.parse(iso) + offset).toISOString();
  const nowMs = Date.parse(`${now.date}T${now.time}:00Z`) - offset;
  const key = ` ${sameTitle(said.title)} `;
  const hits = rows.filter((r) =>
    r.id && r.title && r.starts_at && Date.parse(r.starts_at) > nowMs &&
    (said.title === null || ` ${sameTitle(r.title)} `.includes(key))
  );
  if (hits.length !== 1 || !["once", null, undefined, ""].includes(hits[0].recurrence)) return null;
  const row = hits[0] as Required<MovableAppointment>;
  const was = local(row.starts_at);
  const next = new Date(Date.parse(`${now.date}T00:00:00Z`) + 86_400_000).toISOString().slice(0, 10);
  const date = said.day === "today" ? now.date : said.day === "tomorrow" ? next : was.slice(0, 10);
  // «الساعة ٧» alone: the half of the day this appointment was already in.
  const part = /(?:الفجر|الصبح|صباحا|الضهر|الظهر|ظهرا|العصر|المغرب|العشا|العشاء|مساءا|مساء|المسا|بالليل|بليل|ليلا)$/.test(said.at);
  const minutes = (iso: string) => Number(iso.slice(11, 13)) * 60 + Number(iso.slice(14, 16));
  const exact = part || Number(/\d{1,2}/.exec(said.at)?.[0]) > 12;
  const options = (exact ? [said.at] : [`${said.at} صباحا`, `${said.at} مساء`])
    .map((phrase) => saidTime(phrase, { ...now, date, time: "00:00" })?.iso)
    .filter((iso): iso is string => !!iso && local(iso).slice(0, 10) === date && Date.parse(iso) > nowMs)
    .sort((a, b) => Math.abs(minutes(local(a)) - minutes(was)) - Math.abs(minutes(local(b)) - minutes(was)));
  return options.length && options[0] !== new Date(row.starts_at).toISOString() ? { row, starts_at: options[0] } : null;
}

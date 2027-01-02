// shopAsk.ts — Pure matcher for shopping-plan asks, durations, bare "make me a plan", and short follow-ups.
// Zero I/O. Re-exported by shopPlan.ts so asksShopPlan(said) keeps its exact contract.

import { isProactiveTurn } from "../_shared/conversationLog.ts";
import { plain } from "./familyQuestion.ts";

export interface ShopAsk {
  days: number | null;
  /** true when matched a bare "make me a plan" with no subject and no other recent subject. */
  bare?: boolean;
}

export type RecentTurn = {
  role: "user" | "assistant";
  text: string;
  at?: string;
  created_at?: string;
};

const FOLLOWUP_WINDOW_MS = 30 * 60_000;

/** Normalized plain text with tatweel stripped so «لـ10 أيام» and «ل10 أيام» match identically. */
const norm = (s: string): string =>
  plain(s).replace(/ـ+/g, "").replace(/\s+/g, " ").trim()
    // «ال نواقص» و«ليستة»: نفس الكلمة.
    .replace(/(^| )([وفب]?ال|لل) (?=\S)/g, "$1$2")
    .replace(/(^| )([وفبل]?(?:ال)?|لل)ليسته(?= |$)/g, "$1$2لسته");

// ── Original asksShopPlan regexes (must keep passing all tests in shopPlan_test.ts) ────────────────

const WHAT = "(?:ايه|اي|وش|ايش|شو|شنو)";
const BUY = "(?:اشتري|نشتري|اجيب|نجيب|اتسوق|نتسوق)";
const BUY_WHAT = new RegExp(`(?:^| )[وه]?(?:${BUY} ${WHAT}|${WHAT} (?:اللي )?(?:لازم |محتاج |محتاجين |المفروض |بدي |بدنا )?${BUY})(?= |$)`);
const MISSING = new RegExp(`(?:^| )[وف]?(?:${WHAT} (?:هو |هي )?(?:اللي )?(?:ال)?(?:ناقص|ناقصه|ناقصني|ناقصنا|نواقص)|(?:ناقص|ناقصني|ناقصنا) ${WHAT}|(?:ال)?نواقص|(?:ال)?ناقص (?:ال)?(?:ضروري|مهم))(?= |$)`);
const WHERE = /(?:^| )[وفب]?(?:من ?ين|من فين|من وين|فين|وين|(?:ال)?محل|(?:ال)?محلات|(?:ال)?سوبر ?ماركت|(?:ال)?ارخص|(?:ال)?اوفر)(?= |$)/;
const SHOP_PLAN = /(?:^| )(?:خطه|قايمه|قائمه|لسته) (?:ل|لل|ال)?(?:شرا|شراء|تسوق|مشتريات|مشترياتي|سوق|سوبر ?ماركت)(?= |$)/;
const ASKS = /(?:^| )(?:اعمل|اعملي|اعمليلي|اعمللي|عايز|عايزه|عاوز|عاوزه|ابي|ابغي|ابغا|محتاج|محتاجه|ممكن|سوي|سويلي|سولي|هات|اديني|عطني|رتبلي|جهزلي)(?= |$)/;
/** Another matter: a present, clothes, a car, money that is short, a medicine asked for by name. */
const OTHER = /(?:^| )[وفبل]?(?:ال|لل)?(?:هديه|هدايا|عيد|لبس|هدوم|ملابس|فستان|جزمه|موبايل|جوال|تليفون|لابتوب|عربيه|سياره|شقه|دهب|ذهب|اسهم|فلوس|مبلغ|قرض|دوا|دواء|علاج|برشام)(?= |$)/;

/** Original single-message matcher (re-exported by shopPlan.ts). */
export function asksShopPlan(said: string): boolean {
  const p = norm(said);
  if (p.length > 160 || OTHER.test(p)) return false;
  return (SHOP_PLAN.test(p) && (ASKS.test(p) || WHERE.test(p))) || ((BUY_WHAT.test(p) || MISSING.test(p)) && WHERE.test(p));
}

// ── Expanded matchers for readShopAsk ──────────────────────────────────────────────────────────────

/** Non-shopping life topics that must NOT match as a shopping plan or follow-up. */
const OTHER_TOPIC =
  /(?:^| )[وفبل]?(?:ال|لل)?(?:رحله|رحلات|سفر|سفريه|اجازه|مصيف|عمره|حج|طيران|فندق|تذكره|تذاكر|مذاكره|دراسه|امتحان|امتحانات|كورس|كورسات|شغل|مشروع|وظيفه|مقابله|ميزانيه|توفير|ادخار|تحويش|مرتب|راتب|معاش|ديون|دين|قسط|اقساط|فاتوره|فواتير|ايجار|استثمار|ميعاد|موعد|مواعيد|دكتور|طبيب|عياده|مستشفي|حجز|فرح|زواج|حفله|تمرين|تمارين|جيم|رياضه|دايت|رجيم|تخسيس|وزن|بنادول|باراسيتامول|مضاد|فيتامين|انسولين|ادويه|صيدليه|تلاجه|ثلاجه|غساله|تلفزيون|عطر|مكياج|دولار|يورو|تنظيف|تنضيف|بنك|تحليل|تحاليل|معمل|مختبر)(?= |$)/;

/** Person location / clock / payday countdown questions that must never match as follow-ups. */
const NOT_SHOP_QUESTION =
  /(?:^| )(?:فينك|وينك|انت فين|انت وين|انتي فين|انتي وين|رايح فين|رايحه فين|موجود فين|موجود وين|الساعه كام|الساعه كم|كام الساعه|كم الساعه|فاضل كام يوم|فاضل كم يوم|باقي كام يوم|باقي كم يوم|كم باقي علي|كام باقي علي)(?= |$)/;

const ASKS_MORE =
  /(?:^| )(?:اعمل|اعملي|اعمليلي|اعمللي|اعملنا|اعمللنا|عايز|عايزه|عايزين|عاوز|عاوزه|عاوزين|ابي|نبي|ابغي|نبغي|ابغا|نبغا|محتاج|محتاجه|محتاجين|ممكن|سوي|سويلي|سولي|سويلنا|سولنا|هات|هاتلي|اديني|عطني|اعطني|اعطيني|بدي|بدنا|رتب|رتبلي|رتبلنا|جهز|جهزلي|جهزلنا|قولي|قوللي|قلي|اكتبلي|اكتبلنا|وريني)(?= |$)/;

const FOR_HOUSE = /(?:^| )للبيت(?= |$)/;

const GROCERY_BUNDLE =
  /(?:^| )(?:ال|لل|ل)?(?:مقاضي|اغراض البيت|حاجات البيت|طلبات البيت|مستلزمات البيت|خزين البيت|مشتريات البيت|مشتريات الاسبوع|مشتريات الشهر|مشترياتنا|احتياجات البيت|احتياجات المطبخ|احتياجاتنا|(?:طلبات|مشوار) (?:ال)?(?:سوبر ?ماركت|سوق))(?= |$)/;

const LASTS = /(?:^| )[وه]?(?:يكفي|تكفي|يكفينا|تكفينا|يكفيني|تكفيني|يكفيهم|تكفيهم|هيكفي|هتكفي|هيكفينا|هتكفينا|يمشي|يمشينا|يمشيني|تمشي|تمشينا|لمده|لكام يوم|لكم يوم)(?= |$)/;
const QTY_WORD = /(?:^| )[وفبل]?(?:ال)?(?:كميه|كميات)(?= |$)/;
const PLACE_PRICE_WORD = /(?:^| )[وفبل]?(?:ال)?(?:مكان|اماكن|محل|محلات|سوبر ?ماركت|اسعار|سعر|ارخص|اوفر)(?= |$)/;

const SHORTAGE_PLAN = /(?:^| )[وف]?(?:ال)?(?:(?:خطه|قايمه|قائمه|لسته) (?:ب|ل|ال|لل)?(?:نواقص|ناقص|طلبات)|(?:قايمه|قائمه|لسته) (?:ال|لل|ل)?بيت)(?= |$)/;
const SHORTAGES = /(?:^| )[وفب]?(?:ال|لل)(?:نواقص|سله)(?! (?:ال)?(?:غسيل|زباله|مهملات))(?= |$)/;
const ASKS_SHORTAGES = /(?:^| )(?:حدد|حددلي|حددي|قول)(?= |$)/;
const PLACES_TO_BUY = /(?:^| )[وف]?(?:ال)?(?:اماكن|محلات) (?:اللي )?(?:ه|ح)?(?:اشتري|نشتري|اجيب|نجيب) منها(?=$| (?:ال)?(?:نواقص|حاجات|طلبات|مقاضي|اغراض|مشتريات|احتياجات|اسعار|ارخص|اوفر|ل|لمده|في|الاسبوع|الشهر|النهارده|اليوم|بكره)(?: |$))/;

/** «تقرير بالحاجات اللي محتاج أشتريها ومنين»: اللي هيتشري. اللي اتشرى خلاص تقرير مصروف. */
const REPORT = /(?:^| )(?:ال)?(?:تقرير|كشف)(?= |$)/;
const TO_BUY = /(?:^| )[وفبل]?(?:ال|لل)?(?:(?:ه|ح)?(?:اشتري|نشتري|اجيب|نجيب)(?:ه|ها|هم)?|احتياجات|احتياجاتنا|نواقص|ناقصه|ناقصنا)(?= |$)/;
const BOUGHT = /(?:^| )(?:فات|فاتت|الماضي|الماضيه|امبارح|امس|اشتريت\S*|اشترينا\S*|تسوقت\S*|تسوقنا\S*|شريت\S*|شرينا\S*|صرفت|صرفنا|دفعت|دفعنا)(?= |$)/;
/** «أنا نازل أشتري طلبات، في خطة تتعمل؟»: رايح يشتري دلوقتي. */
const GOING = /(?:^| )[وف]?(?:نازل|نازله|نازلين|رايح|رايحه|رايحين|خارج|خارجه|خارجين|طالع|طالعه|طالعين|بنزل|هنزل|هننزل)(?= |$)/;
const TO_SHOP = /(?:^| )[وفبل]?(?:ال|لل)?(?:(?:ه|ح)?(?:اشتري|نشتري|اتسوق|نتسوق|اجيب|نجيب)|سوق|سوبر ?ماركت|ماركت|بقاله|بقال|هايبر)(?= |$)/;
const PLAN_WORD = /(?:^| )[وفب]?(?:ال)?(?:خطه|قايمه|قائمه|لسته)(?= |$)/;
const HOME_GOODS = /(?:^| )[وفبل]?(?:ال|لل)?(?:طلبات|حاجات|اغراض|مقاضي|مشتريات)(?= |$)/;
/** الزرار الجاهز في الشات بالعربي السعودي: «ما الذي ينقصني للتسوق؟». */
const LACKS_TO_SHOP = /(?:^| )(?:ينقصني|ينقصنا) (?:لل|ل|من )?(?:ال)?(?:تسوق|شرا|شراء|مشتريات)(?= |$)/;
const RUNS_OUT = new RegExp(`(?:^| )[وف]?${WHAT} (?:اللي )?(?:خلص|خلصت|خلصان|خلصانه|قرب يخلص|قربت تخلص|قربوا يخلصوا|هيخلص)(?= |$)`);

// ── Days parsing (digits & Arabic words, valid range 1..60) ────────────────────────────────────────

const WORD_NUM: Record<string, number> = {
  واحد: 1,
  يومين: 2,
  تلات: 3,
  تلاته: 3,
  ثلاث: 3,
  ثلاثه: 3,
  اربع: 4,
  اربعه: 4,
  خمس: 5,
  خمسه: 5,
  ست: 6,
  سته: 6,
  سبع: 7,
  سبعه: 7,
  تمن: 8,
  تمنيه: 8,
  ثمان: 8,
  ثمانيه: 8,
  تسع: 9,
  تسعه: 9,
  عشر: 10,
  عشره: 10,
  حداشر: 11,
  احداشر: 11,
  اتناشر: 12,
  اثناشر: 12,
  خمستاشر: 15,
  عشرين: 20,
  تلاتين: 30,
  ثلاثين: 30,
};

const WORD_KEYS = Object.keys(WORD_NUM).filter((k) => k !== "يومين").join("|");
const NUM_WEEKS_DIGIT = /(?:^| )(?:ل|لمده )?(\d{1,2}) (?:اسابيع|اسبوع)(?= |$)/;
const NUM_WEEKS_WORD = new RegExp(`(?:^| )(?:ل|لمده )?(${WORD_KEYS}) (?:اسابيع|اسبوع)(?= |$)`);
const NUM_DAYS_DIGIT = /(?:^| )(?:ل|لمده )?(\d{1,3}) (?:يوم|ايام)(?= |$)/;
const NUM_DAYS_WORD = new RegExp(`(?:^| )(?:ل|لمده )?(${WORD_KEYS}) (?:يوم|ايام)(?= |$)`);
const ONE_DAY = /(?:^| )(?:لمده |يكفي(?:نا|ني)? |تكفي(?:نا|ني)? |ل ?)(?:يوم واحد|يوم)(?= |$)|^يوم$/;

function validDays(n: number): number | null {
  return Number.isInteger(n) && n >= 1 && n <= 60 ? n : null;
}

export function parseShopDays(said: string): number | null {
  const p = norm(said);
  if (!p) return null;

  if (/(?:^| )(?:ل|لمده )?(?:نص|نصف) (?:ال)?شهر(?= |$)/.test(p)) return 15;
  if (/(?:^| )(?:ل|لل|ال|لمده )?شهرين(?= |$)/.test(p)) return 60;
  if (/(?:^| )(?:ل|لل|ال|لمده )?شهر(?= |$)/.test(p)) return 30;

  let m = NUM_WEEKS_DIGIT.exec(p);
  if (m) return validDays(Number(m[1]) * 7);
  m = NUM_WEEKS_WORD.exec(p);
  if (m) return validDays((WORD_NUM[m[1]] ?? 0) * 7);
  if (/(?:^| )(?:ل|لل|ال|لمده )?اسبوعين(?= |$)/.test(p)) return 14;
  if (/(?:^| )(?:ل|لل|ال|لمده )?اسبوع(?= |$)/.test(p)) return 7;

  m = NUM_DAYS_DIGIT.exec(p);
  if (m) return validDays(Number(m[1]));
  m = NUM_DAYS_WORD.exec(p);
  if (m) return validDays(WORD_NUM[m[1]] ?? 0);
  if (/(?:^| )(?:ل|لمده )?يومين(?= |$)/.test(p)) return 2;
  if (ONE_DAY.test(p)) return 1;

  return null;
}

// ── Bare "make me a plan" ──────────────────────────────────────────────────────────────────────────

const BARE_PLAN = new RegExp(
  "^(?:(?:ممكن|لو سمحت|لو سمحتي|من فضلك|يا زاد|زاد|طب|طيب|خلاص) )*" +
    "(?:اعمل(?:ي|لي|يلي|نا|لنا)?|اعمل لي|اعمل لنا|سوي(?:لي|لنا)?|سولي|سولنا|سوي لي|سوي لنا|عايز(?:ه|ين)?|عاوز(?:ه|ين)?|ابي|نبي|ابغي|نبغي|ابغا|نبغا|جهز(?:لي|لنا)?|جهز لي|رتب(?:لي|لنا)?|رتب لي|هات(?:لي)?|اديني|عطني|اعطني)" +
    "(?: لي| لنا)? (?:ال)?خطه" +
    `(?: (?:(?:لمده |ل|لل)?(?:نص شهر|نصف شهر|شهرين|شهر|اسبوعين|اسبوع|يومين|يوم|\\d{1,2} (?:يوم|ايام|اسابيع|اسبوع)|(?:${WORD_KEYS}) (?:يوم|ايام|اسابيع))))?$`,
);

function isBarePlan(p: string): boolean {
  return BARE_PLAN.test(p);
}

// ── Direct (self-contained) shopping ask ───────────────────────────────────────────────────────────

function directShopAsk(said: string): ShopAsk | null {
  const p = norm(said);
  if (!p || p.length > 200 || DOES.test(p) || SEND_TO_OTHER.test(p) || OTHER.test(p) || OTHER_TOPIC.test(p) || NOT_SHOP_QUESTION.test(p)) return null;

  const days = parseShopDays(p);

  if (asksShopPlan(said)) return { days };

  if (SHORTAGE_PLAN.test(p) || PLACES_TO_BUY.test(p) || (SHORTAGES.test(p) && (ASKS_MORE.test(p) || ASKS_SHORTAGES.test(p)))) return { days };

  // «عاوز خطة أشتري إيه»، «نازل أشتري طلبات في خطة تتعمل»، «نازل السوق أجيب إيه»، وزرار «إيه اللي ناقصني أشتريه؟»
  if (PLAN_WORD.test(p) && (BUY_WHAT.test(p) || (TO_SHOP.test(p) && (GOING.test(p) || HOME_GOODS.test(p))))) return { days };
  if (GOING.test(p) && TO_SHOP.test(p) && (BUY_WHAT.test(p) || /(?:^| )(?:طلبات|حاجات|اغراض|مقاضي) (?:ال)?بيت(?= |$)/.test(p))) return { days };
  if ((MISSING.test(p) && TO_BUY.test(p)) || LACKS_TO_SHOP.test(p)) return { days };

  const rm = REPORT.exec(p);
  if (rm && TO_BUY.test(p.slice(rm.index + rm[0].length)) && !BOUGHT.test(p)) return { days };
  if (RUNS_OUT.test(p) && (WHERE.test(p) || PLACE_PRICE_WORD.test(p))) return { days };

  // "what to buy / what's missing" + duration OR lasts OR quantities/places/for-house
  if ((BUY_WHAT.test(p) || MISSING.test(p)) && (days !== null || LASTS.test(p) || QTY_WORD.test(p) || PLACE_PRICE_WORD.test(p) || FOR_HOUSE.test(p))) {
    return { days };
  }

  // "shopping list / shopping plan" + asks/where/duration/quantities/places
  if (SHOP_PLAN.test(p) && (ASKS_MORE.test(p) || WHERE.test(p) || days !== null || LASTS.test(p) || QTY_WORD.test(p) || PLACE_PRICE_WORD.test(p))) {
    return { days };
  }

  // Grocery bundles ("مقاضي أسبوع", "أغراض البيت لمدة 10 أيام", "حاجات البيت تكفي 5 أيام", "رتبلنا مقاضي أسبوعين بالأسعار والمحلات")
  if (GROCERY_BUNDLE.test(p) && !BOUGHT.test(p) && (days !== null || LASTS.test(p) || ASKS_MORE.test(p) || QTY_WORD.test(p) || PLACE_PRICE_WORD.test(p))) {
    return { days };
  }

  // Plan with quantities and places/prices ("خطة بالكميات والأماكن", "قولي الكميات والمحلات")
  if (QTY_WORD.test(p) && PLACE_PRICE_WORD.test(p)) {
    return { days };
  }

  // "خطة" + asks + places/prices (e.g. "اعملي خطة بالأسعار والمحلات")
  if (/(?:^| )(?:ال)?خطه(?= |$)/.test(p) && (ASKS_MORE.test(p) || days !== null) && (QTY_WORD.test(p) || PLACE_PRICE_WORD.test(p))) {
    return { days };
  }

  return null;
}

// ── Short follow-up matcher ────────────────────────────────────────────────────────────────────────

const FOLLOWUP_WHERE =
  /(?:^| )[وف]?(?:من ?ين|من فين|من وين|فين|وين|اروح فين|نروح فين|اروح وين|نروح وين|انهي محل|اي محل|اي سوبر ?ماركت|من اي محل|من انهي محل|الاماكن|المحلات)(?= |$)/;
const FOLLOWUP_QTY =
  /(?:^| )[وف]?(?:كام|كم|الكميه|الكميات|كميه|كميات|العدد|عددهم|الاعداد|اجيب كام|نجيب كام|اجيب كم|نجيب كم|قد ايه|قد ايش|كم اجيب|كم نجيب|اش قد|شكد)(?= |$)/;
const FOLLOWUP_PRICE =
  /(?:^| )[وف]?(?:بكام|بكم|السعر|الاسعار|سعرهم|اسعارهم|هيكلف كام|يكلف كام|يكلف كم|التكلفه|التكاليف|بقد ايه|بكم يطلع|هتطلع بكام)(?= |$)/;
const FOLLOWUP_DURATION =
  /(?:^| )[وف]?(?:يكفي قد ايه|تكفي قد ايه|يكفينا قد ايه|يكفي قد ايش|يكفينا قد ايش|يكفينا كم يوم|يكفي كام يوم|تكفي كام يوم|لكام يوم|لكم يوم|لمده كام|لمده كم|هتكفي كام يوم|هيكفي كام يوم)(?= |$)/;
const FOLLOWUP_WHEN = /(?:^| )[وف]?(?:امتي|متي)(?= |$)/;
const FOLLOWUP_CHEAPEST =
  /(?:^| )[وف]?(?:الارخص|ارخص|اوفر|الاوفر|ارخص محل|ارخص مكان|افضل محل|احسن محل|اقرب محل)(?= |$)/;
const FOLLOWUP_PLAN =
  /(?:^| )[وف]?(?:فين الخطه|وين الخطه|الخطه فين|الخطه وين|هات الخطه|طب الخطه|طيب الخطه|ابعت الخطه|وريني الخطه|اعطني الخطه|عطني الخطه|فين القايمه|وين القايمه|هات القايمه|ابعت القايمه)(?= |$)/;

/**
 * A follow-up is made of these words only. «ضيف طماطم للأسبوع», «اشتريت لبن بكام» or «بابا جاي امتى» right after the plan
 * carry a word from outside and go on to the path that saves or answers them.
 */
const FOLLOWUP_WORDS = new Set((
  "طب طيب ايوه ايوا اه اها لا لاء طيبه اوك اوكي تمام ماشي خلاص يا زاد لو سمحت سمحتي من فضلك يعني بس كمان بقي بقا هو هي هم دي ده دول ديه كلها كلهم كله كل " +
  "في علي عن مع او ولا والا الي لحد هنا هناك بالظبط بالضبط تقريبا اصلا طيب عايز عايزه عاوز عاوزه ابي ابغي ابغا محتاج محتاجه ممكن اعرف " +
  "قولي قوللي قلي وريني هات هاتلي اديني عطني اعطني ابعت ابعتلي ابعتها اكتب اكتبلي اعمل اعملي اعملها اعملهم خلي خليها خليه رتب رتبها رتبلي " +
  "اشتري اشتريها اشتريهم نشتري نشتريهم اجيب اجيبها اجيبهم اجبهم اجبها اجيبو نجيب نجيبها نجيبهم اتسوق نتسوق انزل ننزل اروح نروح الاقي الاقيها الاقيهم نلاقي نلاقيهم تاني تانيه مره المره الجايه الجاي " +
  "ايه اي وش ايش شو شنو كام كم قد قداش اش شكد امتي متي فين وين منين انهي " +
  "ارخص الارخص اوفر الاوفر احسن افضل اقرب محل محلات المحل المحلات مكان اماكن المكان الاماكن سوبرماركت سوبر ماركت السوبرماركت " +
  "كميه كميات عدد العدد اعداد الاعداد عددهم الكميه الكميات واحده واحد حبه كيلو سعر السعر اسعار الاسعار سعرهم اسعارهم بكام بكم بقد هيكلف يكلف هيكلفوا التكلفه التكاليف يطلع هتطلع تطلع الاجمالي " +
  "يكفي تكفي يكفينا تكفينا يكفوا يكفونا يمشي يمشينا يمشيني تمشي تمشينا هيكفي هتكفي هيكفينا لمده المده مده لكام لكم يوم يومين ايام اسبوع الاسبوع اسبوعين اسابيع شهر الشهر شهرين نص نصف " +
  "خطه الخطه خطتي قايمه القايمه قائمه القائمه لسته اللسته الشرا الشراء شرا شراء مشتريات المشتريات المقاضي مقاضي البيت لبيت " +
  "حدد حددلي حددي النواقص للنواقص نواقص الناقص ناقص السله سله منها منهم اللي جهز جهزلي جهزلنا " +
  "انا احنا اجيبه اشتريه بكره النهارده اليوم متوفر متوفره متوفرين موجود موجوده موجودين مين عنده عندهم المنتج المنتجات الحاجات حاجات الحاجه"
).split(" "));
const isFollowUpWord = (w: string): boolean =>
  FOLLOWUP_WORDS.has(w) || /^\d+$/.test(w) || w in WORD_NUM ||
  (/^[وفبل]/.test(w) && w.length > 2 && (FOLLOWUP_WORDS.has(w.slice(1)) || FOLLOWUP_WORDS.has(`ا${w.slice(1)}`) || /^\d+$/.test(w.slice(1)))) ||
  (w.startsWith("لل") && FOLLOWUP_WORDS.has(w.slice(2)));

/** Something to save, delete or send: never a question about the plan. */
const DOES = /(?:^| )[وف]?(?:ضيف|ضيفي|اضف|اضيف|تضيف|تضيفي|نضيف|زود|زودي|تزود|تزودي|نزود|حط|حطي|تحط|تحطي|نحط|سجل|سجلي|تسجل|تسجلي|نسجل|امسح|تمسح|تمسحي|نمسح|احذف|تحذف|تحذفي|نحذف|شيل|تشيل|تشيلي|نشيل|اشتريت|اشترينا|تسوقت|تسوقنا|شريت|جبت|جبنا|دفعت|دفعنا|صرفت|صرفنا|فكرني|ذكرني|صحيني|نبهني)(?= |$)/;
const SEND_TO_OTHER = /(?:^| )[وف]?(?:ابعت|تبعت|ارسل|ترسل)(?= |$).*(?:^| )ل(?!ل?(?:بيت|مطبخ|سوق|سوبر ?ماركت|شرا|شراء|تسوق|مشتريات|نواقص|اسبوع|اسبوعين|شهر|شهرين|يوم|يومين|نص|نصف|\d))\S+/;

function isFollowUpCandidate(said: string): boolean {
  const p = norm(said);
  if (!p || p.length > 80) return false;
  if (p.split(" ").length > 10) return false;
  if (DOES.test(p) || SEND_TO_OTHER.test(p) || OTHER.test(p) || OTHER_TOPIC.test(p) || NOT_SHOP_QUESTION.test(p)) return false;
  if (!p.split(" ").every(isFollowUpWord)) return false;

  return (
    parseShopDays(p) !== null ||
    FOLLOWUP_WHERE.test(p) ||
    FOLLOWUP_QTY.test(p) ||
    FOLLOWUP_PRICE.test(p) ||
    FOLLOWUP_DURATION.test(p) ||
    FOLLOWUP_WHEN.test(p) ||
    FOLLOWUP_CHEAPEST.test(p) ||
    FOLLOWUP_PLAN.test(p)
  );
}

// ── Recent conversation context classification ─────────────────────────────────────────────────────

const SHOP_CONTEXT =
  /(?:^| )(?:قايمه الشرا|قائمه الشرا|قايمه المشتريات|قائمه المشتريات|خطه شرا|خطه الشرا|خطه مشتريات|ناقص فعلا|ارخص سعر|اقرب محلات|علي القايمه|مقاضي|اغراض البيت|حاجات البيت|طلبات البيت|مستلزمات البيت|سوبر ?ماركت|بقاله|مخزن البيت|النواقص|ناقص في البيت|اشتري ايه|وش اشتري|نجيب ايه|لو مشوار واحد|سعره مش معروف|مفيش حاجه ناقصه)(?= |$)/;

const NEUTRAL_TURN =
  /^(?:السلام عليكم|وعليكم السلام|اهلا|اهلين|مرحبا|هلا|صباح الخير|مساء الخير|ازيك|عامل ايه|كيفك|كيف حالك|شكرا|تسلم|يعطيك العافيه|تمام|ماشي|اه|ايوه|ايوا|نعم|اوكي|اوك|حاضر|يا زاد|زاد|طيب|طب)+$/;

function turnTimeMs(t: RecentTurn): number | null {
  const raw = t.at ?? t.created_at;
  if (!raw) return null;
  const ms = Date.parse(raw);
  return Number.isFinite(ms) ? ms : null;
}

function isShoppingTurn(text: string): boolean {
  if (directShopAsk(text) !== null) return true;
  const p = norm(text);
  return SHOP_CONTEXT.test(p);
}

function recentFreshTurns(recent: readonly RecentTurn[] | undefined, nowMs: number): RecentTurn[] {
  if (!recent?.length) return [];
  const stamped: Array<{ turn: RecentTurn; ms: number; idx: number }> = [];
  for (let i = 0; i < recent.length; i++) {
    const ms = turnTimeMs(recent[i]);
    if (ms === null) continue;
    const age = nowMs - ms;
    if (age >= 0 && age <= FOLLOWUP_WINDOW_MS) stamped.push({ turn: recent[i], ms, idx: i });
  }
  stamped.sort((a, b) => a.ms - b.ms || a.idx - b.idx);
  return stamped.map((x) => x.turn);
}

/**
 * Inspects fresh turns (within 30 min) from newest to oldest:
 * - "shop": latest topical turn is shopping.
 * - "other": a non-shopping subject turn happened more recently than any shopping turn.
 * - "none": no fresh topical turns (empty, stale > 30 min, or greetings only).
 */
function latestRecentTopic(recent: readonly RecentTurn[] | undefined, nowMs: number): "shop" | "other" | "none" {
  const fresh = recentFreshTurns(recent, nowMs);
  for (let i = fresh.length - 1; i >= 0; i--) {
    const t = fresh[i];
    const p = norm(t.text);
    if (!p || NEUTRAL_TURN.test(p)) continue;
    // تذكير زاد من نفسه (إيجار، دوا) مش موضوع الكلام إلا لو هو نفسه عن الشرا.
    if (t.role === "assistant" && isProactiveTurn(t.text) && !isShoppingTurn(t.text)) continue;
    if (isShoppingTurn(t.text)) return "shop";
    if (OTHER.test(p) || OTHER_TOPIC.test(p)) return "other";
    if (t.role === "user" && !isFollowUpCandidate(t.text)) return "other";
  }
  return "none";
}

/** The days the customer already said in this shopping talk: «لأسبوعين» stays two weeks when they then ask «منين؟». */
function recentDays(recent: readonly RecentTurn[] | undefined, nowMs: number): number | null {
  const mine = recentFreshTurns(recent, nowMs).filter((t) => t.role === "user").reverse();
  for (const t of mine) {
    if (directShopAsk(t.text) === null && !isBarePlan(norm(t.text)) && !isFollowUpCandidate(t.text)) return null;
    const days = parseShopDays(t.text);
    if (days !== null) return days;
  }
  return null;
}

// ── Public API ─────────────────────────────────────────────────────────────────────────────────────

/** Fast pure pre-check: true if `said` could be a shop-plan ask OR a short follow-up worth loading recent history for. */
export function mayBeShopAsk(said: string): boolean {
  const p = norm(said);
  if (!p || p.length > 200 || OTHER.test(p) || OTHER_TOPIC.test(p) || NOT_SHOP_QUESTION.test(p)) return false;
  return directShopAsk(said) !== null || isBarePlan(p) || isFollowUpCandidate(said);
}

/** Main matcher using `said`, `recent` turns, and `nowMs = Date.now()`. */
/** «انقلهم لقائمة التسوق» / «ضيفهم للسته»: a write to the list, not a question the shop report answers. */
const TO_LIST = /(?:^| )[وف]?(?:انقل|ضيف|ضيفي|اضف|اضيف|حط|حطي|نزل)\S*(?: \S+){0,3} (?:ل|لل|في|ع|علي)?(?:ال)?(?:قايمه|قائمه|لسته)(?= |$)/;

export function readShopAsk(said: string, recent?: readonly RecentTurn[], nowMs = Date.now()): ShopAsk | null {
  if (TO_LIST.test(norm(said))) return null;
  const direct = directShopAsk(said);
  if (direct) return direct;

  const p = norm(said);
  if (!p || p.length > 200 || OTHER.test(p) || OTHER_TOPIC.test(p) || NOT_SHOP_QUESTION.test(p)) return null;

  const topic = latestRecentTopic(recent, nowMs);

  if (isBarePlan(p)) {
    if (topic === "other") return null;
    return { days: parseShopDays(p), bare: true };
  }

  if (isFollowUpCandidate(said) && topic === "shop") {
    return { days: parseShopDays(p) ?? recentDays(recent, nowMs) };
  }

  return null;
}

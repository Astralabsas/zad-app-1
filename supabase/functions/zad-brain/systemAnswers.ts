// The system answers, not the model (owner, 24/12): buildSnapshot and the planning engines already
// hold the answer to most everyday questions, so a clear one costs zero model calls.
//
// Same bar as fastPath.ts: a wrong match is worse than a miss. Every pattern is anchored to the whole
// message, and a missing fact gives null (the model takes it), never a guess and never a zero.

import type { MatterAsk } from "./homeMatter.ts";
import { CURRENCY_WORD, dayName, daysText, type Money, moneyIn } from "../_shared/arabicText.ts";
import { countryCode } from "../_shared/dialect.ts";
import { COUNTRY_NAMES_SAID, countryName, countryOf, STORE_NAMES, storeKeyOf } from "../_shared/storeCountry.ts";
import { identifyProduct, productFamilyOf } from "../_shared/productKind.ts";
import { normalizeDigits } from "./fastPath.ts";
import { purchaseIntentFrom } from "./purchaseIntent.ts";
import { localNowContext } from "./shared.ts";
import { dailyBalances, type ForwardLedger, simulatePurchase } from "./whatIf.ts";
import type { GoldQuote } from "../zad-core-intelligence/searchQuality.ts";

export type Ask =
  | { kind: "money_left" | "spent" | "top_category" | "daily" | "due" | "subscriptions" | "debts" | "salary" | "enough" }
  | { kind: "analyze" | "compare" | "save_more" }
  | { kind: "forecast"; month: "this" | "next" }
  | { kind: "shopping_list" | "low_stock" | "medicines" | "recipes" }
  | { kind: "salam" | "hello" | "greet_morning" | "greet_evening" | "thanks" | "bye" | "good_night" | "ack" | "howru" }
  | { kind: "spent_category"; group: string }
  | { kind: "spent_period"; period: Period }
  | { kind: "fx"; from: string; to: string | null; amount: number }
  /** [asked] = a question mark or «هل». Without it «عندنا رز» may be news that corrects the pantry. */
  | { kind: "have_item"; item: string; asked: boolean }
  | { kind: "appointments"; day: "today" | "tomorrow" | "next" }
  | { kind: "gold"; karat: string | null }
  | { kind: "weather"; day: "today" | "tomorrow"; rain: boolean }
  | { kind: "afford"; amount: number; item: string }
  /** «ناوي أشتري غسالة بـ٩٠٠٠»: kept as an intention, and weighed when a price was said. */
  | { kind: "intend"; item: string; amount: number | null }
  | { kind: "restock"; budget: number }
  /** «فين فاتورة الصيدلية؟»: no day said, so the last RECEIPT_DAYS are searched. [word] is normalised. */
  | { kind: "receipt"; word: string }
  /** «هاتلي لينك كارفور»: the shop's own site. [country] only when the customer named one. */
  | { kind: "store_link"; store: string; said: string; country: string | null }
  /** «أخبار التلاجة؟»: parsed and answered in homeMatter.ts. */
  | MatterAsk;

export type AskKind = Ask["kind"];
export type Period = "today" | "yesterday" | "this_week" | "last_week" | "last_month";

/** Spends between two local dates, by the budget's own rule. */
export interface Spend { total: number; byCategory: Record<string, number> }
export interface AskSpendRow { amount: number | string | null; category: string | null; created_at: string; title?: string | null; merchant_name?: string | null }
export const RECEIPT_DAYS = 30;

/** Small talk: no snapshot needed. */
export const TALK_ASKS: ReadonlySet<AskKind> = new Set<AskKind>(["thanks", "bye", "good_night", "howru", "ack"]);
/** Answers that say how this cycle compares with the same days of the last one. */
export const COMPARED_ASKS: ReadonlySet<AskKind> = new Set<AskKind>(["spent", "spent_category", "analyze", "compare", "save_more"]);
/** Answers that walk the forecast. */
export const LEDGER_ASKS: ReadonlySet<AskKind> = new Set<AskKind>(["enough", "afford", "intend", "analyze", "forecast"]);

export interface AskFacts {
  // deno-lint-ignore no-explicit-any
  snap?: any;
  ledger?: ForwardLedger | null;
  quotes?: GoldQuote[] | null;
  restock?: string | null;
  recipes?: string | null;
  rate?: { rate: number; updatedAt: string | null; to: string } | null;
  /** Spends of the last RECEIPT_DAYS. */
  receipts?: AskSpendRow[] | null;
  /** This cycle so far, and the same days of the last one. null = unreadable. */
  window?: { now: Spend; before: Spend } | null;
  period?: (Spend & { from: string; to: string }) | null;
  minor?: boolean;
  /** The intention reached the table (purchaseIntent.ts). */
  intentSaved?: boolean;
  /** «تمام» بعد سؤال من زاد هي رد عليه، مش كلام صغير: null = مانعرفش. */
  openQuestion?: boolean | null;
  /** The shop's page in [country], from zad_popular_stores. */
  storeLink?: { url: string; country: string } | null;
  matter?: string | null;
}

/** Answered from zad_budget_state and the spends alone, so without the whole snapshot (moneySnap). */
export const BUDGET_ASKS: ReadonlySet<AskKind> = new Set<AskKind>([
  "money_left", "spent", "spent_category", "spent_period", "top_category", "daily", "due", "salary",
  "enough", "afford", "intend", "analyze", "compare", "forecast", "save_more", "receipt",
]);
/** Money is never read out to a child account. */
export const MONEY_ASKS: ReadonlySet<AskKind> = new Set<AskKind>([...BUDGET_ASKS, "subscriptions", "debts", "restock"]);

/** Spent and received since pay day. `state.spent` counts from the day the balance was set, which only the balance is built on. */
export function cycleSpend(state: Record<string, unknown>) {
  return {
    spent: state.cycle_spent ?? state.spent, income: state.cycle_income ?? state.income,
    byCategory: (state.cycle_by_category ?? state.by_category) as Record<string, number> | undefined,
  };
}

/** The money fields of the snapshot, straight from their one authority. */
export function moneySnap(state: Record<string, unknown>, startDay: number | null = null) {
  const timezone = String(state.timezone ?? "UTC");
  return {
    currency: state.currency, country: state.country, available: state.available, remaining: state.remaining, committed: state.committed,
    ...cycleSpend(state), dailyAllowanceLeft: state.daily_allowance_left, obligations: state.committed_items,
    cycle: { start_day: startDay, cycle_start: String(state.cycle_start), cycle_end: String(state.cycle_end), days_left: Number(state.days_left ?? 0), timezone },
    now_local: localNowContext(timezone), data_errors: [] as Array<{ source: string }>,
  };
}

// ── parse ────────────────────────────────────────────────────────────────────────────────────

function normalize(raw: string): string {
  return normalizeDigits(String(raw ?? ""))
    .replace(/[\u064B-\u0652\u0670\u0640]/g, "")
    .replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").replace(/چ/g, "ج")
    .toLowerCase()
    .replace(/(\d),(?=\d{3})/g, "$1")
    .replace(/(^|\s)(يا زاد|لو سمحت|من فضلك|لو تكرمت)(?=\s|$|[؟?!.،])/g, "$1")
    .replace(/\s+/g, " ")
    .replace(/[\s؟?!.،؛]+$/, "")
    .trim();
}

const PERIOD = "(?: (?:الشهر ده|الشهر دا|هالشهر|هذا الشهر|الشهر هذا|في الشهر ده|في الشهر|لحد دلوقتي|لين الحين|الدوره دي))?";
const DAY = "(?: (النهارده|النهارده ده|اليوم|بكره|بكرا|باجر|غدا))?";
const CUR = "(?: ?(?:جنيه|ريال|درهم|دينار|egp|sar|aed|kwd))?";
const rx = (...parts: string[]) => parts.map((p) => new RegExp(`^(?:${p})$`));

type SimpleKind = Exclude<AskKind, "forecast" | "spent_category" | "spent_period" | "fx" | "have_item" | "appointments" | "gold" | "weather" | "afford" | "intend" | "restock" | "store_link" | "receipt">;
const SIMPLE: Array<[SimpleKind, RegExp[]]> = [
  ["money_left", rx(
    `(?:فاضل|فاضلي|باقي|متبقي)(?: (?:معايا|معي|لي|ليا|عندي))? (?:كام|كم|قد ايه)(?: (?:في|من) (?:الميزانيه|المصروف|الفلوس|الراتب|المرتب))?${PERIOD}`,
    `(?:كام|كم|قد ايه) (?:فاضل|فاضلي|باقي|متبقي)(?: (?:معايا|معي|لي|ليا|عندي))?(?: (?:في|من) (?:الميزانيه|المصروف|الفلوس|الراتب|المرتب))?${PERIOD}`,
    `(?:معايا|معي|عندي) (?:كام|كم)(?: (?:فلوس|دلوقتي|الحين))?${PERIOD}`,
    `(?:وش|ايش|ايه) (?:الباقي|المتبقي|المتاح)(?: (?:عندي|معايا|من الميزانيه|من الراتب))?`,
    `(?:المتاح|متاح|رصيدي|رصيد)(?: عندي)?(?: (?:كام|كم))?${PERIOD}`,
    "(?:كام|كم) (?:معايا|معي)",
    `(?:الميزانيه|المصروف|الفلوس|المرتب|الراتب) (?:فاضل|باقي) (?:فيها|فيه|منها|منه) (?:كام|كم|قد ايه)${PERIOD}`,
  )],
  ["spent", rx(
    `(?:انا )?(?:صرفت|صرفنا) (?:كام|كم|قد ايه)${PERIOD}`,
    `(?:كام|كم|قد ايه) (?:اللي )?(?:صرفت|صرفنا|صرفته)${PERIOD}`,
    `(?:وش|ايش) (?:صرفت|صرفنا|مصروفي)${PERIOD}`,
    `(?:مصروفي|مصاريفي) (?:كام|كم)${PERIOD}`,
  )],
  ["top_category", rx(
    `(?:ايه |وش |ايش )?(?:اكتر|اكثر) (?:حاجه|شي|شيء|بند|فئه) (?:بصرف|باصرف|بنصرف|اصرف) (?:عليها|عليه|فيها|فيه)(?: (?:ايه|وش|ايش))?${PERIOD}`,
    `(?:فلوسي|مصروفي) (?:بتروح|تروح|رايحه) (?:فين|وين)${PERIOD}`,
    `(?:وين|فين) (?:تروح|بتروح) (?:فلوسي|مصاريفي)${PERIOD}`,
    `(?:ايه |وش |ايش )?(?:اكبر|اعلي) (?:بند|فئه|مصروف)(?: عندي)?${PERIOD}`,
  )],
  ["daily", rx(
    `(?:(?:اقدر|ينفع|يمديني|امكنني) )?(?:اصرف )?(?:كام|كم|قد ايه) (?:اقدر اصرف )?(?:في اليوم|باليوم|يوميا)(?: من غير ما (?:اتزنق|اقصر)| بدون ما (?:اتزنق|اقصر))?`,
    `(?:اقدر|يمديني) اصرف (?:كام|كم) (?:في اليوم|باليوم|يوميا|النهارده|اليوم)(?: من غير ما (?:اتزنق|اقصر)| بدون ما (?:اتزنق|اقصر))?`,
    `(?:مصروف|مصروفي) (?:اليوم|اليومي|النهارده) (?:كام|كم)`,
  )],
  ["due", rx(
    `(?:ايه|وش|ايش) (?:اللي )?(?:عليا|علي|عليه) (?:ادفعه|دفعه|ادفعها|مستحق)${PERIOD}`,
    `(?:ايه|وش|ايش) (?:(?:هي )?(?:الفواتير|الالتزامات|الاقساط) )(?:الجايه|اللي جايه|القادمه|اللي علي|اللي عليا)`,
    `(?:ايه|وش|ايش) (?:الفاتوره|الدفعه|القسط) (?:الجايه|الجاي|القادمه|القادم)`,
    `(?:ايه|وش|ايش) (?:المستحق|اللي مستحق)(?: (?:عليا|علي))?${PERIOD}`,
    `(?:عليا|علي) (?:فواتير|التزامات|اقساط) (?:ايه|وش|ايش)`,
    `(?:امتي|متي) (?:الفاتوره|الدفعه|القسط) (?:الجايه|الجاي|القادمه|القادم)`,
  )],
  ["subscriptions", rx(
    `(?:عندي )?(?:اشتراكات ايه|ايه (?:هي )?(?:الاشتراكات|اشتراكاتي))`,
    `(?:وش|ايش) (?:هي )?(?:اشتراكاتي|الاشتراكات)(?: اللي عندي)?`,
    `(?:ايه|وش|ايش) الاشتراكات (?:اللي )?عندي`,
    `(?:اكتشف |وريني |اعرض )?(?:اشتراكاتي|الاشتراكات)(?: (?:كام|كم|ايه))?`,
  )],
  ["debts", rx(
    `(?:عليا|علي) (?:ديون|دين) (?:قد ايه|كام|كم)`,
    `(?:عليا|علي) (?:كام|كم) (?:ديون|دين)`,
    `(?:ديوني|الديون(?: اللي عليا| اللي علي)?) (?:كام|كم|قد ايه)`,
    `(?:كام|كم|قد ايه) (?:الديون|ديوني)(?: اللي عليا| اللي علي)?`,
  )],
  ["salary", rx(
    `(?:المرتب|الراتب|القبض|مرتبي|راتبي)(?: الجاي| القادم)? (?:هينزل |بينزل |ينزل |هيجي |بيجي )?(?:امتي|متي)`,
    `(?:امتي|متي) (?:هينزل |بينزل |ينزل |هيجي )?(?:المرتب|الراتب|القبض|مرتبي|راتبي)(?: الجاي| القادم)?`,
    `(?:هقبض|بقبض) امتي|امتي (?:هقبض|القبض الجاي)`,
    `(?:فاضل|باقي) (?:كام|كم) (?:يوم )?(?:علي|ع) (?:المرتب|الراتب|القبض)`,
  )],
  ["enough", rx(
    `(?:هل )?(?:الفلوس |المرتب |الراتب |المصروف )?(?:هتكفي|هتكفيني|هيكفي|هيكفيني|حتكفي|بتكفي|تكفي|تكفيني|بتكفيني|يكفي|يكفيني|بيكفي)(?: الفلوس| الراتب| المرتب| اللي معايا| اللي معي)? (?:لاخر الشهر|لحد اخر الشهر|لين اخر الشهر|الي اخر الشهر|لنهايه الشهر|لحد المرتب|لحد القبض|لين الراتب|للراتب)`,
    `(?:هل )?(?:الفلوس |المصروف )?(?:هتكفي|هتكفيني|هيكفي|هيكفيني|بتكفي|تكفي|تكفيني|حتكفي)(?: الفلوس| المصروف)?(?: ولا (?:لا|لاء))?`,
    `(?:هل )?(?:هكمل|هنكمل|هعدي|هنعدي|هوصل)(?: (?:ل|لاخر))? ?الشهر(?: (?:ده|بالفلوس دي|من غير ما اتزنق))?`,
    `(?:هيبقي|هيفضل|هيتبقي)(?: (?:معايا|معي|لي|ليا|فاضل))? (?:كام|كم|قد ايه)(?: معايا| معي)? (?:علي |في |ل)?اخر الشهر`,
    `(?:هل )?(?:وضعي المالي|الميزانيه|ميزانيتي) (?:امن|في امان|كويس|تمام|سليم)`,
  )],
  // The app's own buttons say «حلل مصاريفي», «توقّع مصاريف الشهر الجاي», «أوفّر أكتر إزاي الشهر ده؟».
  ["analyze", rx(
    `(?:حلل|حللي|حلل لي) (?:مصاريفي|مصروفي|صرفي|المصاريف)${PERIOD}`,
    `(?:تحليل|ملخص) (?:مصاريفي|المصاريف|مصاريف الشهر)${PERIOD}`,
    `(?:وضحلي|وضح لي|اشرحلي|اشرح لي) (?:اكتر )?(?:عن )?(?:الميزانيه|ميزانيتي)`,
  )],
  ["compare", rx(
    `(?:هل )?(?:الشهر ده |هالشهر |هذا الشهر )?(?:انا )?(?:صرفت|صرفنا) (?:اكتر|اكثر|اقل) من (?:الشهر )?(?:اللي فات|الماضي)`,
    `(?:قارن|قارن لي|قارنلي) (?:الشهر ده |هالشهر |مصاريفي |صرفي )?(?:ب|مع )(?:الشهر )?(?:اللي فات|الماضي)`,
  )],
  ["save_more", rx(
    `(?:ازاي|كيف) (?:اوفر|نوفر)(?: (?:فلوس|اكتر|اكثر))?${PERIOD}`,
    `(?:اوفر|نوفر)(?: (?:فلوس|اكتر|اكثر))? (?:ازاي|كيف|منين)${PERIOD}`,
  )],
  ["shopping_list", rx(
    `(?:ايه|وش|ايش) (?:اللي )?(?:في|علي|ب) ?(?:قايمه|قائمه|لسته|ليسته)(?: (?:الشرا|الشراء|التسوق|المشتريات))?`,
    `(?:وريني |اعرض )?(?:قايمه|قائمه|لسته|ليسته) (?:الشرا|الشراء|التسوق|المشتريات|المقاضي)`,
    `(?:القايمه|القائمه|اللسته|الليسته) فيها (?:ايه|وش|ايش)`,
    `(?:اشتري|نشتري|اجيب|نجيب) (?:ايه|وش|ايش) (?:من السوق|من السوبر ماركت|للبيت)|(?:محتاج|محتاجه|محتاجين) (?:اشتري|نشتري|اجيب|نجيب) (?:ايه|وش|ايش)(?: للبيت)?`,
    `(?:ايه|وش|ايش) (?:اللي )?(?:ناقص اشتريه|ناقصني اشتريه|ناقصنا نشتريه|محتاج اشتريه|في المقاضي)|(?:وش|ايش) المقاضي`,
  )],
  ["low_stock", rx(
    `(?:ايه|وش|ايش) (?:اللي )?(?:قرب يخلص|هيخلص|بيخلص|خلص|بيخلص قريب|قرب يخلص قريب|ناقص)(?: قريب)?(?: (?:في|من|ب) ?(?:البيت|المخزن))?`,
    `(?:ايه|وش|ايش) (?:اللي )?(?:قرب يخلص|ناقصنا|ناقصني)`,
    `(?:ناقصنا|ناقصني|البيت ناقصه|ناقص البيت) (?:ايه|وش|ايش)(?: (?:في|من) (?:البيت|المخزن))?`,
  )],
  ["medicines", rx(
    `(?:ايه |وش |ايش )?(?:ادويتي|ادويه بتاعتي)(?: (?:ايه|وش هي))?(?: ومواعيدها(?: امتي| متي)?)?`,
    `(?:مواعيد )(?:ادويتي|دوايا)(?: (?:امتي|متي|ايه))?`,
    `(?:معاد |ميعاد |موعد )?(?:دوايا|ادويتي|الدوا|الدواء)(?: (?:بتاعي|الجاي))? (?:امتي|متي|الساعه كام)`,
    `(?:امتي|متي) (?:معاد |ميعاد |موعد )?(?:دوايا|الدوا|الدواء)(?: (?:بتاعي|الجاي))?`,
  )],
  ["recipes", rx(
    "اقترح(?:لي| لي| عليا| علي)? (?:وصفه|اكله|وجبه)(?: سريعه)?(?: (?:للغدا|للغداء|للعشا|للعشاء|للفطار))?(?: من (?:التلاجه|الثلاجه|البيت|المخزن|اللي عندي|اللي في البيت))?",
    "(?:هاكل|هناكل|ناكل) (?:ايه|وش|ايش)(?: (?:النهارده|اليوم|بكره))?",
    "(?:اطبخ|نطبخ|اعمل اكل) (?:ايه|وش|ايش)(?: (?:عال|ع ال|علي ال|لل|في ال)(?:غدا|غداء|عشا|عشاء|فطار))?",
    "(?:اطبخ|نطبخ|اعمل اكل) (?:ايه|وش|ايش)(?: (?:النهارده|اليوم|بكره))?(?: من (?:اللي (?:عندي|عندنا|في البيت)|التلاجه|الثلاجه))?",
    "(?:ايه|وش|ايش) (?:اطبخ|نطبخ)(?: (?:النهارده|اليوم|بكره))?(?: من (?:اللي (?:عندي|عندنا|في البيت)|التلاجه|الثلاجه))?",
    // The pantry page's button, with what expires soon after the colon.
    "اقترح لي وصفه سريعه تستخدم هذه المكونات التي تنتهي قريبا: .{2,200}",
  )],
  ["salam", rx("(?:ال)?سلام عليكم(?: ورحمه الله)?(?: (?:تعالي )?وبركاته)?")],
  ["hello", rx("(?:يا )?(?:اهلا|هلا|مرحبا|اهلين|هاي)(?: (?:وسهلا|والله|بيك|فيك|هلا|اهلا))*")],
  ["greet_morning", rx("صباح (?:الخير|النور|الفل|الورد|الخيرات)")],
  ["greet_evening", rx("مساء (?:الخير|النور|الفل|الورد|الخيرات)")],
  ["thanks", rx("(?:شكرا|متشكر|متشكره|تسلم|تسلمي|مشكور|يعطيك العافيه|الف شكر|شكرا جزيلا|تسلم ايدك)(?: (?:جدا|ليك|لك|اوي))?")],
  ["good_night", rx("(?:تصبح|تصبحي|تصبحوا|تصبحون) علي خير")],
  // «سلام» alone is hello in the Gulf and goodbye in Egypt: the model reads it.
  ["bye", rx("مع السلامه|باي(?: باي)?")],
  ["ack", rx("تمام|ماشي|اوك|اوكي|ok|okay|زين|الحمد لله|الحمدلله|👍|👍🏻|👍🏼|👍🏽")],
  ["howru", rx("(?:انت |انتي )?(?:عامل ايه|عامله ايه|اخبارك ايه|ازيك|ازيك عامل ايه)|(?:ايه )?اخبارك|شلونك|كيف حالك|كيفك|وش اخبارك|ايش اخبارك")],
];

const CATEGORY_GROUPS: Array<{ group: string; words: string; keys: RegExp }> = [
  { group: "الأكل", words: "الاكل|اكل|الطعام", keys: /بقال|مطعم|مطاعم|طعام|اكل|أكل/ },
  { group: "المطاعم", words: "المطاعم|مطاعم", keys: /مطعم|مطاعم/ },
  { group: "البقالة", words: "البقاله|السوبر ماركت|المقاضي", keys: /بقال/ },
  { group: "المواصلات", words: "المواصلات|مواصلات", keys: /مواصلات/ },
  { group: "البنزين", words: "البنزين|بنزين|الوقود", keys: /وقود|بنزين/ },
  { group: "الفواتير", words: "الفواتير|فواتير", keys: /فاتور|فواتير/ },
  { group: "الاشتراكات", words: "الاشتراكات", keys: /اشتراك/ },
  { group: "الأقساط", words: "الاقساط", keys: /قسط|قساط/ },
  { group: "الصحة", words: "الصحه|العلاج|الرعايه الصحيه", keys: /صح|علاج/ },
  { group: "التعليم", words: "التعليم|المدارس|الدروس", keys: /تعليم|مدارس|دروس/ },
  { group: "الترفيه", words: "الترفيه|الخروجات", keys: /ترفيه|خروج/ },
  { group: "الملابس", words: "الملابس|اللبس|الهدوم", keys: /ملابس|لبس/ },
];
const CATEGORY_WORDS = CATEGORY_GROUPS.map((g) => g.words).join("|");
const SPENT_CATEGORY = rx(
  `(?:انا )?(?:صرفت|صرفنا) (?:كام|كم|قد ايه) (?:علي|ع|في) (${CATEGORY_WORDS})${PERIOD}`,
  `(?:كام|كم|قد ايه|وش|ايش) (?:صرفت|صرفنا) (?:علي|ع|في) (${CATEGORY_WORDS})${PERIOD}`,
  `مصروف (${CATEGORY_WORDS}) (?:كام|كم)${PERIOD}`,
  `(?:حلل|حللي) (?:صرفي|مصروفي|مصاريفي) (?:علي|ع|في) (${CATEGORY_WORDS})${PERIOD}`,
);

const FORECAST = rx(
  `(?:توقع|توقعلي|توقع لي) (?:مصاريف|مصاريفي|مصروف|مصروفي|صرفي) (?:الشهر )?(?:الجاي|القادم|اللي جاي|ده|هذا)`,
  `(?:متوقع|المتوقع) (?:اصرف|نصرف) (?:كام|كم|قد ايه)(?: (?:الشهر ده|الشهر الجاي|الشهر القادم|هالشهر|لاخر الشهر))?`,
  `(?:هصرف|حصرف) (?:كام|كم|قد ايه) (?:الشهر الجاي|لاخر الشهر|الشهر ده)`,
);

const PERIOD_WORDS: Array<[Period, string]> = [
  ["today", "النهارده|اليوم"], ["yesterday", "امبارح|امس"], ["this_week", "الاسبوع ده|هالاسبوع|هذا الاسبوع"],
  ["last_week", "الاسبوع اللي فات|الاسبوع الماضي"], ["last_month", "الشهر اللي فات|الشهر الماضي"],
];
const ANY_PERIOD = PERIOD_WORDS.map(([, w]) => w).join("|");
const SPENT_PERIOD = rx(
  `(?:انا )?(?:صرفت|صرفنا) (?:كام|كم|قد ايه) (?:في )?(${ANY_PERIOD})`,
  `(?:كام|كم|قد ايه|وش|ايش) (?:صرفت|صرفنا) (?:في )?(${ANY_PERIOD})`,
  `(?:مصروفي|مصاريفي|مصاريف) (?:كام |كم )?(${ANY_PERIOD})(?: كام| كم)?`,
);

/** Longest name first: «ريال قطري» before «ريال». */
const CURRENCIES: Array<[string, string]> = [
  ["ريال سعودي", "SAR"], ["ريال قطري", "QAR"], ["ريال عماني", "OMR"], ["درهم اماراتي", "AED"], ["دينار كويتي", "KWD"],
  ["دينار بحريني", "BHD"], ["دينار اردني", "JOD"], ["جنيه استرليني", "GBP"], ["جنيه مصري", "EGP"], ["دولار امريكي", "USD"],
  ["ليره تركيه", "TRY"], ["ليره تركي", "TRY"], ["استرليني", "GBP"], ["باوند", "GBP"], ["دولار", "USD"], ["يورو", "EUR"],
  ["ريال", "SAR"], ["درهم", "AED"], ["ليره", "TRY"], ["جنيه", "EGP"], ["مصري", "EGP"], ["سعودي", "SAR"],
];
/** «الريال السعودي»، «بالجنيه المصري» → a code. */
function currencyOf(said: string): string | null {
  const plain = said.replace(/^بال|^ب(?=جنيه|ريال|درهم|دينار|دولار|يورو)/, "").split(" ").map((w) => w.replace(/^ال/, "")).join(" ");
  return CURRENCIES.find(([name]) => name === plain)?.[1] ?? null;
}
const FX_NOW = "(?: (?:دلوقتي|النهارده|اليوم|الحين|الان))?";
const FX = rx(
  `(?:كم |كام )?(?:سعر )?(?:(\\d{1,7}(?:\\.\\d{1,2})?) )?([^\\d]{4,18}?)${FX_NOW} (?:بكام|بكم|عامل كام|عامل كم|كام|كم)(?: (?!دلوقتي|النهارده|اليوم|الحين|الان)([^\\d]{3,18}?))?${FX_NOW}`,
  `(?:بكام|بكم|كام سعر|كم سعر|سعر) ()([^\\d]{4,18}?)${FX_NOW}`,
);

const HAVE_ITEM = rx(
  "(?:كام|كم|قد ايه) (?:فاضل|باقي)(?: عندنا)? من (?:ال)?(.{2,30})",
  "(?:عندنا|عندي|فاضل|باقي) (.{2,30}?) (?:قد ايه|كام|كم)(?: (?:في البيت|بالبيت|في المخزن))?",
  "(?:هل )?(?:عندنا|في عندنا|عندي|فيه|في) (.{2,30}?) (?:في البيت|بالبيت|في المخزن|في التلاجه)",
  "(?:هل )?(?:عندنا|في عندنا) (.{2,30})",
);

const APPOINTMENTS: Array<[RegExp, "day" | "next"]> = [
  ...rx(
    `(?:(?:انا )?(?:عندي|عندنا|عليا) )?(?:مواعيد|ميعاد|موعد) (?:ايه|وش|ايش)${DAY}`,
    `(?:ايه|وش|ايش) (?:هي )?(?:مواعيدي|المواعيد)(?: (?:اللي )?(?:عندي))?${DAY}`,
    `(?:عندي )?(?:ايه|وش|ايش) مواعيد${DAY}`,
    `(?:عندي|علي|عليا) (?:ايه|وش|ايش) (النهارده|اليوم|بكره|بكرا|باجر|غدا)`,
    `مواعيدي(?: (?:ايه|وش))?${DAY}`,
    `(?:ورايا|وراي) (?:ايه|وش|ايش)${DAY}`,
    `(النهارده|اليوم|بكره|بكرا|باجر|غدا) (?:عندي|عليا|ورايا|عندنا) (?:ايه|وش|ايش)`,
  ).map((r) => [r, "day"] as [RegExp, "day"]),
  ...rx(
    "(?:امتي|متي|ايه|وش|ايش) (?:هو )?(?:ميعادي|موعدي|الميعاد|الموعد) (?:الجاي|القادم)",
    "(?:ميعادي|موعدي|الميعاد|الموعد) (?:الجاي|القادم) (?:امتي|متي|ايه|وش)",
  ).map((r) => [r, "next"] as [RegExp, "next"]),
];

const METAL = "(?:ال)?(?:دهب|ذهب)";
const KARAT = "(?: (?:عيار )?(18|21|22|24))?";
const NOW = "(?: (?:دلوقتي|النهارده|اليوم|الحين|الان))?";
const GOLD = rx(
  `(?:سعر )?(?:(?:جرام|غرام) )?${METAL}${KARAT}${NOW} (?:بكام|بكم|عامل كام|عامل كم|كام|كم)${NOW}`,
  `(?:سعر )?(?:(?:جرام|غرام) )?عيار (18|21|22|24)${NOW} (?:بكام|بكم|كام|كم)${NOW}`,
  `(?:بكام|بكم|كم سعر|كام سعر) (?:(?:جرام|غرام) )?${METAL}${KARAT}${NOW}`,
  `سعر (?:(?:جرام|غرام) )?${METAL}${KARAT}(?: (?:النهارده|اليوم|دلوقتي))?`,
);

const WEATHER = rx(
  `(?:ايه |وش |كيف )?(?:الجو|الطقس)(?: (?:عامل ايه|ايه|ازاي|كيف))?${DAY}(?: (?:عامل ايه|ايه|ازاي|كيف))?`,
  `درجه الحراره${DAY}(?: (?:كام|كم))?`,
  `(?:هل )?(?:هتمطر|حتمطر|بتمطر|راح تمطر|فيه مطر|في مطر)${DAY}`,
);

const ITEM = "([^\\d]{2,30}?)";
const PRICE = `(?:ب|بـ|بسعر) ?(\\d{1,7}(?:\\.\\d{1,2})?)${CUR}`;
const AFFORD = rx(
  `(?:هل )?(?:اقدر|ينفع|يمديني|امكنني) (?:اشتري|اجيب|اخذ|اخد) ${ITEM} ${PRICE}(?: (?:دلوقتي|النهارده|اليوم|الحين))?`,
  `(?:طب )?لو (?:اشتريت|جبت|اخذت|اخدت) ${ITEM} ${PRICE}(?: (?:دلوقتي|النهارده|اليوم|الحين))?`,
);
/** «عايز أشتري لبن» may be a line for the list, so «عايز» counts only with a price. */
const INTEND = rx(
  `(?:انا )?(?:ناوي|ناويه|بفكر|حابب|حابه|عايز|عايزه|عاوز|عاوزه|ابغي|ابي) (?:اشتري|اجيب) ${ITEM} ${PRICE}(?: ${"(?:قريب|قريبا|الشهر ده|الشهر الجاي)"})?`,
  `(?:انا )?(?:ناوي|ناويه|بفكر|حابب|حابه) (?:اشتري|اجيب) ${ITEM}(?: (?:قريب|قريبا|الشهر ده|الشهر الجاي))?`,
);
const RESTOCK = rx(
  `(?:معايا|معي|عندي) (\\d{1,7}(?:\\.\\d{1,2})?)${CUR},? (?:اجيب|اشتري) (?:ايه|وش|ايش) (?:للبيت|البيت)`,
  `(?:معايا|معي|عندي) (\\d{1,7}(?:\\.\\d{1,2})?)${CUR},? (?:ايه|وش|ايش) (?:اجيب|اشتري) (?:للبيت|البيت)`,
  `(?:اجيب|اشتري) (?:ايه|وش|ايش) للبيت ب ?(\\d{1,7}(?:\\.\\d{1,2})?)${CUR}`,
);

/** A day word or «دي/بتاعة» after the noun is a narrower question, left to the model. */
const RECEIPT = rx("(?:فين|وين) (?:فاتوره|ايصال|وصل) ([^ \\d]{3,20}(?: [^ \\d]{3,20})?)");

const SHOP = `(${STORE_NAMES})(?: (?:في |بتاع )?(${COUNTRY_NAMES_SAID}))?`;
const NOT_THERE = `(?:,? (?:مش|مو) (?:في )?(?:${COUNTRY_NAMES_SAID}))?`;
const STORE_LINK = rx(
  `(?:لا )?(?:انا )?(?:(?:ممكن|عايز|عايزه|عاوز|عاوزه|محتاج|ابي|ابغي|ابغا|هات|هاتلي|هات لي|هاتي|جيب|جيبلي|جيب لي|ابعت|ابعتلي|ابعت لي|ارسل|ارسل لي|ارسلي|عطني|اعطني|وريني) )*(?:لينك|رابط|موقع|link)(?: (?:موقع|متجر|محل|تطبيق))? ${SHOP}${NOT_THERE}`,
  // Correcting the country: «لا كارفور مصر مش تركيا».
  `(?:لا )?(?:انا )?(?:(?:عايز|عايزه|عاوز|عاوزه|قصدي|ابي|ابغي) )*(${STORE_NAMES}) (?:في |بتاع )?(${COUNTRY_NAMES_SAID})${NOT_THERE}`,
);

const tomorrowWord = (w: string | undefined) => !!w && /بكره|بكرا|باجر|غدا/.test(w);
const first = (patterns: RegExp[], m: string) => {
  for (const p of patterns) {
    const hit = p.exec(m);
    if (hit) return hit;
  }
  return null;
};

/** The customer's own spelling of words matched in the normalised text («غسالة»، مش «غساله»). */
function asTyped(raw: string, item: string): string {
  const words = raw.split(/\s+/);
  const size = item.split(" ").length;
  for (let i = 0; i + size <= words.length; i++) {
    const part = words.slice(i, i + size).join(" ");
    if (normalize(part) === item) return part.replace(/[؟?!.،؛]+$/, "");
  }
  return item;
}

export function parseAsk(raw: string): Ask | null {
  const m = normalize(raw);
  // A second question mark inside = two questions. Only the pantry button's own sentence is long.
  if (!m || (m.length > 70 && !m.startsWith("اقترح لي وصفه سريعه تستخدم")) || /[؟?]/.test(m)) return null;

  for (const [kind, patterns] of SIMPLE) {
    if (first(patterns, m)) return { kind } as Ask;
  }
  let hit = first(SPENT_CATEGORY, m);
  if (hit) {
    const word = hit[1];
    return { kind: "spent_category", group: CATEGORY_GROUPS.find((g) => g.words.split("|").includes(word))!.group };
  }
  if (first(FORECAST, m)) return { kind: "forecast", month: /الجاي|القادم|جاي/.test(m) ? "next" : "this" };
  hit = first(SPENT_PERIOD, m);
  if (hit) return { kind: "spent_period", period: PERIOD_WORDS.find(([, w]) => w.split("|").includes(hit![1]))![0] };
  for (const [re, type] of APPOINTMENTS) {
    const a = re.exec(m);
    if (!a) continue;
    if (type === "next") return { kind: "appointments", day: "next" };
    return { kind: "appointments", day: !a[1] ? "next" : tomorrowWord(a[1]) ? "tomorrow" : "today" };
  }
  hit = first(STORE_LINK, m);
  if (hit) return { kind: "store_link", store: storeKeyOf(hit[1])!, said: asTyped(raw, hit[1]), country: hit[2] ? countryOf(hit[2]) : null };
  hit = first(GOLD, m);
  if (hit) return { kind: "gold", karat: hit[1] ?? null };
  hit = first(FX, m);
  if (hit) {
    const from = currencyOf(hit[2]), to = hit[3] ? currencyOf(hit[3]) : null;
    if (from && (!hit[3] || to)) return { kind: "fx", from, to, amount: Number(hit[1] || 1) };
  }
  hit = first(WEATHER, m);
  if (hit) return { kind: "weather", day: tomorrowWord(hit[1]) ? "tomorrow" : "today", rain: /مطر/.test(m) };
  hit = first(AFFORD, m);
  if (hit) {
    const item = hit[1].trim(), amount = Number(hit[2]);
    if (amount > 0 && !/(^|\s)(و|ولا|او|كل)(\s|$)|،|,/.test(item)) return { kind: "afford", amount, item: asTyped(raw, item) };
    return null;
  }
  hit = first(INTEND, m);
  // The same item is what gets saved; a group, a gift or a car sale is the model's to discuss.
  if (hit) {
    const item = purchaseIntentFrom(raw);
    return item && normalize(item) === hit[1].trim() && !/\sو/.test(item) ? { kind: "intend", item, amount: hit[2] ? Number(hit[2]) : null } : null;
  }
  hit = first(RESTOCK, m);
  if (hit) return Number(hit[1]) > 0 ? { kind: "restock", budget: Number(hit[1]) } : null;
  hit = first(RECEIPT, m);
  if (hit) return /(^| )(النهارده|اليوم|امبارح|امس|اللي|بتاعه?|الشهر|الاسبوع|يوم)( |$)/.test(hit[1]) ? null : { kind: "receipt", word: itemKey(hit[1]) };
  hit = first(HAVE_ITEM, m);
  if (hit) {
    const item = hit[1].trim();
    // «عندنا مواعيد ايه» وأخواتها مش صنف.
    if (/\d|(^|\s)(ايه|وش|ايش|كام|كم|مواعيد|ميعاد|موعد|ديون|فلوس|اشتراكات|دوا|ادويه|و|ولا|مش|ما)(\s|$)/.test(item)) return null;
    return { kind: "have_item", item: asTyped(raw, item), asked: /[؟?]|^\s*هل\s/.test(raw) || /(قد ايه|كام|كم)( |$)/.test(m) };
  }
  return null;
}

// ── answer ───────────────────────────────────────────────────────────────────────────────────

const num = (v: unknown): number | null => {
  if (v === null || v === undefined || v === "") return null;
  const n = Number(v);
  return Number.isFinite(n) ? n : null;
};

const DAY_MS = 86_400_000;
export const addDays = (iso: string, n: number) => new Date(Date.parse(`${iso}T00:00:00Z`) + n * DAY_MS).toISOString().slice(0, 10);
const daysBetween = (from: string, to: string) => Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / DAY_MS);
/** The same day a month before; the 31st becomes the month's last day. */
function monthBefore(iso: string): string {
  const [y, m, d] = iso.split("-").map(Number);
  const last = new Date(Date.UTC(y, m - 1, 0)).getUTCDate();
  return new Date(Date.UTC(y, m - 2, Math.min(d, last))).toISOString().slice(0, 10);
}

const CURRENCY_NAME: Record<string, string> = {
  EGP: "الجنيه المصري", SAR: "الريال السعودي", AED: "الدرهم الإماراتي", KWD: "الدينار الكويتي", QAR: "الريال القطري",
  BHD: "الدينار البحريني", OMR: "الريال العماني", JOD: "الدينار الأردني", TRY: "الليرة التركية", USD: "الدولار",
  EUR: "اليورو", GBP: "الجنيه الاسترليني",
};
/** What a spend just written leaves: «المتاح معاك بقى 3,150 جنيه، حوالي 105 جنيه في اليوم.» null = no balance set. */
export function leftAfter(snap: ReturnType<typeof moneySnap>): string | null {
  const available = num(snap.available), daily = num(snap.dailyAllowanceLeft), money = moneyIn(snap.currency);
  if (available === null) return null;
  if (available < 0) return `خد بالك: الالتزامات الجاية أكبر من اللي معاك بـ ${money(-available)}.`;
  return `المتاح معاك بقى ${money(available)}` + (daily && daily >= 1 && snap.cycle.days_left > 1 ? `، حوالي ${money(Math.floor(daily))} في اليوم لحد آخر الدورة.` : ".");
}

const itemKey = (s: string) => normalize(s).split(" ").map((w) => w.replace(/^ال(?=..)/, "")).join(" ");

/** The window [from, to) of a period, in the account's own days. Weeks start on Saturday, like zad_week_start. */
export function periodRange(period: Period, today: string, cycleStart: string): { from: string; to: string } {
  const saturday = addDays(today, -((new Date(`${today}T00:00:00Z`).getUTCDay() + 1) % 7));
  switch (period) {
    case "today": return { from: today, to: addDays(today, 1) };
    case "yesterday": return { from: addDays(today, -1), to: today };
    case "this_week": return { from: saturday, to: addDays(today, 1) };
    case "last_week": return { from: addDays(saturday, -7), to: saturday };
    case "last_month": return { from: monthBefore(cycleStart), to: cycleStart };
  }
}

/** Today's place in the cycle, and the same days of the one before. */
export function sameDaysBefore(cycleStart: string, today: string): { from: string; to: string } {
  const from = monthBefore(cycleStart);
  const to = addDays(from, daysBetween(cycleStart, today) + 1);
  return { from, to: to < cycleStart ? to : cycleStart };
}

export function foldSpend(rows: readonly AskSpendRow[], timeZone: string, from: string, to: string): Spend {
  const byCategory: Record<string, number> = {};
  let total = 0;
  for (const r of rows) {
    const amount = Number(r.amount);
    const day = new Date(r.created_at).toLocaleDateString("en-CA", { timeZone });
    if (!(amount > 0) || day < from || day >= to) continue;
    const category = r.category?.trim() || "أخرى";
    total += amount;
    byCategory[category] = (byCategory[category] ?? 0) + amount;
  }
  return { total: Math.round(total * 100) / 100, byCategory };
}

/** This cycle so far against the same days of the last one. A cycle joined half way is no yardstick: it counts as empty. */
export function cycleWindow(rows: readonly AskSpendRow[], timeZone: string, cycleStart: string, today: string): { now: Spend; before: Spend } {
  const { from, to } = sameDaysBefore(cycleStart, today);
  const whole = rows.some((r) => r.created_at.slice(0, 10) < addDays(from, 7));
  return {
    now: foldSpend(rows, timeZone, cycleStart, addDays(today, 1)),
    before: whole ? foldSpend(rows, timeZone, from, to) : { total: 0, byCategory: {} },
  };
}

const topOf = (byCategory: Record<string, unknown> | null | undefined, n: number): Array<[string, number]> =>
  Object.entries(byCategory ?? {}).map(([k, v]) => [k, Number(v)] as [string, number])
    .filter(([k, v]) => k !== "تحويلات" && v > 0).sort((a, b) => b[1] - a[1]).slice(0, n);

/** «أعلى بـ 800 من نفس الأيام في الدورة اللي فاتت.» */
function versusLastCycle(now: number, before: number, money: Money): string | null {
  if (before <= 0) return null;
  const diff = Math.round(now - before);
  if (Math.abs(diff) < Math.max(1, before * 0.03)) return "ده زي نفس الأيام من الدورة اللي فاتت تقريباً.";
  return `ده ${diff > 0 ? "أعلى" : "أقل"} بـ ${money(Math.abs(diff))} من نفس الأيام في الدورة اللي فاتت.`;
}

/** Bills, health and school are not where a home saves. */
const NOT_FLEXIBLE = /فاتور|فواتير|قسط|قساط|اشتراك|صح|علاج|تعليم|مدارس|دروس|تحويل|[إا]يجار/;
/** Flexible categories that grew against the same days of the last cycle, biggest first. */
const risesOf = (now: Spend, before: Spend) =>
  topOf(now.byCategory, 20).filter(([k]) => !NOT_FLEXIBLE.test(k))
    .map(([name, spent]) => ({ name, spent, rise: Math.round(spent - (before.byCategory[name] ?? 0)) }))
    .filter((r) => (before.byCategory[r.name] ?? 0) > 0 && r.rise >= Math.max(1, r.spent * 0.1))
    .sort((a, b) => b.rise - a.rise);

interface Stock { name: string; qty: unknown; unit?: string | null; daysLeft: number | null; confidence?: string; threshold?: unknown; restockMode?: string | null }
/** Days that count: the home's own runout. A general guess ('prior') or the purchase cycle is not one. */
const runoutDays = (s: Stock) => s.confidence === "prior" || s.confidence === "cycle" ? null : s.daysLeft ?? null;
/** The one rule for «ناقص», as zad_view_pantry and the app: none left, or <= 2 days; the threshold only with no days. */
const isMissing = (s: Stock) => {
  if (!s.name || s.restockMode === "occasional") return false;
  const qty = num(s.qty), days = runoutDays(s), min = num(s.threshold);
  return qty === 0 || (days !== null ? days <= 2 : qty !== null && min !== null && qty <= min);
};
// deno-lint-ignore no-explicit-any
const lowStock = (snap: any) =>
  ((snap.stock ?? []) as Stock[]).filter(isMissing);
const onList = (list: readonly string[], name: string) => {
  const key = ` ${itemKey(name)} `, family = productFamilyOf(name);
  return list.some((i) => key.includes(` ${itemKey(i)} `) || ` ${itemKey(i)} `.includes(key) || (family !== null && productFamilyOf(i) === family));
};
/** «مية» is «ماء إيلان» and «صافي مياه» too: the word itself, or the same product under another name. */
function sameThing(said: string): (name: string) => boolean {
  const key = ` ${itemKey(said)} `, id = identifyProduct(said);
  return (name) =>
    ` ${itemKey(name)} `.includes(key) ||
    (id.label !== null && (id.variant ? productFamilyOf(name) === id.label : identifyProduct(name).type === id.type));
}
const MEASURED = /كيلو|كجم|جرام|جم|لتر|مل|kg|ml|^[gl]$/i;

export function answerAsk(ask: Ask, facts: AskFacts): string | null {
  const snap = facts.snap ?? {};
  const eg = countryCode(snap.country) === "EG";
  const today = eg ? "النهارده" : "اليوم";

  switch (ask.kind) {
    case "thanks": return "العفو، أنا معاك.";
    case "good_night": return "وأنت من أهل الخير.";
    case "bye": return "مع السلامة، وأنا موجود في أي وقت.";
    case "howru": return "الحمد لله تمام. قولّي أقدر أساعدك في إيه؟";
    case "ack": return facts.openQuestion === false ? "👍 وأنا موجود لو احتجت حاجة." : null;
    case "home_matter": return facts.matter ?? null;
    case "gold": return goldAnswer(ask.karat, facts, today);
    case "recipes": return recipesAnswer(facts.recipes);
    case "fx": return fxAnswer(ask, facts);
    case "store_link": {
      const where = facts.storeLink && countryName(facts.storeLink.country);
      return where ? `موقع ${ask.said} في ${where}:\n${facts.storeLink!.url}` : null;
    }
  }

  const money = moneyIn(snap.currency);
  const todayIso: string | null = snap.now_local?.date ?? null;

  if (ask.kind === "greet_morning" || ask.kind === "greet_evening" || ask.kind === "salam" || ask.kind === "hello") {
    const hello = { greet_morning: "صباح النور", greet_evening: "مساء النور", salam: "وعليكم السلام ورحمة الله", hello: "أهلاً بيك" }[ask.kind];
    const fact = greetingFact(snap, facts, todayIso, today, money);
    return fact ? `${hello}. ${fact}` : `${hello}، أنا معاك.`;
  }

  // Any source that failed to load makes «none» and «zero» unsafe to say.
  if (!facts.snap || (snap.data_errors ?? []).length) return null;
  if (facts.minor && MONEY_ASKS.has(ask.kind)) return null;

  const cycle = snap.cycle ?? {};
  const daysLeft = num(cycle.days_left);
  type Bill = { title: string; amount: unknown; next_due: string };
  const bills = ((snap.obligations ?? []) as Bill[])
    .filter((o) => o.title && num(o.amount) !== null && o.next_due)
    .sort((a, b) => a.next_due.localeCompare(b.next_due));

  switch (ask.kind) {
    case "money_left": {
      const available = num(snap.available), remaining = num(snap.remaining), committed = num(snap.committed);
      if (available === null || remaining === null) {
        const spent = num(snap.spent);
        return spent === null ? null : `رصيدك لسه مش محدد، فمقدرش أقولك فاضل كام. صرفت ${money(spent)} من أول الدورة دي.\nظبّطه من التطبيق وأنا أحسبهولك.`;
      }
      const first = bills[0] ? `، أولها ${bills[0].title} يوم ${dayName(bills[0].next_due)}` : "";
      if (available < 0 && committed) {
        return `الباقي معاك ${money(remaining)}، والالتزامات الجاية ${money(committed)}${first}.\nيعني ناقص ${money(-available)} عشان تتغطى كلها.`;
      }
      const lines = [`المتاح معاك ${money(available)}.`];
      if (committed) lines.push(`الباقي ${money(remaining)}، منه ${money(committed)} محجوز لالتزامات جاية${first}.`);
      const daily = num(snap.dailyAllowanceLeft);
      if (daysLeft) lines.push(`فاضل ${daysText(daysLeft)} على آخر الدورة${daily && daily > 0 ? `، يعني حوالي ${money(Math.floor(daily))} في اليوم` : ""}.`);
      return lines.join("\n");
    }
    case "receipt": {
      // No match = the model's (a warranty paper, another wording): never «مفيش» from a word search.
      const tz = cycle.timezone ?? "UTC";
      const [hit] = (facts.receipts ?? [])
        .filter((r) => itemKey(`${r.title ?? ""} ${r.merchant_name ?? ""} ${r.category ?? ""}`).includes(ask.word))
        .sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at));
      if (!hit) return null;
      const day = new Date(hit.created_at).toLocaleDateString("en-CA", { timeZone: tz });
      return `آخر دفعة متسجلة: ${money(Number(hit.amount))} في ${hit.title || hit.merchant_name || hit.category} يوم ${dayName(day)}.`;
    }
    case "spent": {
      const spent = num(snap.spent);
      if (spent === null) return null;
      const lines = [`صرفت ${money(spent)} من أول الدورة دي.`];
      const [top, next] = topOf(snap.byCategory, 2);
      if (top) lines.push(`أكتر حاجة: ${top[0]} ${money(top[1])}${next ? `، وبعدها ${next[0]} ${money(next[1])}` : ""}.`);
      // The comparison adds up the listed spends; said only when they reach the same figure.
      const w = facts.window;
      const versus = w && Math.abs(w.now.total - spent) < 1 ? versusLastCycle(spent, w.before.total, money) : null;
      if (versus) lines.push(versus);
      return lines.join("\n");
    }
    case "spent_period": {
      const p = facts.period;
      if (!p) return null;
      const label = { today, yesterday: eg ? "امبارح" : "أمس", this_week: "الأسبوع ده", last_week: "الأسبوع اللي فات", last_month: "الدورة اللي فاتت" }[ask.period];
      const range = daysBetween(p.from, p.to) > 1 ? ` (من ${dayName(p.from)} لـ ${dayName(addDays(p.to, -1))})` : "";
      if (p.total === 0) return `مفيش مصاريف متسجلة ${label}${range}.`;
      const top = topOf(p.byCategory, 3).map(([k, v]) => `${k} ${money(v)}`).join("، ");
      return `صرفت ${money(p.total)} ${label}${range}.` + (top ? `\nأكتر حاجة: ${top}.` : "");
    }
    case "spent_category": {
      const keys = CATEGORY_GROUPS.find((g) => g.group === ask.group)!.keys;
      const pick = (by: Record<string, unknown> | undefined) => Object.entries(by ?? {}).filter(([k, v]) => keys.test(k) && num(v) !== null) as Array<[string, number]>;
      const sum = (rows: Array<[string, number]>) => rows.reduce((s, [, v]) => s + Number(v), 0);
      const rows = pick(snap.byCategory);
      if (!rows.length) return null;
      const total = sum(rows);
      const parts = rows.length > 1 ? ` (${rows.map(([k, v]) => `${k} ${money(Number(v))}`).join("، ")})` : "";
      const w = facts.window;
      const versus = w && Math.abs(sum(pick(w.now.byCategory)) - total) < 1 ? versusLastCycle(total, sum(pick(w.before.byCategory)), money) : null;
      return `صرفت على ${ask.group} ${money(total)} من أول الدورة دي${parts}.` + (versus ? `\n${versus}` : "");
    }
    case "top_category": {
      const [top, ...rest] = topOf(snap.byCategory, 3);
      if (!top) return null;
      const next = rest.map(([k, v]) => `${k} ${money(v)}`).join("، ");
      return `أكتر حاجة الدورة دي: ${top[0]} بـ ${money(top[1])}.` + (next ? `\nوبعدها: ${next}.` : "");
    }
    case "daily": {
      const daily = num(snap.dailyAllowanceLeft);
      if (daily === null) return null;
      if (daily <= 0) return "مفيش متاح للصرف اليومي دلوقتي من غير ما تقرب من الفلوس المحجوزة.";
      return `تقدر تصرف حوالي ${money(Math.floor(daily))} في اليوم` + (daysLeft ? `، لمدة ${daysText(daysLeft)} لحد آخر الدورة.` : ".");
    }
    case "due": {
      if (!bills.length) return num(snap.committed) === 0 ? "مفيش حاجة مستحقة متسجلة لحد آخر الدورة." : null;
      const lines = bills.slice(0, 5).map((o) => `- ${o.title}: ${money(Number(o.amount))} يوم ${dayName(o.next_due)}`);
      if (bills.length > 5) lines.push(`وغيرهم ${bills.length - 5}.`);
      const total = bills.reduce((s, o) => s + Number(o.amount), 0), remaining = num(snap.remaining);
      if (remaining !== null) {
        lines.push(`المجموع ${money(total)}، والباقي معاك ${money(remaining)}` + (remaining >= total ? " يغطيهم." : `: ناقص ${money(total - remaining)}.`));
      }
      return `المستحق قبل آخر الدورة:\n${lines.join("\n")}`;
    }
    case "subscriptions": {
      const subs = ((snap.upcoming ?? []) as Array<{ type: string; name: string; when: string }>).filter((u) => u.type === "subscription");
      if (!subs.length) return null;
      return "اشتراكاتك وميعاد تجديدها:\n" + subs.map((s) => `- ${s.name}: ${dayName(s.when)}`).join("\n");
    }
    case "debts": {
      const debts = snap.debts as Array<{ name: string; remaining: unknown }> | undefined;
      if (!debts) return null;
      if (!debts.length) return "مفيش ديون متسجلة عندك.";
      if (debts.some((d) => num(d.remaining) === null)) return null;
      const total = debts.reduce((s, d) => s + Number(d.remaining), 0);
      return `الديون المتسجلة ${money(total)}:\n` + debts.map((d) => `- ${d.name}: ${money(Number(d.remaining))}`).join("\n");
    }
    case "salary": {
      // start_day null = the cycle is a calendar month, not a salary day. cycle_end is exclusive: it is payday.
      if (!cycle.start_day || !cycle.cycle_end || !daysLeft) return null;
      const available = num(snap.available);
      return `المرتب المفروض ينزل يوم ${dayName(cycle.cycle_end)}، يعني بعد ${daysText(daysLeft)}.` +
        (available !== null && available > 0 ? `\nالمتاح معاك لحد وقتها ${money(available)}، حوالي ${money(Math.floor(available / daysLeft))} في اليوم.` : "");
    }
    case "shopping_list": {
      const list = snap.shopping_list_pending as string[] | undefined;
      if (!list) return null;
      const missing = lowStock(snap).filter((s) => !onList(list, s.name)).slice(0, 5).map((s) => s.name);
      return (list.length ? "في قايمة الشرا:\n" + list.map((i) => `- ${i}`).join("\n") : "قايمة الشرا فاضية.") +
        (missing.length ? `\nوقرب يخلص ومش في القايمة: ${missing.join("، ")}.` : "");
    }
    case "low_stock": {
      const low = lowStock(snap), stock = snap.stock as Stock[] | undefined;
      if (!stock) return null;
      if (!stock.length) return "المخزن لسه فاضي عندي. صوّر فاتورة أو قولّي عندكم إيه، وأنا أتابع اللي قرب يخلص.";
      if (!low.length) {
        const unknown = stock.filter((s) => s.daysLeft === null || s.daysLeft === undefined).length;
        return "مفيش حاجة قربت تخلص من المتسجل في المخزن." + (unknown ? ` فيه ${unknown} صنف لسه معرفش بيقعدوا قد إيه.` : "");
      }
      const list = (snap.shopping_list_pending ?? []) as string[];
      const lines = low.slice(0, 8).map((s) =>
        (num(s.qty) === 0 || runoutDays(s) === 0
          ? `- ${s.name}: خلص أو على وشك`
          : runoutDays(s) === null
          ? `- ${s.name}: الكمية قليلة`
          : `- ${s.name}: فاضله حوالي ${daysText(runoutDays(s)!)}`) +
        (onList(list, s.name) ? " (في القايمة)" : "")
      );
      return `اللي قرب يخلص:\n${lines.join("\n")}`;
    }
    case "have_item": {
      const same = sameThing(ask.item);
      const found = ((snap.stock ?? []) as Stock[]).filter((s) => s.name && num(s.qty) !== null && same(s.name));
      if (!found.length) {
        // Only for a product the rules know: «عندنا وقت؟» is not about the pantry.
        return ask.asked && snap.stock && identifyProduct(ask.item).type !== null
          ? `لأ، ${ask.item} مش متسجل في المخزن عندي. لو ناقص قول: ضيف ${ask.item} للقايمة.` : null;
      }
      if (!ask.asked && found.some((s) => num(s.qty) === 0)) return null;
      const have = found.filter((s) => num(s.qty)! > 0);
      if (!have.length) return `لأ، ${found[0].name} خلص.`;
      const each = have.slice(0, 5).map((s) => `${s.name}: ${num(s.qty)}${s.unit ? ` ${s.unit}` : ""}`);
      if (have.length === 1) return `أيوه، ${each[0]}.`;
      // Bottles and boxes add up; kilos and boxes do not.
      const units = new Set(have.map((s) => s.unit ?? ""));
      const unit = units.size === 1 ? [...units][0] : [...units].some((u) => MEASURED.test(u)) ? null : "عبوات";
      const total = Math.round(have.reduce((sum, s) => sum + num(s.qty)!, 0) * 100) / 100;
      return `أيوه، عندك ${unit === null ? "" : `${total}${unit ? ` ${unit}` : ""} `}${ask.item}:\n${each.map((e) => `- ${e}`).join("\n")}` +
        (have.length > 5 ? `\nوغيرهم ${have.length - 5}.` : "");
    }
    case "appointments": {
      const rows = snap.appointments as Array<{ title?: string; starts_at?: string; for_person?: string | null }> | undefined;
      const tz = cycle.timezone ?? "UTC";
      if (!rows || !todayIso) return null;
      const all = rows.filter((a) => a.title && a.starts_at).sort((a, b) => Date.parse(a.starts_at!) - Date.parse(b.starts_at!));
      const localDay = (iso: string) => new Date(iso).toLocaleDateString("en-CA", { timeZone: tz });
      const time = (iso: string) => new Date(iso).toLocaleTimeString("ar-EG-u-nu-latn", { timeZone: tz, hour: "numeric", minute: "2-digit" });
      const line = (a: (typeof all)[number]) => `${a.title}${a.for_person ? ` (${a.for_person})` : ""} الساعة ${time(a.starts_at!)}`;
      if (ask.day === "next") {
        const next = all.find((a) => Date.parse(a.starts_at!) >= Date.now());
        return next
          ? `أقرب ميعاد: ${line(next)} يوم ${dayName(localDay(next.starts_at!))}.`
          : "مفيش مواعيد متسجلة في الأسبوعين الجايين.";
      }
      const date = ask.day === "today" ? todayIso : addDays(todayIso, 1);
      const label = ask.day === "today" ? today : "بكرة";
      const on = all.filter((a) => localDay(a.starts_at!) === date);
      const due = facts.minor ? [] : bills.filter((b) => b.next_due.slice(0, 10) === date);
      return (on.length ? `مواعيد ${label}:\n${on.map((a) => `- ${line(a)}`).join("\n")}` : `مفيش مواعيد متسجلة ${label}.`) +
        (due.length ? `\nومستحق ${label}: ${due.map((b) => `${b.title} ${money(Number(b.amount))}`).join("، ")}.` : "");
    }
    case "medicines": {
      // Only the customer's own: names and times, no advice.
      const mine = ((snap.medicines ?? []) as Array<{ name: string; for?: string | null; owner_name?: string; times?: string | null }>)
        .filter((m) => !m.for && !m.owner_name);
      if (!mine.length) return null;
      return "أدويتك المتسجلة:\n" + mine.map((m) => `- ${m.name}: ${m.times || "من غير ميعاد متسجل"}`).join("\n");
    }
    case "weather": {
      if (!todayIso) return null;
      const date = ask.day === "today" ? todayIso : addDays(todayIso, 1);
      const d = (snap.weather?.days ?? []).find((x: { date: string }) => x.date === date);
      if (!d || num(d.max) === null || num(d.min) === null) return null;
      const label = ask.day === "today" ? today : "بكرة";
      const rain = num(d.rain_mm);
      if (ask.rain && rain === null) return null;
      const temps = `${d.sky}، العظمى ${d.max} والصغرى ${d.min}`;
      const wet = rain === null ? "" : rain > 0 ? `متوقع مطر (${rain} مم). ` : ask.rain ? "مفيش مطر متوقع. " : "";
      return `${label} في ${snap.weather.place}: ${wet}${temps}.`;
    }
    case "enough": return enoughAnswer(facts, cycle, money);
    case "afford": return affordAnswer(ask, facts, cycle, money);
    case "intend": {
      if (!facts.intentSaved) return null;
      const kept = `حفظت إنك ناوي على ${ask.item}، وهدوّرلك على عرض عليها.`;
      if (ask.amount === null) return `${kept}\nقولّي سعرها وأنا أحسبلك تقدر عليها قبل القبض ولا لأ.`;
      const weighed = affordAnswer({ item: ask.item, amount: ask.amount }, facts, cycle, money);
      return weighed ? `${weighed}\n${kept}` : kept;
    }
    case "restock": return restockAnswer(facts.restock);
    case "compare": return compareAnswer(facts, money);
    case "analyze": return analyzeAnswer(facts, cycle, money);
    case "forecast": return forecastAnswer(ask.month, facts, cycle, money);
    case "save_more": return saveAnswer(facts, cycle, money);
  }
}

function greetingFact(
  // deno-lint-ignore no-explicit-any
  snap: any, facts: AskFacts, todayIso: string | null, today: string, money: Money,
): string | null {
  if (!todayIso || (snap.data_errors ?? []).length) return null;
  const tz = snap.cycle?.timezone ?? "UTC";
  const appt = ((snap.appointments ?? []) as Array<{ title?: string; starts_at?: string }>).find((a) =>
    a.title && a.starts_at && Date.parse(a.starts_at) >= Date.now() &&
    new Date(a.starts_at).toLocaleDateString("en-CA", { timeZone: tz }) === todayIso
  );
  if (appt) return `فكرة: عندك ${today} ${appt.title}.`;
  if (facts.minor) return null;
  const limit = addDays(todayIso, 2);
  const bill = ((snap.obligations ?? []) as Array<{ title?: string; amount?: unknown; next_due?: string }>).find((o) =>
    o.title && num(o.amount) !== null && o.next_due && o.next_due.slice(0, 10) >= todayIso && o.next_due.slice(0, 10) <= limit
  );
  return bill ? `فكرة: ${bill.title} (${money(Number(bill.amount))}) مستحق يوم ${dayName(bill.next_due!)}.` : null;
}

function goldAnswer(karat: string | null, facts: AskFacts, today: string): string | null {
  const quotes = (facts.quotes ?? []).filter((q) => num(q.price) !== null && q.source);
  const main = quotes.find((q) => q.karat === (karat ?? "21"));
  if (!main) return null;
  const tz = facts.snap?.now_local?.time_zone ?? "Africa/Cairo";
  const when = main.published && !Number.isNaN(Date.parse(main.published))
    ? new Date(main.published).toLocaleString("ar-EG-u-nu-latn", { timeZone: tz, day: "numeric", month: "long", hour: "numeric", minute: "2-digit" })
    : `من أخبار ${today}`;
  const word = CURRENCY_WORD[main.currency] ?? main.currency;
  const line = `جرام الدهب عيار ${main.karat} بـ ${main.price.toLocaleString("en-US")} ${word} حسب ${main.source}، ${when}.`;
  const others = karat ? [] : quotes.filter((q) => q.karat !== main.karat).map((q) => `عيار ${q.karat}: ${q.price.toLocaleString("en-US")} ${word}`);
  return [line, ...others, "ده سعر تقريبي من الأخبار، مش سعر محل بعينه."].join("\n");
}

function fxAnswer(ask: { from: string; amount: number }, facts: AskFacts): string | null {
  const r = facts.rate;
  if (!r || r.to === ask.from || !(r.rate > 0)) return null;
  const value = r.rate * ask.amount;
  const said = value.toLocaleString("en-US", { maximumFractionDigits: value >= 10 ? 2 : 4 });
  const what = ask.amount === 1 ? CURRENCY_NAME[ask.from] ?? ask.from : `${ask.amount.toLocaleString("en-US")} ${CURRENCY_WORD[ask.from] ?? ask.from}`;
  return `${what} بـ ${said} ${CURRENCY_WORD[r.to] ?? r.to} تقريباً` + (r.updatedAt ? `، حسب آخر تحديث يوم ${dayName(r.updatedAt)}.` : ".") +
    "\nسعر البنك أو الصرافة ممكن يفرق شوية.";
}

/** The chef's numbered dishes only; the rest of the text is written for the model. */
function recipesAnswer(text: string | null | undefined): string | null {
  const dishes = (text ?? "").split("\n").filter((l) => /^\d+\. /.test(l));
  return dishes.length ? ["من اللي عندك في البيت:", ...dishes, "قولّي رقم الوصفة وأقولك خطواتها، أو أضيف الناقص للقايمة."].join("\n") : null;
}

type Cycle = { cycle_start?: string; cycle_end?: string; start_day?: number | null; days_left?: unknown };

/** The ledger days before payday (cycle_end is exclusive), or null when the forecast cannot be trusted. */
function beforePayday(facts: AskFacts, cycle: Cycle) {
  const ledger = facts.ledger;
  // No balance = the ledger opens at 0; no pace = an optimistic forecast; no pace_days = the old function, whose pace was a
  // ratio (20261233940000). All go to the model.
  if (!ledger || !cycle.cycle_end || num(facts.snap?.available) === null || !(Number(ledger.daily_burn) > 0) || num(ledger.pace_days) === null) return null;
  const days = dailyBalances(ledger).filter((d) => d.date < cycle.cycle_end!);
  return days.length && days.at(-1)!.date === addDays(cycle.cycle_end, -1) ? { ledger, days } : null;
}

/** The tightest day before payday, what makes it tight, and the most that can be spent every day without going short. */
function monthEnd(facts: AskFacts, cycle: Cycle, money: Money) {
  const f = beforePayday(facts, cycle);
  if (!f) return null;
  const { ledger, days } = f;
  const burn = Number(ledger.daily_burn);
  const lowest = days.reduce((a, b) => (b.balance < a.balance ? b : a));
  const bill = (ledger.event_days ?? []).flatMap((d) => (d.events ?? []).map((e) => ({ date: d.date, title: e.title, amount: Number(e.amount) })))
    .filter((e) => e.date <= lowest.date && e.amount < 0 && e.title).sort((a, b) => a.amount - b.amount)[0];
  return {
    lowest, burn,
    cause: bill ? `بعد ${bill.title} (${money(-bill.amount)}) والمصروف اليومي` : "من المصروف اليومي",
    until: cycle.start_day ? "لحد المرتب" : "لآخر الشهر",
    safe: Math.floor(Math.min(...days.map((d, i) => (d.balance + burn * (i + 1)) / (i + 1)))),
    note: firstGuess(ledger),
  };
}
const firstGuess = (ledger: ForwardLedger) => Number(ledger.pace_days) < 7 ? `\nده تقدير أول من صرف ${daysText(Number(ledger.pace_days))} بس.` : "";

function enoughAnswer(facts: AskFacts, cycle: Cycle, money: Money): string | null {
  const m = monthEnd(facts, cycle, money);
  if (!m) return null;
  if (m.lowest.balance >= 0) {
    return `أيوه، هتكفي ${m.until}.\nأضيق يوم ${dayName(m.lowest.date)}: يفضل ${money(m.lowest.balance)} ${m.cause}.` +
      `\nالحساب على متوسط صرفك: ${money(m.burn)} في اليوم.` + m.note;
  }
  return `لا، على الوتيرة دي (${money(m.burn)} في اليوم) مش هتكفي ${m.until}.\nأضيق يوم ${dayName(m.lowest.date)}: هتقصر ${money(-m.lowest.balance)} ${m.cause}.` +
    (m.safe > 0 ? `\nعشان تكفي، خلي صرفك ${money(m.safe)} في اليوم.` : "\nالالتزامات لوحدها أكبر من اللي معاك، حتى من غير مصروف يومي.") + m.note;
}

function affordAnswer(ask: { amount: number; item: string }, facts: AskFacts, cycle: Cycle, money: Money): string | null {
  const f = beforePayday(facts, cycle);
  if (!f) return null;
  // Payday's own salary is not in the ledger, so the verdict stops the day before it.
  const r = simulatePurchase({ ...f.ledger, cycle_end: f.days.at(-1)!.date }, ask.amount);
  if (!r) return null;
  const low = r.after.lowest!;
  const later = (cycle.start_day ? `\nالأحسن تستنى لبعد القبض يوم ${dayName(cycle.cycle_end!)}.` : "") + firstGuess(f.ledger);
  if (r.verdict === "ok") {
    return `أيوه تقدر: ${ask.item} بـ ${money(r.purchase)} وكل اللي مستحق قبل القبض متغطي.\n` +
      `أقل رصيد متوقع ${money(low.balance)} يوم ${dayName(low.date)}.` + firstGuess(f.ledger);
  }
  if (r.verdict === "already_short") {
    const short = r.before.first_negative!;
    return `مش دلوقتي: الفلوس متوقع تقصر يوم ${dayName(short.date)} حتى من غير الشرا ده.${later}`;
  }
  const bill = r.newly_uncovered[0];
  const short = r.after.first_negative!;
  const why = bill
    ? `${bill.title} (${money(bill.amount)}) يوم ${dayName(bill.date)} مش هيتغطى`
    : `الفلوس هتقصر يوم ${dayName(short.date)}`;
  return `الأحسن لأ: لو اشتريت ${ask.item} بـ ${money(r.purchase)}، ${why}، وأقل رصيد هيبقى ${money(low.balance)}.${later}`;
}

function compareAnswer(facts: AskFacts, money: Money): string | null {
  const w = facts.window;
  if (!w) return null;
  if (w.before.total <= 0) return `لحد دلوقتي صرفت ${money(w.now.total)}. الدورة اللي فاتت مش متسجلة عندي كاملة، فالمقارنة هتبقى جاهزة الدورة الجاية.`;
  const lines = [`لحد دلوقتي صرفت ${money(w.now.total)}، ونفس الأيام من الدورة اللي فاتت ${money(w.before.total)}.`, versusLastCycle(w.now.total, w.before.total, money)!];
  const [rise] = risesOf(w.now, w.before);
  if (rise) lines.push(`أكتر زيادة: ${rise.name}، أعلى بـ ${money(rise.rise)}.`);
  return lines.join("\n");
}

/** What was spent, on what, against last time, whether it lasts, and one next step. A line without its facts is left out. */
function analyzeAnswer(facts: AskFacts, cycle: Cycle, money: Money): string | null {
  const w = facts.window, today = facts.snap?.now_local?.date;
  if (!w || !(w.now.total > 0) || !cycle.cycle_start || !today) return null;
  const lines = [`صرفت ${money(w.now.total)} في ${daysText(daysBetween(cycle.cycle_start, today) + 1)}.`];
  const top = topOf(w.now.byCategory, 3).map(([k, v]) => `${k} ${money(v)}`).join("، ");
  if (top) lines.push(`- أكتر حاجة: ${top}.`);
  const versus = versusLastCycle(w.now.total, w.before.total, money);
  const [rise] = risesOf(w.now, w.before);
  if (versus) lines.push(`- ${versus}${rise ? ` أكتر زيادة ${rise.name}: ${money(rise.rise)}.` : ""}`);
  const m = monthEnd(facts, cycle, money);
  if (m) {
    lines.push(m.lowest.balance >= 0
      ? `- الفلوس هتكفي ${m.until}، وأضيق يوم ${dayName(m.lowest.date)} يفضل ${money(m.lowest.balance)}.`
      : `- الفلوس مش هتكفي ${m.until}: هتقصر ${money(-m.lowest.balance)} يوم ${dayName(m.lowest.date)}.`);
    if (m.lowest.balance < 0 && m.safe > 0) lines.push(`الخطوة الجاية: خلي صرفك ${money(m.safe)} في اليوم بدل ${money(m.burn)}.`);
    else if (rise) lines.push(`الخطوة الجاية: لو ${rise.name} رجعت لمستواها اللي فات، توفّر حوالي ${money(rise.rise)}.`);
    if (m.note) lines.push(m.note.trim());
  }
  return lines.join("\n");
}

function forecastAnswer(month: "this" | "next", facts: AskFacts, cycle: Cycle, money: Money): string | null {
  const f = beforePayday(facts, cycle);
  const left = num(cycle.days_left), spent = num(facts.snap?.spent);
  if (!f || !left || spent === null) return null;
  const burn = Number(f.ledger.daily_burn), start = cycle.cycle_end!, nextDays = 30, end = addDays(start, nextDays);
  const events = (f.ledger.event_days ?? []).flatMap((d) => (d.events ?? []).map((e) => ({ date: d.date, title: e.title ?? "", amount: -Number(e.amount) })))
    .filter((e) => e.amount > 0);
  const line = (days: number, bills: typeof events) => {
    const daily = Math.round(burn * days), total = bills.reduce((s, e) => s + e.amount, 0);
    const names = [...bills].sort((a, b) => b.amount - a.amount).slice(0, 3).map((e) => `${e.title} ${money(e.amount)}`).join("، ");
    return { total: daily + Math.round(total), text: `${money(daily)} مصروف يومي (${money(burn)} في اليوم)${bills.length ? `، و${money(total)} التزامات (${names})` : ""}` };
  };
  const now = line(left, events.filter((e) => e.date < start));
  const basis = firstGuess(f.ledger) || "\nالحساب من صرفك الفعلي في آخر 28 يوم.";
  const thisCycle = `الدورة دي هتقفل على حوالي ${money(Math.round(spent) + now.total)}: صرفت ${money(spent)}، وفاضل ${daysText(left)} فيهم ${now.text}.`;
  // The bills of the month after must be inside the horizon, or they would be missing without a word.
  if (addDays(f.ledger.as_of, Number(f.ledger.horizon_days)) < addDays(end, -1)) return month === "this" ? thisCycle + basis : null;
  const next = line(nextDays, events.filter((e) => e.date >= start && e.date < end));
  return month === "this"
    ? `${thisCycle}\nوالشهر الجاي حوالي ${money(next.total)}.${basis}`
    : `الشهر الجاي متوقع حوالي ${money(next.total)}: ${next.text}.\nو${thisCycle}${basis}`;
}

function saveAnswer(facts: AskFacts, cycle: Cycle, money: Money): string | null {
  const w = facts.window, today = facts.snap?.now_local?.date, left = num(cycle.days_left);
  if (!w || !cycle.cycle_start || !today || !left) return null;
  const rises = risesOf(w.now, w.before).slice(0, 2);
  const lines = rises.map((r) => `- ${r.name}: ${money(r.spent)}، أعلى بـ ${money(r.rise)} من نفس الأيام في الدورة اللي فاتت.`);
  if (!lines.length) {
    // No rise to undo: 15% off the two biggest flexible ones, for the days that are left (the rule of weekly_savings_plan).
    const elapsed = daysBetween(cycle.cycle_start, today) + 1;
    if (elapsed < 5) return null;
    for (const [name, spent] of topOf(w.now.byCategory, 20).filter(([k]) => !NOT_FLEXIBLE.test(k)).slice(0, 2)) {
      const saved = Math.round(spent / elapsed * left * 0.15);
      if (saved >= 1) lines.push(`- ${name}: لو قلّلت 15% في الأيام الباقية توفّر حوالي ${money(saved)}.`);
    }
  }
  return lines.length ? `أسهل مكان توفّر منه:\n${lines.join("\n")}` : null;
}

/** restock_on_budget writes for the model: drop its asides, and give up if any instruction is left. */
function restockAnswer(text: string | null | undefined): string | null {
  if (!text) return null;
  const clean = text
    .replace(" (ابدأ ردك بيه)", "").replace(" (قوله بوضوح)", "").replace(" (قوله قبل ما يشتري)", "")
    .replace("اسأل العميل عن سعرهم لو عايز يدخلوا، ماتخمنش سعر.", "قولّي سعرهم لو عايزهم يدخلوا.")
    .replace("فاسأله مين هياكله. ماتشيلوش من نفسك.", "مين هياكله؟")
    .replace("الأرقام دي بس اللي تتقال. ", "")
    .trim();
  return /قوله|قول للعميل|اسأل|للعميل|ابدأ ردك|^مرفوض|^مقدرتش/.test(clean) ? null : clean;
}

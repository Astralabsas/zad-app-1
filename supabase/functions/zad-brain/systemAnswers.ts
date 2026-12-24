// The system answers, not the model (owner, 24/12): buildSnapshot and the planning engines already
// hold the answer to most everyday questions, so a clear one costs zero model calls.
//
// Same bar as fastPath.ts: a wrong match is worse than a miss. Every pattern is anchored to the whole
// message, and a missing fact gives null (the model takes it), never a guess and never a zero.

import { countryCode } from "../_shared/dialect.ts";
import { normalizeDigits } from "./fastPath.ts";
import { dailyBalances, type ForwardLedger, simulatePurchase } from "./whatIf.ts";
import type { GoldQuote } from "../zad-core-intelligence/searchQuality.ts";

export type Ask =
  | { kind: "money_left" | "spent" | "top_category" | "daily" | "due" | "subscriptions" | "debts" | "salary" | "enough" }
  | { kind: "shopping_list" | "low_stock" | "medicines" }
  | { kind: "greet_morning" | "greet_evening" | "thanks" | "bye" | "ack" | "howru" }
  | { kind: "spent_category"; group: string }
  | { kind: "have_item"; item: string }
  | { kind: "appointments"; day: "today" | "tomorrow" | "next" }
  | { kind: "gold"; karat: string | null }
  | { kind: "weather"; day: "today" | "tomorrow"; rain: boolean }
  | { kind: "afford"; amount: number; item: string }
  | { kind: "restock"; budget: number };

export type AskKind = Ask["kind"];

export interface AskFacts {
  // deno-lint-ignore no-explicit-any
  snap?: any;
  ledger?: ForwardLedger | null;
  quotes?: GoldQuote[] | null;
  restock?: string | null;
  minor?: boolean;
  /** «تمام» بعد سؤال من زاد هي رد عليه، مش كلام صغير: null = مانعرفش. */
  openQuestion?: boolean | null;
}

/** Money is never read out to a child account. */
export const MONEY_ASKS: ReadonlySet<AskKind> = new Set<AskKind>([
  "money_left", "spent", "spent_category", "top_category", "daily", "due", "subscriptions", "debts", "salary",
  "enough", "afford", "restock",
]);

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

const SIMPLE: Array<[Exclude<AskKind, "spent_category" | "have_item" | "appointments" | "gold" | "weather" | "afford" | "restock">, RegExp[]]> = [
  ["money_left", rx(
    `(?:فاضل|فاضلي|باقي|متبقي)(?: (?:معايا|معي|لي|ليا|عندي))? (?:كام|كم|قد ايه)(?: (?:في|من) (?:الميزانيه|المصروف|الفلوس))?${PERIOD}`,
    `(?:كام|كم|قد ايه) (?:فاضل|فاضلي|باقي|متبقي)(?: (?:معايا|معي|لي|ليا|عندي))?(?: (?:في|من) (?:الميزانيه|المصروف|الفلوس|الراتب|المرتب))?${PERIOD}`,
    `(?:معايا|معي|عندي) (?:كام|كم)(?: (?:فلوس|دلوقتي|الحين))?${PERIOD}`,
    `(?:وش|ايش|ايه) (?:الباقي|المتبقي|المتاح)(?: (?:عندي|معايا|من الميزانيه|من الراتب))?`,
    `(?:المتاح|رصيدي) (?:عندي )?(?:كام|كم)${PERIOD}`,
  )],
  ["spent", rx(
    `(?:انا )?(?:صرفت|صرفنا) (?:كام|كم|قد ايه)${PERIOD}`,
    `(?:كام|كم|قد ايه) (?:اللي )?(?:صرفت|صرفنا|صرفته)${PERIOD}`,
    `(?:وش|ايش) (?:صرفت|صرفنا|مصروفي)${PERIOD}`,
    `مصروفي (?:كام|كم)${PERIOD}`,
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
    `(?:هل )?الفلوس (?:هتكفي|هتكفيني|بتكفي|تكفي|تكفيني|حتكفي)`,
  )],
  ["shopping_list", rx(
    `(?:ايه|وش|ايش) (?:اللي )?(?:في|علي|ب) ?(?:قايمه|قائمه|لسته|ليسته)(?: (?:الشرا|الشراء|التسوق|المشتريات))?`,
    `(?:وريني |اعرض )?(?:قايمه|قائمه|لسته|ليسته) (?:الشرا|الشراء|التسوق|المشتريات|المقاضي)`,
    `(?:ايه|وش|ايش) (?:اللي )?(?:ناقص اشتريه|محتاج اشتريه|في المقاضي)|(?:وش|ايش) المقاضي`,
  )],
  ["low_stock", rx(
    `(?:ايه|وش|ايش) (?:اللي )?(?:قرب يخلص|هيخلص|بيخلص|خلص|بيخلص قريب|قرب يخلص قريب|ناقص)(?: قريب)?(?: (?:في|من|ب) ?(?:البيت|المخزن))?`,
    `(?:ايه|وش|ايش) (?:اللي )?(?:قرب يخلص|ناقصنا|ناقصني)`,
  )],
  ["medicines", rx(
    `(?:ايه |وش |ايش )?(?:ادويتي|ادويه بتاعتي)(?: (?:ايه|وش هي))?(?: ومواعيدها(?: امتي| متي)?)?`,
    `(?:مواعيد )(?:ادويتي|دوايا)(?: (?:امتي|متي|ايه))?`,
    `(?:دوايا|ادويتي) (?:امتي|متي)`,
  )],
  ["greet_morning", rx("صباح (?:الخير|النور|الفل|الورد|الخيرات)")],
  ["greet_evening", rx("مساء (?:الخير|النور|الفل|الورد|الخيرات)")],
  ["thanks", rx("(?:شكرا|متشكر|متشكره|تسلم|تسلمي|مشكور|يعطيك العافيه|الف شكر|شكرا جزيلا|تسلم ايدك)(?: (?:جدا|ليك|لك|اوي))?")],
  ["bye", rx("تصبح علي خير|تصبحي علي خير|تصبحون علي خير|مع السلامه|باي|سلام")],
  ["ack", rx("تمام|ماشي|اوك|اوكي|ok|okay|زين|👍|👍🏻|👍🏼|👍🏽")],
  ["howru", rx("(?:انت )?(?:عامل ايه|اخبارك ايه|ازيك|ازيك عامل ايه)|(?:ايه )?اخبارك|شلونك|كيف حالك|كيفك|وش اخبارك|ايش اخبارك")],
];

const CATEGORY_GROUPS: Array<{ group: string; words: string; keys: RegExp }> = [
  { group: "الأكل", words: "الاكل|اكل|الطعام", keys: /بقال|مطعم|مطاعم|طعام|اكل|أكل/ },
  { group: "المطاعم", words: "المطاعم|مطاعم", keys: /مطعم|مطاعم/ },
  { group: "البقالة", words: "البقاله|السوبر ماركت|المقاضي", keys: /بقال/ },
  { group: "المواصلات", words: "المواصلات|مواصلات", keys: /مواصلات/ },
  { group: "البنزين", words: "البنزين|بنزين|الوقود", keys: /وقود|بنزين/ },
  { group: "الفواتير", words: "الفواتير|فواتير", keys: /فاتور|فواتير/ },
  { group: "الصحة", words: "الصحه|العلاج", keys: /صح|علاج/ },
  { group: "التعليم", words: "التعليم|المدارس|الدروس", keys: /تعليم|مدارس|دروس/ },
  { group: "الترفيه", words: "الترفيه|الخروجات", keys: /ترفيه|خروج/ },
  { group: "الملابس", words: "الملابس|اللبس|الهدوم", keys: /ملابس|لبس/ },
];
const CATEGORY_WORDS = CATEGORY_GROUPS.map((g) => g.words).join("|");
const SPENT_CATEGORY = rx(
  `(?:انا )?(?:صرفت|صرفنا) (?:كام|كم|قد ايه) (?:علي|ع|في) (${CATEGORY_WORDS})${PERIOD}`,
  `(?:كام|كم|قد ايه|وش|ايش) (?:صرفت|صرفنا) (?:علي|ع|في) (${CATEGORY_WORDS})${PERIOD}`,
  `مصروف (${CATEGORY_WORDS}) (?:كام|كم)${PERIOD}`,
);

const HAVE_ITEM = rx(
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
  `(?:سعر )?(?:(?:جرام|غرام) )?${METAL}${KARAT}${NOW} (?:بكام|بكم|كام|كم)${NOW}`,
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
const RESTOCK = rx(
  `(?:معايا|معي|عندي) (\\d{1,7}(?:\\.\\d{1,2})?)${CUR},? (?:اجيب|اشتري) (?:ايه|وش|ايش) (?:للبيت|البيت)`,
  `(?:معايا|معي|عندي) (\\d{1,7}(?:\\.\\d{1,2})?)${CUR},? (?:ايه|وش|ايش) (?:اجيب|اشتري) (?:للبيت|البيت)`,
  `(?:اجيب|اشتري) (?:ايه|وش|ايش) للبيت ب ?(\\d{1,7}(?:\\.\\d{1,2})?)${CUR}`,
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
    if (normalize(part) === item) return part;
  }
  return item;
}

export function parseAsk(raw: string): Ask | null {
  const m = normalize(raw);
  // A second question mark inside = two questions.
  if (!m || m.length > 70 || /[؟?]/.test(m)) return null;

  for (const [kind, patterns] of SIMPLE) {
    if (first(patterns, m)) return { kind } as Ask;
  }
  let hit = first(SPENT_CATEGORY, m);
  if (hit) {
    const word = hit[1];
    return { kind: "spent_category", group: CATEGORY_GROUPS.find((g) => g.words.split("|").includes(word))!.group };
  }
  for (const [re, type] of APPOINTMENTS) {
    const a = re.exec(m);
    if (!a) continue;
    if (type === "next") return { kind: "appointments", day: "next" };
    return { kind: "appointments", day: !a[1] ? "next" : tomorrowWord(a[1]) ? "tomorrow" : "today" };
  }
  hit = first(GOLD, m);
  if (hit) return { kind: "gold", karat: hit[1] ?? null };
  hit = first(WEATHER, m);
  if (hit) return { kind: "weather", day: tomorrowWord(hit[1]) ? "tomorrow" : "today", rain: /مطر/.test(m) };
  hit = first(AFFORD, m);
  if (hit) {
    const item = hit[1].trim(), amount = Number(hit[2]);
    if (amount > 0 && !/(^|\s)(و|ولا|او|كل)(\s|$)|،|,/.test(item)) return { kind: "afford", amount, item: asTyped(raw, item) };
    return null;
  }
  hit = first(RESTOCK, m);
  if (hit) return Number(hit[1]) > 0 ? { kind: "restock", budget: Number(hit[1]) } : null;
  hit = first(HAVE_ITEM, m);
  if (hit) {
    const item = hit[1].trim();
    // «عندنا مواعيد ايه» وأخواتها مش صنف.
    if (/\d|(^|\s)(ايه|وش|ايش|كام|كم|مواعيد|ميعاد|موعد|ديون|فلوس|اشتراكات|دوا|ادويه|و|ولا|مش|ما)(\s|$)/.test(item)) return null;
    return { kind: "have_item", item };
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
const addDays = (iso: string, n: number) => new Date(Date.parse(`${iso}T00:00:00Z`) + n * DAY_MS).toISOString().slice(0, 10);
const dayName = (iso: string) =>
  new Date(`${iso}T00:00:00Z`).toLocaleDateString("ar-EG-u-nu-latn", { timeZone: "UTC", day: "numeric", month: "long" });

const itemKey = (s: string) => normalize(s).split(" ").map((w) => w.replace(/^ال(?=..)/, "")).join(" ");

export function answerAsk(ask: Ask, facts: AskFacts): string | null {
  const snap = facts.snap ?? {};
  const eg = countryCode(snap.country) === "EG";
  const today = eg ? "النهارده" : "اليوم";

  if (ask.kind === "thanks") return "العفو، أنا معاك.";
  if (ask.kind === "bye") return "وأنت من أهل الخير.";
  if (ask.kind === "howru") return `الحمد لله تمام. قولّي أقدر أساعدك في إيه ${today}؟`;
  if (ask.kind === "ack") return facts.openQuestion === false ? "👍 وأنا موجود لو احتجت حاجة." : null;

  if (ask.kind === "gold") return goldAnswer(ask.karat, facts, today);

  const currency = typeof snap.currency === "string" && snap.currency !== "غير معروف" ? ` ${snap.currency}` : "";
  const money = (n: number) => `${n.toLocaleString("en-US", { maximumFractionDigits: 2 })}${currency}`;
  const todayIso: string | null = snap.now_local?.date ?? null;

  if (ask.kind === "greet_morning" || ask.kind === "greet_evening") {
    const hello = ask.kind === "greet_morning" ? "صباح النور" : "مساء النور";
    const fact = greetingFact(snap, facts, todayIso, today, money);
    return fact ? `${hello}. ${fact}` : `${hello}، أنا معاك.`;
  }

  // Any source that failed to load makes «none» and «zero» unsafe to say.
  if (!facts.snap || (snap.data_errors ?? []).length) return null;
  if (facts.minor && MONEY_ASKS.has(ask.kind)) return null;

  const cycle = snap.cycle ?? {};
  const daysLeft = num(cycle.days_left);

  switch (ask.kind) {
    case "money_left": {
      const available = num(snap.available), remaining = num(snap.remaining), committed = num(snap.committed);
      if (available === null || remaining === null) return null;
      const lines = [`المتاح معاك ${money(available)}.`];
      if (committed) lines.push(`الباقي ${money(remaining)}، منه ${money(committed)} محجوز لالتزامات جاية.`);
      if (daysLeft) lines.push(`فاضل ${daysLeft} يوم على آخر الدورة.`);
      return lines.join("\n");
    }
    case "spent": {
      const spent = num(snap.spent);
      return spent === null ? null : `صرفت ${money(spent)} من أول الدورة دي.`;
    }
    case "spent_category": {
      const keys = CATEGORY_GROUPS.find((g) => g.group === ask.group)!.keys;
      const rows = Object.entries(snap.byCategory ?? {}).filter(([k, v]) => keys.test(k) && num(v) !== null) as Array<[string, number]>;
      if (!rows.length) return null;
      const total = rows.reduce((s, [, v]) => s + Number(v), 0);
      const parts = rows.length > 1 ? ` (${rows.map(([k, v]) => `${k} ${money(Number(v))}`).join("، ")})` : "";
      return `صرفت على ${ask.group} ${money(total)} من أول الدورة دي${parts}.`;
    }
    case "top_category": {
      const rows = (Object.entries(snap.byCategory ?? {}) as Array<[string, number]>)
        .filter(([k, v]) => k !== "تحويلات" && Number(v) > 0).sort((a, b) => Number(b[1]) - Number(a[1]));
      if (!rows.length) return null;
      const next = rows.slice(1, 3).map(([k, v]) => `${k} ${money(Number(v))}`).join("، ");
      return `أكتر حاجة الدورة دي: ${rows[0][0]} بـ ${money(Number(rows[0][1]))}.` + (next ? `\nوبعدها: ${next}.` : "");
    }
    case "daily": {
      const daily = num(snap.dailyAllowanceLeft);
      if (daily === null) return null;
      if (daily <= 0) return "مفيش متاح للصرف اليومي دلوقتي من غير ما تقرب من الفلوس المحجوزة.";
      return `تقدر تصرف حوالي ${money(daily)} في اليوم` + (daysLeft ? `، لمدة ${daysLeft} يوم لحد آخر الدورة.` : ".");
    }
    case "due": {
      const items = ((snap.obligations ?? []) as Array<{ title?: string; amount?: unknown; next_due?: string }>)
        .filter((o) => o.title && num(o.amount) !== null && o.next_due)
        .sort((a, b) => a.next_due!.localeCompare(b.next_due!));
      if (!items.length) return num(snap.committed) === 0 ? "مفيش حاجة مستحقة متسجلة لحد آخر الدورة." : null;
      const lines = items.slice(0, 5).map((o) => `- ${o.title}: ${money(Number(o.amount))} يوم ${dayName(o.next_due!.slice(0, 10))}`);
      return `المستحق قبل آخر الدورة:\n${lines.join("\n")}` + (items.length > 5 ? `\nوغيرهم ${items.length - 5}.` : "");
    }
    case "subscriptions": {
      const subs = ((snap.upcoming ?? []) as Array<{ type: string; name: string; when: string }>).filter((u) => u.type === "subscription");
      if (!subs.length) return null;
      return "اشتراكاتك وميعاد تجديدها:\n" + subs.map((s) => `- ${s.name}: ${dayName(s.when.slice(0, 10))}`).join("\n");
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
      return `المرتب المفروض ينزل يوم ${dayName(cycle.cycle_end)}، يعني بعد ${daysLeft} يوم.`;
    }
    case "shopping_list": {
      const list = snap.shopping_list_pending as string[] | undefined;
      if (!list) return null;
      return list.length ? "في قايمة الشرا:\n" + list.map((i) => `- ${i}`).join("\n") : "قايمة الشرا فاضية.";
    }
    case "low_stock": {
      const low = ((snap.stock ?? []) as Array<{ name: string; qty: unknown; daysLeft: number | null }>)
        .filter((s) => num(s.qty) === 0 || (s.daysLeft !== null && s.daysLeft <= 2));
      if (!low.length) return null;
      const lines = low.slice(0, 8).map((s) =>
        num(s.qty) === 0 || s.daysLeft === 0 ? `- ${s.name}: خلص أو على وشك` : `- ${s.name}: فاضله حوالي ${s.daysLeft} يوم`
      );
      return `اللي قرب يخلص:\n${lines.join("\n")}`;
    }
    case "have_item": {
      const wanted = ` ${itemKey(ask.item)} `;
      const found = ((snap.stock ?? []) as Array<{ name: string; qty: unknown; unit?: string | null }>)
        .filter((s) => s.name && num(s.qty) !== null && ` ${itemKey(s.name)} `.includes(wanted));
      if (!found.length) return null;
      return found.slice(0, 3).map((s) =>
        num(s.qty)! > 0 ? `أيوه، ${s.name}: ${num(s.qty)}${s.unit ? ` ${s.unit}` : ""}.` : `${s.name} خلص.`
      ).join("\n");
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
      const due = all.filter((a) => localDay(a.starts_at!) === date);
      return due.length ? `مواعيد ${label}:\n${due.map((a) => `- ${line(a)}`).join("\n")}` : `مفيش مواعيد متسجلة ${label}.`;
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
    case "enough":
      return enoughAnswer(facts, cycle, money);
    case "afford":
      return affordAnswer(ask, facts, cycle, money);
    case "restock":
      return restockAnswer(facts.restock);
  }
}

function greetingFact(
  // deno-lint-ignore no-explicit-any
  snap: any, facts: AskFacts, todayIso: string | null, today: string, money: (n: number) => string,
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
  return bill ? `فكرة: ${bill.title} (${money(Number(bill.amount))}) مستحق يوم ${dayName(bill.next_due!.slice(0, 10))}.` : null;
}

function goldAnswer(karat: string | null, facts: AskFacts, today: string): string | null {
  const quotes = (facts.quotes ?? []).filter((q) => num(q.price) !== null && q.source);
  const main = quotes.find((q) => q.karat === (karat ?? "21"));
  if (!main) return null;
  const tz = facts.snap?.now_local?.time_zone ?? "Africa/Cairo";
  const when = main.published && !Number.isNaN(Date.parse(main.published))
    ? new Date(main.published).toLocaleString("ar-EG-u-nu-latn", { timeZone: tz, day: "numeric", month: "long", hour: "numeric", minute: "2-digit" })
    : `من أخبار ${today}`;
  const line = `جرام الدهب عيار ${main.karat} بـ ${main.price.toLocaleString("en-US")} ${main.currency} حسب ${main.source}، ${when}.`;
  const others = karat ? [] : quotes.filter((q) => q.karat !== main.karat).map((q) => `عيار ${q.karat}: ${q.price.toLocaleString("en-US")} ${q.currency}`);
  return [line, ...others, "ده سعر تقريبي من الأخبار، مش سعر محل بعينه."].join("\n");
}

/** The ledger days before payday (cycle_end is exclusive), or null when the forecast cannot be trusted. */
function beforePayday(facts: AskFacts, cycle: { cycle_end?: string }) {
  const ledger = facts.ledger;
  // No balance = the ledger opens at 0; no burn rate = an optimistic forecast. Both go to the model.
  if (!ledger || !cycle.cycle_end || num(facts.snap?.available) === null || !(Number(ledger.daily_burn) > 0)) return null;
  const days = dailyBalances(ledger).filter((d) => d.date < cycle.cycle_end!);
  return days.length && days.at(-1)!.date === addDays(cycle.cycle_end, -1) ? { ledger, days } : null;
}

function enoughAnswer(facts: AskFacts, cycle: { cycle_end?: string; start_day?: number | null }, money: (n: number) => string): string | null {
  const f = beforePayday(facts, cycle);
  if (!f) return null;
  const { ledger, days } = f;
  const lowest = days.reduce((a, b) => (b.balance < a.balance ? b : a));
  const events = (ledger.event_days ?? []).flatMap((d) => (d.events ?? []).map((e) => ({ date: d.date, title: e.title, amount: Number(e.amount) })));
  const bill = events.filter((e) => e.date <= lowest.date && e.amount < 0 && e.title).sort((a, b) => a.amount - b.amount)[0];
  const cause = bill ? `بعد ${bill.title} (${money(-bill.amount)}) والمصروف اليومي` : "من المصروف اليومي";
  const until = cycle.start_day ? "لحد المرتب" : "لآخر الشهر";
  // The most that can be spent every day without any day going below zero.
  const safe = Math.floor(Math.min(...days.map((d, i) => (d.balance + Number(ledger.daily_burn) * (i + 1)) / (i + 1))));
  if (lowest.balance >= 0) {
    return `أيوه، هتكفي ${until}.\nأضيق يوم ${dayName(lowest.date)}: يفضل ${money(lowest.balance)} ${cause}.` +
      (safe > 0 ? `\nطول ما صرفك في حدود ${money(safe)} في اليوم.` : "");
  }
  return `لا، على الوتيرة دي مش هتكفي ${until}.\nأضيق يوم ${dayName(lowest.date)}: هتقصر ${money(-lowest.balance)} ${cause}.` +
    (safe > 0 ? `\nعشان تكفي، خلي صرفك ${money(safe)} في اليوم.` : "\nالالتزامات لوحدها أكبر من اللي معاك، حتى من غير مصروف يومي.");
}

function affordAnswer(
  ask: { amount: number; item: string },
  facts: AskFacts,
  cycle: { cycle_end?: string; start_day?: number | null },
  money: (n: number) => string,
): string | null {
  const f = beforePayday(facts, cycle);
  if (!f) return null;
  // Payday's own salary is not in the ledger, so the verdict stops the day before it.
  const r = simulatePurchase({ ...f.ledger, cycle_end: f.days.at(-1)!.date }, ask.amount);
  if (!r) return null;
  const low = r.after.lowest!;
  const later = cycle.start_day ? `\nالأأمن تأجلها لبعد القبض يوم ${dayName(cycle.cycle_end!)}.` : "";
  if (r.verdict === "ok") {
    return `أيوه تقدر: ${ask.item} بـ ${money(r.purchase)} وكل اللي مستحق قبل القبض متغطي.\n` +
      `أقل رصيد متوقع ${money(low.balance)} يوم ${dayName(low.date)}.`;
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

/** restock_on_budget writes for the model: drop its asides, and give up if any instruction is left. */
function restockAnswer(text: string | null | undefined): string | null {
  if (!text) return null;
  const clean = text
    .replace(" (ابدأ ردك بيه)", "").replace(" (قوله بوضوح)", "").replace(" (قوله قبل ما يشتري)", "")
    .replace("اسأل العميل عن سعرهم لو عايز يدخلوا، ماتخمنش سعر.", "قولّي سعرهم لو عايزهم يدخلوا.")
    .replace("فاسأله مين هياكله. ماتشيلوش من نفسك.", "مين هياكله؟")
    .trim();
  return /قوله|قول للعميل|اسأل|للعميل|ابدأ ردك|^مرفوض|^مقدرتش/.test(clean) ? null : clean;
}

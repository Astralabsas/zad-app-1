// plan 3.4: a price or a weekday the customer reads must come from somewhere, and a weak model must not need a tool for it.

import { CURRENCY, normalizeDigits } from "../_shared/or/numberGuard.ts";
import { plain } from "./saidTime.ts";

export const PRICE_WAIT_MS = 4000;

// Matched on plain() text. [pattern, name searched for]
const GOODS: ReadonlyArray<readonly [string, string]> = [
  ["غساله (?:ال)?(?:اطباق|مواعين)", "غسالة أطباق"], ["غساله", "غسالة"], ["ديب فريزر", "ديب فريزر"], ["فريزر", "فريزر"],
  ["تلاجه|ثلاجه", "تلاجة"], ["بوتاجاز|بوتوجاز", "بوتاجاز"], ["تكييف|مكيف", "تكييف"], ["سخان", "سخان"],
  ["موبايل|تليفون|تلفون|جوال", "موبايل"], ["ايفون", "ايفون"], ["لابتوب|لاب توب", "لابتوب"], ["تابلت|ايباد", "تابلت"],
  ["تلفزيون|تليفزيون|شاشه", "تلفزيون"], ["ميكروويف|ميكرويف", "ميكروويف"], ["مكنسه", "مكنسة كهربائية"], ["مروحه", "مروحة"],
  ["دفايه", "دفاية"], ["كنبه", "كنبة"], ["سرير", "سرير"], ["دولاب", "دولاب"], ["كمبيوتر", "كمبيوتر"],
  ["fridge|refrigerator", "fridge"], ["washing machine|washer", "washing machine"], ["dishwasher", "dishwasher"],
  ["oven|stove|cooker", "oven"], ["air conditioner|ac", "air conditioner"], ["iphone", "iPhone"], ["phone", "phone"],
  ["laptop", "laptop"], ["tv|television", "TV"], ["heater", "water heater"], ["freezer", "freezer"], ["microwave", "microwave"],
  ["buzdolab[ıi]", "buzdolabı"], ["çama[sş][ıi]r makinesi", "çamaşır makinesi"], ["klima", "klima"],
];
// «في التلاجة» is where something is, not the thing asked about.
const GOODS_RE = GOODS.map(([p, name]) =>
  [new RegExp(`(?<=^| )(?<!(?:في|من|in|on) )[وفبل]?(?:ال|لل)?(?:${p})(?: (?:\\d{1,2}|pro|max))*(?=ها| |$)`), name] as const
);

const words = (p: string) => new RegExp(`(?<=^| )[وف]?(?:${p})(?= |$)`);
const PRICE = words("بكام|بكم|(?:كام|كم) (?:سعر|تمن|ثمن)|(?:ال)?(?:سعر|اسعار|تمن|ثمن)\\S*|how much (?:is|are|does|would|for)|price (?:of|for)|ne kadar|fiyat[ıi]?");
/** A price being asked, not a price being told: only this may borrow the thing from an earlier message. */
const HOW_MUCH = words("بكام|بكم|(?:كام|كم) (?:سعر|تمن|ثمن)|(?:ال)?(?:سعر|تمن)\\S* (?:كام|كم)|how much|ne kadar");
const NEW = words("(?:ال)?جديده?|new|yeni");
const BUY = words("(?:ا|ن|ت)(?:جيب|شتري|غير)\\S*|استبدل\\S*|شراء|buy|replace|almali|alayim");
const REPAIR = words("(?:ا|ن|ت)صلح\\S*|(?:ال)?(?:تصليح|اصلاح|صيانه)\\S*|repair|fix|tamir");
const DECIDE = words("ولا|ام|احسن|افضل|تستاهل|يستاهل|تستحق|قارن\\S*|مقارنه|compare|worth|better|or|yoksa");

const goodsIn = (text: string): string | null => {
  for (const [re, name] of GOODS_RE) {
    const m = text.match(re);
    if (m) return name + (m[0].match(/(?: (?:\d{1,2}|pro|max))+$/)?.[0] ?? "");
  }
  return null;
};

/** Another thing named with «new»: «بكام الكاوتش الجديد», "how much is a new bike". */
const OTHER_NEW = /(?:بكام|بكم|سعر) (?:ال)?(\S{3,}) (?:ال)?جديده?(?= |$)|how much (?:is|for) (?:a )?new (\S{3,})/;

/** Compare, repair or buy, is it worth it, how much is a new X. null = not a question about a price. */
export function priceQuestion(message: string, earlier: readonly string[] = []): { item: string } | null {
  const t = plain(message);
  const here = goodsIn(t);
  const price = PRICE.test(t), fresh = NEW.test(t), buy = BUY.test(t), decide = DECIDE.test(t);
  const repairOrBuy = REPAIR.test(t) && (buy || fresh) && decide;
  const asks = repairOrBuy || (price && (here !== null || (fresh && HOW_MUCH.test(t)))) || (decide && fresh && (buy || here !== null)) ||
    (decide && buy && here !== null);
  if (!asks) return null;
  const other = t.match(OTHER_NEW);
  const item = here ?? (other && !/^(?:واحد|one$)/.test(other[1] ?? other[2]) ? other[1] ?? other[2] : null) ??
    [...earlier].reverse().map((e) => goodsIn(plain(e))).find((x) => x !== null) ?? null;
  return item ? { item } : null;
}

// The number has to follow the cue closely: «عندي امتحان الساعة ١٠» is a time.
const MONEY_CUE = /(?:معا[يك]|عندي|التصليح|تصليح|الصيانه|صيانه|سعر|هياخد|هيتكلف|يتكلف|تكلف|طالب|دفعت|مرتب|راتب|فاضل|ميزاني|بـ|have|price|cost|budget|salary|quote)\S{0,2}\s*(?:(?:حوالي|مبلغ|ب|is|of|about)\s+)?\d{2,}/i;

/** The clauses of the customer's own messages that carry an amount of money, oldest first. */
export function saidAmounts(said: readonly string[]): string[] {
  const clauses = said.flatMap((text) => String(text ?? "").split(/[\n.!؟?،؛]+(?!\d)|,(?!\d)| (?=و(?:انا|أنا) )/));
  const money = clauses.map((c) => c.trim()).filter((c) => {
    const n = normalizeDigits(c).replace(/(\d)[,٬](?=\d{3})/g, "$1").replace(/[أإآ]/g, "ا").replace(/ة/g, "ه");
    if (new RegExp(`\\d\\s*(?:الاف |الف )?${CURRENCY}|${CURRENCY}\\s*\\d`, "i").test(n)) return true;
    return MONEY_CUE.test(n);
  });
  return [...new Set(money.map((c) => c.slice(0, 80)))].slice(-6);
}

/** The result, or null when the lookup is slower than [ms] or fails. */
export function withinTime<T>(work: Promise<T | null>, ms: number): Promise<T | null> {
  return new Promise((resolve) => {
    const timer = setTimeout(() => resolve(null), ms);
    work.catch(() => null).then((value) => {
      clearTimeout(timer);
      resolve(value);
    });
  });
}

/** The customer's words of the last day from the stored turns; [fallback] when none were read. */
export function saidLastDay(
  turns: readonly { role: string; text: string; at?: string }[] | null,
  fallback: readonly string[],
  now = Date.now(),
): string[] {
  const day = (turns ?? []).filter((t) => t.role === "user" && (!t.at || now - Date.parse(t.at) <= 24 * 3600_000)).map((t) => t.text);
  return day.length ? day : [...fallback];
}

/**
 * The prompt block for a price question, "" for any other message. [lookup] answers with the text of webPriceReply, or null
 * when nothing trustworthy was found. [keep] lets a late search finish and fill the 7-day cache.
 */
export async function priceContext(input: {
  message: string;
  earlier: readonly string[];
  lookup: (item: string) => Promise<string | null>;
  ms?: number;
  keep?: (work: Promise<unknown>) => void;
}): Promise<string> {
  const question = priceQuestion(input.message, input.earlier);
  if (!question) return "";
  const work = Promise.resolve().then(() => input.lookup(question.item));
  input.keep?.(work.catch(() => null));
  const found = await withinTime(work, input.ms ?? PRICE_WAIT_MS);
  const said = saidAmounts([...input.earlier, input.message]);
  return "\n=== أسعار ومبالغ للسؤال ده (اتقرت قبل ردك) ===\n" +
    (said.length ? `مبالغ قالها العميل بنفسه: ${said.map((s) => `«${s}»`).join("، ")}. ابدأ إجابتك منها.\n` : "") +
    (found
      ? `سعر «${question.item}» من بحث النت (قول السعر بمصدره وتاريخه): ${found}\n`
      : `مفيش سعر موثوق لـ«${question.item}» دلوقتي: قول كده بصراحة واعرض تدوّر تاني أو يسأل محل، ومتقولش أي رقم لسعره.\n`) +
    "أي مبلغ مش مكتوب هنا ولا في بياناته ولا في نتيجة أداة ماتقولوش.\n=== نهاية القسم ===\n";
}

// A weekday written next to a date must be that date's weekday: the date is the data, the day name is what a model adds.
export const AR_DAYS = ["الأحد", "الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"];
const EN_DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
const AR_DAY = "ال(?:أحد|احد|حد|إثنين|اثنين|إتنين|اتنين|ثلاثاء|تلاتاء|تلات|أربعاء|اربعاء|أربع|اربع|خميس|جمعة|جمعه|سبت)(?![ء-ي])";
const AR_MONTHS = ["يناير", "فبراير", "مارس", "[أإا]بريل", "مايو", "يوني[وة]", "يولي[وة]", "[أا]غسطس", "سبتمبر", "[أا]كتوبر", "نوفمبر", "ديسمبر"];
const EN_MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const D = "(?:[0-9]|[٠-٩]){1,2}";
const Y = "(?:20|٢٠)(?:[0-9]|[٠-٩]){2}";
const DATE = `(?:${D}\\s*(?:من\\s+)?(?:شهر\\s+)?(?:${AR_MONTHS.join("|")})(?:\\s+${Y})?|${D}/${D}(?:/${Y})?|` +
  `${D}(?:st|nd|rd|th)?\\s+(?:of\\s+)?(?:${EN_MONTHS.join("|")})(?:,?\\s+${Y})?|(?:${EN_MONTHS.join("|")})\\s+${D}(?:st|nd|rd|th)?(?![0-9])(?:,?\\s+${Y})?)`;
const DAY = `(?:${AR_DAY}|${EN_DAYS.join("|")})`;
const GAP = "[\\s,،(*_\\-–]*(?:(?:الموافق|يوم|بتاريخ|the)\\s+)?[(*_]*";
const DAY_DATE = new RegExp(`(${DAY})(${GAP})(${DATE})`, "gi");
// After the date only with a bracket or a comma: «٢٨ ديسمبر الأحد الجاي» may name two things.
const DATE_DAY = new RegExp(`(${DATE})(\\s*[(،,]\\s*(?:يوم\\s+)?)(${DAY})`, "gi");

/** The calendar weekday (0 = Sunday) of a written date, the year nearest to [today] when none is written. */
function weekdayOf(date: string, today: string): number | null {
  const text = normalizeDigits(date);
  const slash = text.match(/^(\d{1,2})\/(\d{1,2})(?:\/(\d{4}))?/);
  const month = slash ? Number(slash[2]) - 1 : [AR_MONTHS, EN_MONTHS].map((names) =>
    names.findIndex((name) => new RegExp(name, "i").test(text))
  ).find((i) => i >= 0) ?? -1;
  const day = Number(slash ? slash[1] : text.match(/(?<!\d)\d{1,2}(?!\d)/)?.[0]);
  const written = Number(slash ? slash[3] : text.match(/20\d\d/)?.[0]);
  const now = Date.parse(`${today}T00:00:00Z`);
  if (Number.isNaN(now)) return null;
  const thisYear = new Date(now).getUTCFullYear();
  const dates = (written ? [written] : [thisYear - 1, thisYear, thisYear + 1])
    .map((year) => new Date(Date.UTC(year, month, day)))
    .filter((d) => d.getUTCMonth() === month && d.getUTCDate() === day)
    .sort((a, b) => Math.abs(a.getTime() - now) - Math.abs(b.getTime() - now));
  return dates[0]?.getUTCDay() ?? null;
}

export const dayIndex = (name: string): number => {
  const english = EN_DAYS.findIndex((d) => d.toLowerCase() === name.toLowerCase());
  if (english >= 0) return english;
  const n = plain(name).slice(2);
  return ["احد|حد", "اثنين|اتنين", "ثلاثاء|تلاتاء|تلات", "اربعاء|اربع", "خميس", "جمعه", "سبت"]
    .findIndex((names) => new RegExp(`^(?:${names})$`).test(n));
};

/** Replace a weekday that does not match the date beside it. [today] is the customer's date, YYYY-MM-DD. */
export function fixWeekdays(reply: string, today: string): string {
  const right = (name: string, date: string): string => {
    const actual = weekdayOf(date, today);
    if (actual === null || actual === dayIndex(name)) return name;
    return /^[a-z]/i.test(name) ? EN_DAYS[actual] : AR_DAYS[actual];
  };
  return reply
    .replace(DAY_DATE, (_, day: string, gap: string, date: string) => right(day, date) + gap + date)
    .replace(DATE_DAY, (_, date: string, gap: string, day: string) => date + gap + right(day, date));
}

const REL_DAY = "(?:بعد\\s+(?:بكرة|بكره|بكرا|باجر|باچر|باكر|غدا)|بكرة|بكره|بكرا|باجر|باچر|باكر|غدا|النهارده|النهاردة|اليوم|الليلة|الليله)";
const NAMED_DAY = "ال(?:أحد|احد|حد|إثنين|اثنين|إتنين|اتنين|ثلاثاء|تلاتاء|تلات|أربعاء|اربعاء|أربع|اربع|خميس|جمعة|جمعه|سبت)";
// «بكرة (يوم) الأحد» أو «(يوم) الأحد بكرة». «الأحد الجاي» و«بكرة أو الأحد» مش لازقين في بعض.
const BESIDE = new RegExp(
  `(?<![ء-ي])(?<!(?:طول|كل|نفس)\\s+)([وفل]?)(?:(${REL_DAY})(\\s+(?:يوم\\s+)?)(${NAMED_DAY})(?![ء-ي])(?!\\s+(?:الجاي|الجاية|الجايه|القادم|اللي))` +
    `|((?:يوم\\s+)?)(${NAMED_DAY})(\\s+)(${REL_DAY})(?![ء-ي]))`,
  "g",
);

/** The weekday beside «النهارده/بكرة» must be the account's (27/12: «بكرة الأحد» on a Sunday). Quoted words stay. */
export function fixRelativeDay(reply: string, today: string): string {
  const right = (rel: string, name: string, yom: boolean): string => {
    // «الحد» is also «the limit» and «الاتنين» «both»: days only after «يوم».
    if (!yom && /^ال(حد|اتنين|إتنين)$/.test(name)) return name;
    const offset = rel.startsWith("بعد") ? 2 : /^(بكر|با[جچك]ر|غدا)/.test(rel) ? 1 : 0;
    const actual = (new Date(`${today}T12:00:00Z`).getUTCDay() + offset) % 7;
    return actual === dayIndex(name) ? name : AR_DAYS[actual];
  };
  return reply.split(/(«[^»]*»|"[^"]*"|“[^”]*”)/).map((part, i) =>
    i % 2 ? part : part.replace(BESIDE, (_, p: string, rel?: string, gap?: string, day?: string, yom?: string, day2?: string, gap2?: string, rel2?: string) =>
      rel ? p + rel + gap + right(rel, day!, gap!.includes("يوم")) : p + yom + right(rel2!, day2!, !!yom) + gap2 + rel2)
  ).join("");
}

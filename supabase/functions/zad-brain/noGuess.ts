// plan 3.4: a price or a weekday the customer reads must come from somewhere. Read before the model, so a weak model needs no tool.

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

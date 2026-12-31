// «معايا ٢٤٠٠ جنيه لحد ما أقبض» في نص الكلام ⇒ كارت واحد يسجّلها. قواعد من غير موديل؛ مفيش كتابة غير بالضغطة
// (reconcile_cash_balance من agent_confirm).
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { inDialect } from "../_shared/gulfWording.ts";
import type { DialectCode } from "../_shared/dialect.ts";
import { normalizeDigits } from "./fastPath.ts";

export interface StatedCash {
  amount: number;
  /** «فاضل / باقي»: what is left after whatever was paid. */
  remaining: boolean;
  english: boolean;
}

const normalize = (text: string) =>
  normalizeDigits(text ?? "").replace(/[\u064B-\u065F\u0670\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي")
    .replace(/ة/g, "ه").replace(/(\d)[,٬](?=\d{3})/g, "$1").replace(/(^|\s)لو سمحت/g, "$1").toLowerCase();

const WITH = "(?:معايا|معاي|معي|وياي|معانا|معنا|ويانا)";
/** Where the pocket is, between the holder and the number or after it. «بالحساب» is not one. */
const PLACE = "(?:(?:في|ف) (?:المحفظه|البوك|الدرج|الجيب|جيبي|ايدي|بوكي)|بالمحفظه|بالبوك|بالجيب|بالدرج|بجيبي|بايدي|ببوكي)";
// «الف وميتين», «الفين وسبع ميه»: arabicAmount.ts reads digits, not these. A lone «ميه» is water, so it only follows «و».
const HUNDREDS = "(?:تلت|ثلاث|ربع|اربع|خمس|ست|سبع|تمن|ثمان|تسع) ?ميه";
const IN_WORDS = `(?:الفين|الف|ميتين|${HUNDREDS})(?: و ?(?:ميتين|${HUNDREDS}|ميه))*`;
const HAVE = new RegExp(
  `(^|\\s)[وف]?((?:(?:فاضل|باقي|متبقي|فضل|اتبقي|بقي|صفي|تم) )?${WITH}|عندي|عندنا|فاضلي|باقيلي|اللي ${PLACE})\\s+` +
    `(?:(?:بس|دلوقتي|الحين|الحينه|هلا|الان|كاش|حوالي|تقريبا|مبلغ|فلوس|ميزانيه|كله|كلها|طلعوا|طلع|${PLACE})\\s+)*` +
    `([0-9]+(?:\\.[0-9]+)?(?![0-9])|${IN_WORDS}(?![\\u0621-\\u064a]))`,
);
const WORTH: Record<string, number> = { تلت: 3, ثلاث: 3, ربع: 4, اربع: 4, خمس: 5, ست: 6, سبع: 7, تمن: 8, ثمان: 8, تسع: 9 };
const amountOf = (s: string) =>
  /^[0-9]/.test(s) ? Number(s) : s.replace(/ ميه/g, "ميه").split(/ و ?/).reduce((sum, w) =>
    sum + (w === "الفين" ? 2000 : w === "الف" ? 1000 : w === "ميتين" ? 200 : 100 * (WORTH[w.replace("ميه", "")] ?? 1)), 0);
const THOUSAND = /^\s*(الاف|الف|k)(?=\s|$)/;
const CURRENCY = /^\s*(جنيها?|جنيهات|ج\.?م?|ريالات|ريال|درهم|دينار|ليره|egp|sar|aed|l\.?e)(?=\s|$)/;
const MONEY_WORD = /^\s*(كاش|فلوس|نقدي|نقدا|cash)(?=\s|$)/;
const FILLER = new RegExp(`^\\s*(بس|دلوقتي|الحين|الحينه|هلا|الان|بالظبط|بالضبط|تقريبا|${PLACE})(?=\\s|$)`);
const MAY_FOLLOW = /^\s*($|(لحد|لغايه|لين|حتي|لاخر|لاول|علي|الي|قبل|من غير|يا|النهارده|انهارده|تاني|خلاص|طول|مش)(?=\s|$)|[وف]\S)/;
// «الف ونص»، «500 وميتين»: the number is not complete.
const MORE_NUMBER = /^\s*و\s*([0-9]|نص|ربع|تلت|\S*ميه|ميتين|(خمس|عشر|تلات|ثلاث|اربع|ست|سبع|تمان|ثمان|تسع)ين)/;

/** Condition, wish or future anywhere before the word; reported speech or past just before it. */
const IF_OR_WISH = /(^|\s)[وف]?(لو|اذا|افرض|ياريت\S*|يا ريت|نفسي|لما|يبقي|تبقي|يكون|هيبقي|حيبقي|هيكون)(\s|$)/;
const NOT_NOW = /(^|\s)[وف]?(مش|ما|مفيش|كان|كنت|قال|قالت|بيقول|بتقول|قلتله|قلتلها|قلتلهم)(\s+\S+)?\s*$/;
const OTHERS = /(فلوس|امانه)\s+(ال)?(اخويا|اختي|ماما|بابا|امي|ابويا|مراتي|جوزي|ابني|بنتي|صاحبي|صاحبتي|الشغل|الناس)/;
const BANK = /(بنك|الحساب|حسابي|فيزا|كارت|بطاقه|الكتروني|محفظه (اتصالات|اورنج|وي(?=\s|$))|فودافون|انستا|توفير|شهاده|شهادات|bank|account|card)/;
const GOAL = /(^|\s)[وف]?(هدف|احوش|محوش\S*|اوفر|الجمعيه|جمعيه)(\s|$)/;
/** Right after the amount: a debt, a price, or whose it really is. */
const NOT_POCKET = /^\s*(دين|سلف\S*|امانه|فاتوره|قسط|ايجار|عربون|بتاع\S*|من فلوس|فلوس (اخويا|اختي|ماما|بابا|الشغل)|ل(اخويا|اختي|ماما|بابا|صاحبي))(\s|$)/;
const ASKS = /(^|\s)[وف]?(كام|كم|ينفع|اعمل|ايه|ازاي|هل|تكفي|يكفي|كفايه)(\s|$)/;

const ENGLISH = /\bi(?: have|'ve got| have got| only have| just have)(?: only| just| about)?\s+(?:egp|sar|usd|aed|\$)?\s*([0-9]+(?:\.[0-9]+)?)\s*(?:egp|sar|usd|aed|pounds?|riyals?|dollars?)?\s*(?:cash )?(left|in cash|on me|in my pocket)\b/;

// The tail as cashLeft.ts says it, also after inDialect («كم باقي معك»).
const ASKED_LEFT = /(كام|كم) (فاضل|باقي) (معاك|معك) كاش/;
const BARE = /^\s*(?:(?:فاضل|باقي|معايا|معي)\s+)?(?:بس\s+)?([0-9]+(?:\.[0-9]+)?)\s*(?:جنيه|ج|ريال|درهم|كاش|بس|\s)*[.!]?\s*$/;

/** The cash the speaker says they have now, or null. [previousReply] lets a bare number answer «كام فاضل معاك كاش؟». */
export function statedCash(message: string, previousReply = ""): StatedCash | null {
  const whole = normalize(message);
  const bare = ASKED_LEFT.test(normalize(previousReply)) ? whole.match(BARE) : null;
  if (bare) return { amount: Number(bare[1]), remaining: true, english: false };

  for (const clause of whole.split(/(?<=[!?؟\n،]|[.,](?![0-9]))/)) {
    if (/[?؟]/.test(clause)) continue;
    const text = clause.replace(/[.!,،\n]+\s*$/, "").trim();
    const en = text.match(ENGLISH);
    if (en && !/\b(if|wish|when|bank|account)\b/.test(text) && Number(en[1]) > 0) {
      return { amount: Number(en[1]), remaining: en[2] === "left", english: true };
    }
    const hit = text.match(HAVE);
    if (!hit) continue;
    const before = text.slice(0, hit.index! + hit[1].length);
    let after = text.slice(hit.index! + hit[0].length);
    let amount = amountOf(hit[3]);
    let money = false;
    const take = (re: RegExp) => {
      const m = after.match(re);
      if (m) after = after.slice(m[0].length);
      return !!m;
    };
    if (take(THOUSAND)) amount *= 1000;
    while (take(CURRENCY) || take(MONEY_WORD)) money = true;
    while (take(FILLER));
    while (take(CURRENCY) || take(MONEY_WORD)) money = true;
    money ||= /كاش|فلوس|مبلغ/.test(hit[0]);
    if (IF_OR_WISH.test(before) || NOT_NOW.test(before) || OTHERS.test(before) || BANK.test(before) || GOAL.test(before)) continue;
    // «… عايزين خالو طارق … يروح البنك»: from «we want» on it is the family's errands, not where this money is.
    const own = after.split(/ (?:عايزين|عاوزين) /)[0];
    if (NOT_POCKET.test(after) || MORE_NUMBER.test(after) || BANK.test(own) || GOAL.test(own) || OTHERS.test(own)) continue;
    if (ASKS.test(before) || /^\s*(تكفي|يكفي|ينفع)/.test(after)) continue;
    // Without «جنيه» or «كاش» a number may count anything: «عندي ٥٠ سنه»، «معايا ٣ تذاكر».
    if (!money && (/^عند/.test(hit[2]) || amount < 50 || !MAY_FOLLOW.test(after))) continue;
    if (money && /^\s*(سنه|كيلو|قرص|حبه)/.test(after)) continue;
    if (amount > 0) return { amount, remaining: /فاضل|باقي|بقي|فضل|صفي|^تم /.test(hit[2]), english: false };
  }
  return null;
}

const SUMMARY = {
  ar: (n: number) => `أسجّل إن معاك ${n} كاش دلوقتي؟`,
  en: (n: number) => `Record that you have ${n} in cash now?`,
  tr: (n: number) => `Şu an ${n} nakitin olduğunu kaydedeyim mi?`,
};

const MOVED_MONEY = /transaction|cash|income|subscription_paid|bundle/;

/** The one card for a stated amount that the books do not show, or null. Never written without the press. */
export async function statedCashCard(sb: SupabaseClient, userId: string, message: string, turn: {
  previousReply: string;
  cards: number;
  /** Tools this turn ran or read. */
  tools: readonly string[];
  language?: string | null;
  dialect: () => Promise<DialectCode>;
}): Promise<{ tool: "reconcile_cash_balance"; input: { reported_amount: number }; summary: string } | null> {
  if (turn.cards > 0 || turn.tools.includes("plan_family_day")) return null;
  const said = statedCash(message, turn.previousReply);
  // Money moved in this same turn: «معايا ٥٠٠ ودفعت ١٠٠» may mean the pocket before the payment.
  if (!said || (!said.remaining && turn.tools.some((t) => MOVED_MONEY.test(t)))) return null;
  const { data, error } = await sb.rpc("zad_cash_balance", { p_user: userId });
  if (error || data === null || !Number.isFinite(Number(data))) return null;
  if (Math.abs(said.amount - Number(data)) <= Math.max(5, said.amount * 0.01)) return null;
  const lang = turn.language === "en" || turn.language === "tr" ? turn.language : said.english ? "en" : "ar";
  const summary = lang === "ar" ? inDialect(SUMMARY.ar(said.amount), await turn.dialect()) : SUMMARY[lang](said.amount);
  // The saved turns already hold «مستني تأكيد: …»: the same amount is offered once a day.
  const asked = await sb.from("zad_chat_turns").select("id").eq("user_id", userId).eq("role", "assistant")
    .gte("created_at", new Date(Date.now() - 86_400_000).toISOString()).ilike("text", `%${summary}%`).limit(1);
  if (asked.error || asked.data?.length) return null;
  return { tool: "reconcile_cash_balance", input: { reported_amount: said.amount }, summary };
}

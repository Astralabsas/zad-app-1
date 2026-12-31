// What was done of what was asked, from people's own words: «شريت التمر والحلا ودفعت ٣٦٠ ريال، بس الخياط كان مقفل» leaves the
// clothes open, and «أنا استلمت الثياب الصبح» from somebody nobody asked closes them. Pure, and nothing is stored but what was said:
// the plan is read out of it every time, so it can't go stale. A yes is not a thing done.

import type { AskRow } from "./execAgentAsk.ts";
import { VERB } from "./familyOrders.ts";
import { about, agree, GENERIC_HEAD, has, is, medical, plain, PRIVATE, rawOf, SMALL, type Token, tokens, verdictOf, WHEN } from "./familyQuestion.ts";
export { medical };
import { normalizeDigits } from "./fastPath.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

/** One thing somebody said about a matter after it was asked. RLS: the asker and the asked read it, so only what may be passed on. */
export interface WorkNote {
  by: string;
  name: string;
  at: string;
  /** Their own words for what is done. */
  did?: string;
  /** Places in partsOf(question) that it closes, and those they can't do (never why). */
  parts?: number[];
  cant?: number[];
  paid?: number;
  /** A thing in the way, never a person's reason. */
  open?: string;
  next?: string;
  /** Parts somebody else took over; [all] = every part of that question. */
  handed?: { parts: number[]; all: boolean; of?: string[] };
}

// ── one message ──────────────────────────────────────────────────────────────────────────────────────────────────────
export interface Said {
  kind: "did" | "not" | "next";
  /** Its place in the message: neighbours are one thought. */
  i: number;
  raw: string;
  text: string;
  words: string[];
  paid: number;
  /** «مريت الخياط»: they were there, which is not the thing itself. */
  went: boolean;
  blocked: boolean;
}

const WENT = "رح|روح|مر[يه]|عد[يه]|نزل|طلع|خرج|رجع|وصل";
const PAST = "جب|جيب|يب|شر[يه]|اشتر[يه]|خدي?|اخدي?|خذي?|اخذي?|استلم|سلم|ود[يه]|كلم|اتصل|دق[يه]|دفع|سدد|حاسب|حول|خلص|انه[يه]|جدد|عمل|سو[يه]|حجز|طلب|صلح|ركب|غير|شحن|طبع|بع|رسل|ارسل|دز[يه]|طرش|جهز|رتب|" +
  `نضف|نظف|غسل|طبخ|سخن|فتح|قفل|شغل|راجع|لغ[يه]|نقل|بدل|حط[يه]|شل|رم[يه]|عب[يه]|مل[يه]|قابل|حضر|صور|قدم|فحص|كشف|لحق|زر|دبر|شيك|${WENT}`;
const I = "(?:ت|نا)", IT = "(?:ها|هم|ه|لك|لكم|لها|له|لهم|هالك|هولك|هالكم)?";
/** «جبت», «دفعنا», «شريتها»: the speaker did it («دفعت» may be her, and that is as good). */
const I_DID = new RegExp(`^[وف]?(?:${PAST})${I}${IT}$`), I_WENT = new RegExp(`^[وف]?(?:${WENT})${I}${IT}$`);
/** «أنا دافع الفاتورة أمس»: done only with a past day, because «أنا شاري الدوا بكرة» is still to come. */
const PART_DID = new RegExp(`^[وف]?(?:دافع|مسدد|شاري|مشتري|جايب|يايب)(?:ه|ين)?${IT}$`);
const SELF_DID = is("انا|احنا|اني|تراي|تراني|ترا"), PAST_DAY = has("امس|امبارح|البارح|البارحه|من يوم (?:ال)?(?:سبت|احد|حد|اتنين|اثنين|تلات|تلاتا|ثلاثا|اربع|اربعا|خميس|جمعه)|من (?:امس|امبارح|بدري|قبل|الصبح|الظهر|الضهر|اسبوع)");
/** «ميعاد الكشف اتغير» is a visit that moved; «اللمبة اتغيرت» is a job done. */
const MOVED = /(?:^| )\S{0,2}(?:موعد|ميعاد|كشف|مراجعه|متابعه|جلسه|تحليل)\S*(?: \S+){0,4} (?:اتغير|اتغيرت|تغير|تغيرت)(?= |$)/;
/** «الفني جا ونظف», «تيتة خلصت», «الدوا وصل», «اتصلح». */
const IT_DID = is("[وف]?(?:خلص|خلصت|خلصوا|وصل|وصلت|وصلوا|جا|جه|جت|اجا|نظف|نضف|صلح|ركب|شيك|كشف|جاب|جابت|جابوا|استلم|استلموا|سلم|دفع|دفعوا|خذ|خد|اخد|اخذ|تم|تمت|ات(?:صلح|دفع|عمل|جاب|سلم|غسل|طبخ|نضف|نظف|ركب|فحص|جدد|حجز|اشتر)\\S{0,2}|انتهي|انتهت|انحل|انحلت)");
const NEGATED = new RegExp(`^[وف]?ما?(?:${PAST}|نسي|لقي|قدر|عرف)${I}(?:ها|هم|هو|و|ه)?ش$`), NOT = is("[وف]?(?:ما|مش|مو|مب|موب|لسه|لسا|للحين|لحين|بعدني|بعدنا)");
const FORGOT = has("[وف]?(?:ما ?)?نسي(?:ت|نا)(?:ها|ه|هم)?");
const IN_THE_WAY = has("[وف]?(?:مالقيت|مالقيتها|مالقيته|مقفل|مقفله|مقفول|قافل|قافله|مسكر|مسكره|مصكر|مصكره|ناقص|ناقصه|خلصان|خلصانه|اتاجل|تاجل|اتاجلت|اتنقل|اتنقلت|اتلغي|اتلغت|مفيش|مافي|ماكو|(?:مش|مو|مب|موب) (?:موجود|موجوده|متوفر|متوفره)|" +
  `(?:لسه|لسا) (?:يبي|تبي|باقي|محتاج\\S*)|(?:يبي|تبي) لها|(?:باقي|فاضل) [انيت](?:${PAST})\\S{0,3})`);
const COMING = is("[وف]?(?:جاي|جايه|جايين|راجع|راجعه|طالع|طالعه|رايح|رايحه|نازل|نازله|[هحب]?[يتن]?(?:جي|يجي|وصل|رجع|كمل|خلص|عبي|ركب|سلم)\\S{0,3}|[هح]\\S{3,}|ب[اترن]\\S{2,}|بي\\S{2,})");
const BUT = is("[وف]?(?:بس|لكن|لاكن)"), THEN = is("و(?:الحين|الحينه|دلوقتي|دلوقت|بعدين|بعدها)"), BECAUSE = is("[وف]?(?:عشان|علشان|عشاني|لان\\S*|اصل|اصلي|بسبب)");
const SAID = is("[وف]?(?:قال|قالي|قالوا|قالت|قالتلي|قالولي)");
const FORGOT_TELL = /^[وف]?نسي(?:ت|نا)\s+(?:اقول|اقولك|اقولكم|اقولج|اخبر|اخبرك|اخبركم|ابلغ|ابلغك|ابلغكم|اعلم|اعلمك|اعلمكم|اعرفك|اعرفكم)(?:\s+(?:لك|لكم|لج))?(?:\s+ان(?:ي|نا)?)?(?=\s|$)/;
const TOOK_CASH = /^[وف]?سحب(?:ت|نا)(?:ها|هم|ه)?$/;
const PAID_ACTION = /^[وف]?(?:دفع|سدد|حاسب|شر[يه]|اشتر[يه]|جب|جيب|يب)(?:ت|نا)(?:ها|هم|ه)?$/;
const NOT_A_REPORT = is("[وف]?(?:لو|اذا|لما|ياريت|يمكن|ممكن|كنت|كان)");
// Where a person starts talking about themself: cut there, so a reason never travels.
const OWN = is("[وف]انا|[وف]?(?:عندي|ورايا|تعبان\\S*|مشغول\\S*|مضطر\\S*|مشوار\\S*)");
const LEAD_IN = is("قال|قالي|قالوا|قالت|طلع|طلعت|تمام|خلاص|ابشر|ابشري|انا|احنا|ماشي|حاضر|اوكي|اوك|طيب|طب|الحمد|الحمدلله|لله|انشالله|ان|شا|الله|يمه|يبه|يما|ايوه|اه|زين|والله|توي|توني|تونا|تراي|تراني|ترا|لحظه|علي|فكره");
const ADDR_TITLE = is("ام|ابو|بو|عمو|خالو|عم|خال|تيته|تيتا|خالتي|خالتو|عمتي|عمتو|عمي|خالي|اخوي|اختي|ابله|استاذ|استاذه|حاج|حاجه|الحاج|الحاجه|دكتور|دكتوره|ست|شيخ|شيخه");
const NUMBER = "(\\d[\\d,]*(?:\\.\\d+)?)", CURRENCY = "(?:جنيه|ج|ريال|درهم|دينار|د ?ك)";
const PAID = new RegExp(`(?:${NUMBER} ?${CURRENCY}(?= |$)|(?:^| )[وف]?(?:دفعت|دفعنا|دفع|سددت|سددنا|حاسبت|حاسبنا|دافع|مسدد|كلفت|كلفني|كلفتني) (?:له |لهم )?${NUMBER}(?= |$))`, "g");
/** Not paid: what is in hand, what was, what will be. */
const NOT_PAID = /(?:^| )(?:من|من ال|معايا|معاي|معانا|معنا|باقي|فاضل|ناقص|محتاج|محتاجه|عايز|عايزه|عاوز|هدفع|هيكلف|هتكلف|بيكلف|سعره|بكام)(?: \S+)? ?$/;

function paidIn(text: string): number {
  const p = plain(normalizeDigits(text).replace(/(\d)[,٬](?=\d{3})/g, "$1")).replace(/(^| )(ال|ب)(?=\d)/g, "$1$2 ");
  let sum = 0;
  for (const m of p.matchAll(PAID)) if (!NOT_PAID.test(p.slice(0, m.index))) sum += Number((m[1] ?? m[2]).replace(/,/g, ""));
  return sum;
}

const didWord = (w: string) => I_DID.test(w) || IT_DID.test(w);
const isThing = (w: string) => !didWord(w) && !PART_DID.test(w) && !is(`[وفب]?${CURRENCY}`).test(w);
const trim = (s: string) => s.replace(/[\s،,.؛!]+$/, "");
/** A message in its pieces, each a thing done, a thing not done, or what comes next. [] = it reports nothing. */
export function workSaid(said: string): Said[] {
  if (/[؟?]/.test(said) || said.length > 500) return [];
  const pieces: Token[][] = [[]], t = tokens(said).filter((x) => x.word);
  for (const [i, x] of t.entries()) {
    const last = pieces.at(-1)!, before = last.at(-1), next = t[i + 1]?.word ?? "", w = x.word;
    const hasPredicate = last.some((y) => didWord(y.word) || PART_DID.test(y.word) || NEGATED.test(y.word) || NOT.test(y.word) || COMING.test(y.word) || IN_THE_WAY.test(y.word) || FORGOT.test(y.word));
    const opens = BUT.test(w) || THEN.test(w) || BECAUSE.test(w) || (SAID.test(w) && !BUT.test(before?.word ?? "")) ||
      (/^[وف]/.test(w) && w.length > 1 && (didWord(w) || NEGATED.test(w) || COMING.test(w) || NOT.test(w) || IN_THE_WAY.test(w) || FORGOT.test(w) || (hasPredicate && is("لسه|لسا").test(next)))) ||
      (last.some((y) => didWord(y.word) || PART_DID.test(y.word)) && ((NOT.test(w) && didWord(next)) || NEGATED.test(w)));
    if (before && (/[،,.؛!\n]$/.test(before.raw) || opens) && !(last.length === 1 && BUT.test(before.word))) pieces.push([x]);
    else last.push(x);
  }
  const tookCash: Array<{ i: number; amount: number }> = [];
  const out = pieces.flatMap((c, i): Said[] => {
    if (BECAUSE.test(c[0]?.word ?? "")) return []; // why it was not done stays with them
    const leadMatch = FORGOT_TELL.exec(c.map((x) => x.word).join(" "));
    if (leadMatch) {
      c = c.slice(leadMatch[0].trim().split(/\s+/).length);
      if (!c.length) return []; // «ونسيت اعلمكم» alone reports nothing
    }
    const quoted = c.some((x, j) => j < 2 && SAID.test(x.word)); // «قال …» is somebody else's words
    let droppedSelf = false;
    while (
      c.length > 1 && (
        BUT.test(c[0].word) || LEAD_IN.test(c[0].word) || c[0].word === "يا" ||
        (is("لسه|لسا").test(c[0].word) && didWord(c[1].word))
      )
    ) {
      if (SELF_DID.test(c[0].word)) droppedSelf = true;
      c.splice(0, c[0].word === "يا" ? (c.length > 3 && ADDR_TITLE.test(c[1].word) ? 3 : 2) : 1);
    }
    if (NOT_A_REPORT.test(c[0]?.word ?? "")) return [];
    const own = c.findIndex((x, j) => j > 0 && OWN.test(x.word));
    if (own > 0) c = c.slice(0, own);
    const w = c.map((x) => x.word), joined = w.join(" ");
    const negBefore = (j: number) => NOT.test(w[j - 1] ?? "") || (is("بعد|قد|عاد|للحين|لحين|لسه").test(w[j - 1] ?? "") && NOT.test(w[j - 2] ?? ""));
    const selfBefore = (j: number) => PAST_DAY.test(joined) && (droppedSelf || w.slice(0, j).some((y) => SELF_DID.test(y)));
    const at = w.findIndex((x, j) => (didWord(x) || (PART_DID.test(x) && selfBefore(j))) && !negBefore(j));
    const blocked = IN_THE_WAY.test(joined) || MOVED.test(joined), mine = w.slice(0, Math.max(at, 0)).findLastIndex((x) => is("انا|احنا|اني").test(x)) + 1;
    // «رحلتي اتقدمت … ما بروم اروح» is not done, whatever else it holds.
    const no = blocked || CANNOT.test(w.slice(mine).join(" ")) || FORGOT.test(joined) || w.some((x) => NEGATED.test(x));
    const plannedLater = at < 0 && !no && w.some((x) => COMING.test(x)) && AT_A_TIME(joined);
    const kind = no ? "not" : at >= 0 ? "did" : plannedLater ? "next" : (at < 0 && w.some((x, j) => NOT.test(x) && j + 1 < w.length)) ? "not" : w.some((x) => COMING.test(x)) ? "next" : null;
    if (!kind || (quoted && !blocked && !(kind === "next" && AT_A_TIME(joined)))) {
      const cashAmt = !quoted && !no && w.some((x, j) => TOOK_CASH.test(x) && !negBefore(j)) ? paidIn(rawOf(c)) : 0;
      if (cashAmt > 0) tookCash.push({ i, amount: cashAmt });
      return [];
    }
    // «توني اتذكرت اقول لكم انا شريت …»: from what they did on. «تيتة خلصت» keeps who.
    const from = kind === "did" ? mine : 0;
    const rest = w[from]?.slice(1) ?? "";
    let text = trim(rawOf(c.slice(from)));
    if (/^[وف]/.test(w[from] ?? "") && (didWord(rest) || NEGATED.test(rest) || COMING.test(rest))) text = text.replace(/^[وف]/, "");
    const paid = kind === "did" ? paidIn(rawOf(c)) : 0, words = about(text).filter(isThing);
    if (!words.length && !paid && kind !== "next") return [];
    const went = kind === "did" && !w.some((x) => PART_DID.test(x)) && w.every((x) => !didWord(x) || I_WENT.test(x));
    return [{ kind, i, raw: trim(rawOf(c)), text, words, paid, went, blocked: blocked && !FORGOT.test(joined) }];
  });
  if (tookCash.length === 1 && !out.some((s) => s.kind === "did" && s.paid > 0)) {
    const payIdx = out.findIndex((s) => s.kind === "did" && tokens(s.text).some((x) => PAID_ACTION.test(x.word)));
    if (payIdx >= 0) out[payIdx] = { ...out[payIdx], paid: tookCash[0].amount };
  }
  return out;
}

/** «خلصتهم», «تم»: all of it, with no word of what. */
const ALL_DONE = /^(?:(?:تمام|خلاص|الحمد لله|الحمدلله|ايوه|اه|انا|ابشر|ابشري|يا \S+) )*(?:تم|تمت|اتعمل|اتعملت|(?:خلص|عمل|سوي|جب|شري|اشتري)(?:ت|نا)(?:ها|هم|ه|هالك|هولك)|خلصت|خلصنا)(?: (?:خلاص|كله|كلها|كلهم|كل حاجه|كل شي|الحمد لله|الحمدلله|والحمد لله|بدري|من بدري))*$/;
/** «دفعته», «سددتها»: closes a single open payment ask. */
const PAID_IT = /^(?:(?:تمام|خلاص|الحمد لله|الحمدلله|ايوه|اه|انا|ابشر|ابشري|يا \S+) )*(?:دفع|سدد|حاسب)(?:ت|نا)(?:ها|هم|ه)(?: (?:خلاص|الحمد لله|الحمدلله|والحمد لله|بدري|من بدري))*$/;
const PAY_NOUN = /^(?:ال)?(?:فاتوره|قسط|ايجار|اشتراك)$/;
const isPaymentPart = (p: Part): boolean =>
  p.verbs.some((v) => /^(?:دفع|سدد)$/.test(v)) || p.things.some((w) => PAY_NOUN.test(w));

/** «دفعته» alone: what it is about depends on what Zad said last. */
export const saysPaidIt = (said: string): boolean => PAID_IT.test(plain(said));
/** Cheap, before any read of the database. */
export const mayReport = (said: string): boolean => ALL_DONE.test(plain(said)) || PAID_IT.test(plain(said)) || workSaid(said).some((s) => s.kind === "did");
const NON_TIME_PREP = is("من|ل|الي|لحد|لغايه");
const SPENT_TIME = is("امس|امبارح|النهارده|اليوم|البارح|البارحه");
const SPENT_DROP = is(`[وب]?${CURRENCY}|ب|كلها|كله|كلهم|اونلاين|كاش|احتياط|تراي|تراني|ترا|توي|توني|تونا|بنفسي|بدري|الحين|الحينه|دلوقتي|دلوقت|هسه|هلا`);
/** «فني التكييف وبدل القطعة»: the money is named by what came before the further work. */
const MORE_WORK = is("وبدل");
/** «شريت التمر والحلا ودفعت ٣٦٠ ريال» was spent on «التمر والحلا». */
export function spentOn(said: string): string {
  const isTimeWord = (w: string) => (WHEN.test(w) && !NON_TIME_PREP.test(w)) || SPENT_TIME.test(w);
  const drop = (list: readonly Token[], i: number) => {
    const w = list[i].word, next = list[i + 1]?.word ?? "";
    return didWord(w) || PART_DID.test(w) || /^\S?\d/.test(w) || isTimeWord(w) ||
      (w === "من" && (isTimeWord(next) || is("بدري|قبل").test(next))) ||
      SPENT_DROP.test(w);
  };
  return workSaid(said).filter((s) => s.kind === "did" && !s.went && s.words.length)
    .map((s) => {
      const t = tokens(s.text).filter((x) => x.word);
      const kept = t.filter((_, i) => !drop(t, i)), more = kept.findIndex((x, i) => i > 0 && MORE_WORK.test(x.word));
      return trim(rawOf(more > 0 ? kept.slice(0, more) : kept));
    }).filter(Boolean).join("، ").slice(0, 60);
}
/** Never put off: the asker is told now that nobody has it. (Moved to familyQuestion.ts to avoid circular imports.) */

// ── one matter ───────────────────────────────────────────────────────────────────────────────────────────────────────
export interface Part {
  text: string;
  /** What it is about, and who at home it is for. */
  things: string[];
  who: string[];
  verbs: string[];
  /** «تروح المدرسة»: being there is all of it. */
  goes: boolean;
}
const GOES = is("روح|مر|عدي|نزل|طلع|خرج|رجع|وصل|جي|يجي"), TAKES = is("ودي|وصل|اخد|اخذ");
const HERS = /^[وف]?ت\p{L}{2,}(?:ي|ين)(?:ها|هم|ه)?$/u;
const IMP_TAIL = "(?:ها|هم|ه|لي|لنا|له|لها|لهم|لك|لكم|ني|نا)?";
const IMP = new RegExp(`^(و?)(?:(هات|جيب|ييب)(?:ي|وا|و)?|(وصل)(ي?)|(ودي)|(خد|خذ)ي|(اشتري))(${IMP_TAIL})$`);
/** Words whose first «و» is the verb itself («وصّل», «ودّي»), never the conjunction «and». */
const W_ROOT = new RegExp(`^و(?:صل(?:ي|ت|وا)?|دي(?:ت)?)${IMP_TAIL}$`);
const PRAYER = is("(?:ال|لل)?(?:فجر|ظهر|ضهر|عصر|مغرب|عشا|تراويح|جمعه|ضحي|وتر|عيد|جنازه|نوافل|استخاره|ركعه|ركعتين|جماعه|حاضر)|علي|بالمسجد|بالبيت|بالجامع|في|ف|لله|ربنا");
const POCKET_PRE = is("في|ف|من|علي|ب|مع|عند|داخل|جوه|جوا|ده|دا|هذا");
const POCKET_NEXT = is("فاضي|فاضيه|مليان|مليانه|مقطوع|مقطوعه|مخروم|مخرومه|مفتوح|مفتوحه|مقفول|مقفوله|صغير|كبير|ضيق|واسع|ناشف|خالي|صفر|فيه|فيها|مفيهوش|مافيه|مفيش|ماكو|اتقطع|اتخرم|ضاع|وقع|طاح|البنطلون|الجاكيت|القميص|العبايه|الثوب|الشنطه");
const WISH_NEXT = is("لو|ان|اني|بس|والله|في|ف|[ان](?:نام|رتاح|روح|شوف|طلع|سافر|قعد|جلس|جي|يي|كل|شرب|شتري|قول|عرف|كلم|سوي|عمل|خذ|خد|جيب|صلي|تكلم|ستريح|لعب|لبس|ذاكر|درس|خلص|مشي|رجع|نزل|خرج|دخل|حجز|دفع|زور|قابل|سوق|سمع|قرا|كتب|جرب|حضر|بدا|فهم|سال|خلي|تغدي|تعشي|فطر|نبسط|تمشي|سهر|ستني|نتظر|كون|بقي|صير|قدر)");
const CHEEK_NEXT = /^(?:(?:بي|ي)(?:وجع|عور|حرق|الم|حك|اكل|شوك|نغز|لسع|شد)ني|(?:بي|ي)(?:نزف|ورم)|ات(?:ورم|خبط)|انجرح|وجعني|عورني|تعبني|وارم|وارمه|مورم|محمر|احمر|واجعني|موجوع|ملتهب|منفوخ|سخن|حار|مجروح|مقشر|ازرق)$/u;
const BUY_PRE = is("انا|احنا|ودي|عايز|عايزه|عاوز|عاوزه|ابي|ابغي|بدي|نفسي|محتاج|محتاجه|بروح|هروح|حروح|اروح|رايح|رايحه|رح|راح|باقي|لازم|عشان|علشان|ما|مش|مو|مب|لا|ممكن|ينفع|حاب|حابب|حابه");
const DEST = /^(?:ل\p{L}{2,}|الي|عند|علي|ع|(?:ال)?(?:بيت|شغل|دوام|مدرسه|جامعه|حضانه|دكتور|دكتوره|عياده|مستشفي|مستوصف|معمل|اشعه|صيدليه|مطار|محطه|بنك|محل|سوق|مول|نادي|مكتب|خياط|ورشه|سكن|فندق|جمعيه|مركز|كليه|تمرين|درس))$/u;
const ORDER_PRE = is("لو|ولو|فاضي|فاضيه|ممكن|ياريت|سمحت|سمحتي|فضلك|بسرعه|ضروري|حالا|الحين|دلوقتي|بكره|النهارده|اليوم|بس|طيب|طب|روح|روحي|انزل|انزلي|اطلع|اطلعي|مر|مري|تعال|تعالي");

/** The verb said to him or to her: «تجيب», «تجيبي», «تجيبين», «تودين». «تمرين» and «تمري» are things. */
const verbOf = (w: string): string | undefined =>
  [w, ...(HERS.test(w) && !/^[وف]?تمر/.test(w) ? [w.replace(/ين(?=(?:ها|هم|ه)?$)/, "ي"), w.replace(/(?:ين|ي)(?=(?:ها|هم|ه)?$)/, "")] : [])].map((f) => VERB.exec(f)?.[4]).find(Boolean);

/** Imperatives too («هاتي», «جيبي», «وصلي», «وصل», «ودي», «خدي», «خذي», «اشتري»), leaving ambiguous everyday phrases unread. */
function verbAt(t: readonly Token[], i: number, isHome: (w: string) => boolean): { stem: string; and: boolean } | undefined {
  const { raw, word: w } = t[i], v = verbOf(w);
  if (v) return { stem: v, and: w.startsWith("و") };
  if (isHome(w)) return undefined;
  const m = IMP.exec(w);
  if (!m) return undefined;
  const [, conj, bring, reach, reachF, take, grab, buy, tail] = m, and = conj === "و";
  const prev = t[i - 1]?.word ?? "", next = t[i + 1]?.word ?? "";
  if ((reachF || take || buy) && /ى/.test(raw)) return undefined; // «اشترى», «ودى», «وصلى»: past tense
  if (bring) {
    if (bring === "جيب" && (POCKET_PRE.test(prev) || POCKET_NEXT.test(next) || (!tail && !next))) return undefined;
    if (bring === "ييب" && !tail && !next) return undefined;
    return { stem: bring === "هات" ? "جيب" : bring, and };
  }
  if (reach) {
    if (reachF) return !and && !tail && (!next || PRAYER.test(next)) ? undefined : { stem: "وصل", and };
    if (i > 0 && !and && !ORDER_PRE.test(prev) && t[i - 2]?.word !== "يا") return undefined;
    const hasDest = (from: number) => {
      for (let j = from; j < Math.min(t.length, from + 3); j++) {
        if (BECAUSE.test(t[j].word) || t[j].word === "ولو") break;
        if (DEST.test(t[j].word)) return true;
      }
      return false;
    };
    if (!tail) return next && hasDest(i + 2) ? { stem: "وصل", and } : undefined;
    return (!next && !/^(?:ني|نا)$/.test(tail)) || hasDest(i + 1) ? { stem: "وصل", and } : undefined;
  }
  if (take) return !tail && (!next || WISH_NEXT.test(next)) ? undefined : { stem: "ودي", and };
  if (grab) {
    if (grab === "خد" && (POCKET_PRE.test(prev) || (!tail && (!next || CHEEK_NEXT.test(next))))) return undefined;
    if (grab === "خذ" && !tail && !next) return undefined;
    return { stem: `ا${grab}`, and };
  }
  if (buy) return BUY_PRE.test(prev) || (!tail && !next) ? undefined : { stem: "شتري", and };
  return undefined;
}
const ASIDE = is("بسرعه|ضروري|حالا|فورا|جنيه|ريال|درهم|دينار|مين|فيكم|لو|ولو|فاضي|فاضيه|بدل|لازم|شغلتين|نخلص");
const TITLES = is("ابو|ام|بو|خالو|عمو");
const homeOf = (names: readonly string[]) => {
  const home = new Set(names.flatMap((n) => plain(n).split(" ")).filter((w) => !TITLES.test(w)));
  return (w: string) => home.has(w) || home.has(w.replace(/^[ولبف]/, ""));
};

/** «تقدر تجيب التمر والحلا وتمر الخياط تاخذ الثياب؟» is three things, and one done leaves the others. */
export function partsOf(question: string, names: readonly string[] = []): Part[] {
  const isHome = homeOf(names);
  const from = question.search(/[:：](?=\s)/) + 1; // «شغلتين: إبر الأنسولين ودفتر السيارة»
  const t = tokens(question.slice(from)).filter((x) => x.word && !is("تقدر|تقدري|تقدرين|تقدروا|تقدرون|عليك|عليكي|عليكم").test(x.word)), parts: Token[][] = [[]];
  for (let i = 0; i < t.length; i++) {
    const x = t[i], v = verbAt(t, i, isHome);
    const thing = /^و(?=.{3})/.test(x.word) && !W_ROOT.test(x.word) && !v && !isHome(x.word) && ![WHEN, SMALL, ASIDE].some((r) => r.test(x.word) || r.test(x.word.slice(1)));
    if (parts.at(-1)!.length && (x.word === "ولو" || v?.and || thing)) parts.push([x]);
    else parts.at(-1)!.push(x);
  }
  return parts.flatMap((c) => {
    while (c.length && is("و?لو|فاضي|فاضيه").test(c[0].word)) c.shift();
    if (c.length > 1 && /(?:هم|ها|ه)$/.test(VERB.exec(c.at(-1)!.word)?.[5] ?? "")) c.pop(); // «…، تخلصهم»
    const stop = c.findIndex((x, i) => i > 0 && (BECAUSE.test(x.word) || x.word === "بدل"));
    if (stop > 0) c = c.slice(0, stop);
    if (!c.length) return [];
    const named = about(rawOf(c.filter((_, i) => !verbAt(c, i, isHome)))).filter((w) => !ASIDE.test(w) && !TITLES.test(w));
    const verbs = c.flatMap((_, i) => verbAt(c, i, isHome)?.stem ?? []);
    return [{
      text: (c[0].word.length >= 4 && !W_ROOT.test(c[0].word) ? rawOf(c).replace(/^و/, "") : rawOf(c)).replace(/[\s؟?.،,]+$/, ""), things: named.filter((w) => !isHome(w)),
      who: c.map((x) => x.word).filter(isHome), verbs, goes: verbs.length > 0 && verbs.every((v) => GOES.test(v)),
    }];
  });
}

/** A part as a standalone question phrase, carrying the verb of the part before it («تجيب الدوا والعيش» -> «تجيب العيش»). */
export function partPhrase(parts: readonly Part[], index: number, names: readonly string[] = []): string {
  const p = parts[index];
  if (!p || p.verbs.length) return p?.text ?? "";
  const isHome = homeOf(names);
  for (let j = index - 1; j >= 0; j--) {
    const t = tokens(parts[j].text).filter((x) => x.word);
    const v = t.findLast((_, k) => verbAt(t, k, isHome));
    if (v) return `${v.raw} ${p.text}`;
  }
  return p.text;
}

const hits = (words: readonly string[], list: readonly string[]) => words.filter((w) => list.some((x) => agree(x, w))).length;
const clash = (a: readonly string[], b: readonly string[]) => a.length > 0 && b.length > 0 && !hits(a, b);
const names_ = (words: readonly string[], p: Part) => hits([...p.things, ...p.who], words) > 0;

/** True when [didWords] hits [part] and, if both name specifics beyond a generic head word («فاتورة», «قسط»), shares a specific. */
function hitsPart(didWords: readonly string[], part: Part, isHome: (w: string) => boolean): boolean {
  if (!names_(didWords, part)) return false;
  const partSpec = part.things.filter((w) => !GENERIC_HEAD.test(w));
  const didSpec = didWords.filter((w) => !GENERIC_HEAD.test(w) && !isHome(w));
  return !(partSpec.length > 0 && didSpec.length > 0 && !hits(partSpec, didSpec));
}

/** Does [work] close [part]? Somebody who was not asked has to name all of it, or two words of it, and speak of what they know. */
function closes(work: readonly Said[], part: Part, asked: boolean, isHome: (w: string) => boolean): boolean {
  const all = [...part.things, ...part.who];
  const did = work.filter((s) => {
    if (s.kind !== "did" || clash(part.who, s.words.filter(isHome))) return false;
    if (asked) return true;
    // «جارتنا جابت عيش» is a story: theirs is «جبت», or about somebody at home or the thing itself.
    const w = plain(s.text).split(" "), at = w.findIndex((x) => didWord(x) || PART_DID.test(x));
    return I_DID.test(w[at] ?? "") || PART_DID.test(w[at] ?? "") || (at > 0 && (isHome(w[at - 1]) || hits([w[at - 1]], part.things) > 0));
  });
  const named = (list: readonly Said[]) => hits(all, list.flatMap((s) => s.words));
  const n = named(did), solid = did.filter((s) => !s.went || part.goes);
  if (!named(solid) || !(asked || n >= 2 || (n === all.length && part.things.length > 0))) return false;
  // «دفعت قسط الغسالة» must not close «قسط الموبايل» on the generic word «قسط» alone.
  if (!hitsPart(solid.flatMap((s) => s.words), part, isHome)) return false;
  // «… بس ما استلمت الثياب» said after it takes it back.
  const last = Math.max(...solid.filter((s) => names_(s.words, part)).map((s) => s.i)), of = about(part.text).filter((w) => !isHome(w));
  return !work.some((s) => s.kind === "not" && s.i > last && hits(of, s.words) > 0);
}

const CANNOT = /(?:^| )[وف]?(?:(?:مش|ما|مو|مب|موب) (?:[هحب]?ا?(?:قدر|روم|عرف)|ب?روم|يمديني|قادر|قادره|هقدر|فاضي|فاضيه)|مقدرش|ماقدرش|ماقدر|ماروم)/;
export const AT_A_TIME = (s: string) => plain(s).split(" ").some((w) => WHEN.test(w) && !/^(?:من|بعد|قبل|الي|لحد|لغايه|ل|يوم)$/.test(w)) || /(?:^| )الساعه (?:\d|وحده|واحده|تنتين|اتنين|ثلاث|تلاته|اربع|خمس|ست|سبع|تمان|ثمان|تسع|عشر)/.test(plain(s));

function quote(work: readonly Said[]): string {
  let out = "", at = -2;
  for (const s of work) {
    if (s.kind !== "did" || !s.words.length) continue;
    out += !out ? s.text : s.i === at + 1 && /^[وف]/.test(s.raw) ? ` ${s.raw}` : `، ${s.text}`;
    at = s.i;
  }
  return out;
}

/** The rows [said] reports on, and what it adds to each. A private message reports nothing. */
export function reportsOn(
  said: string, who: { by: string; name: string; at: string }, rows: readonly AskRow[], names: readonly string[] = [],
  opts: { includeNext?: boolean; last?: string } = {},
): Array<{ row: AskRow; note: WorkNote }> {
  const work = workSaid(said), all = ALL_DONE.test(plain(said));
  const paidIt = !all && !work.length && PAID_IT.test(plain(said));
  if (!(all || paidIt || work.length) || PRIVATE.test(plain(said)) || sensitiveTopic(said)) return [];
  const isHome = homeOf(names), mine = rows.filter((r) => r.to_user_id === who.by);
  if (paidIt) {
    const openPay = mine.flatMap((row) => {
      const done = new Set((row.payload.notes ?? []).flatMap((n) => n.parts ?? []));
      const handed = new Set((row.payload.notes ?? []).filter((n) => n.by !== row.from_user_id).flatMap((n) => n.handed?.parts ?? []));
      return partsOf(row.payload.question ?? "", names).flatMap((p, i) =>
        !done.has(i) && !handed.has(i) && isPaymentPart(p) ? [{ row, i }] : []
      );
    });
    if (openPay.length !== 1) return [];
    const { row, i } = openPay[0];
    // «دفعته» right under a reminder of another bill is about that bill.
    const under = about(opts.last ?? ""), part = partsOf(row.payload.question ?? "", names)[i];
    if (under.some((w) => PAY_NOUN.test(w)) && !hitsPart(under, part, isHome)) return [];
    return [{ row, note: { ...who, did: said.trim(), parts: [i] } }];
  }
  const did = work.filter((s) => s.kind === "did"), cannot = work.filter((s) => s.kind === "not" && CANNOT.test(plain(s.raw)));
  const paid = work.reduce((sum, s) => sum + s.paid, 0);
  const nextItems = work.filter((s) => s.kind === "next" && AT_A_TIME(s.text));
  const blocked = work.filter((s) => s.blocked);
  const open = work.filter((s) => s.blocked || (s.kind === "not" && !CANNOT.test(plain(s.raw)) && !FORGOT.test(plain(s.raw)) && blocked.some((b) => Math.abs(b.i - s.i) === 1)))
    .map((s) => s.text).join("، ");

  const rowParts = rows.map((row) => partsOf(row.payload.question ?? "", names));
  const nextMatchesPart = (s: Said, p: Part) => !clash(p.who, s.words.filter(isHome)) && names_(s.words, p);
  const nextMatchedAnyRow = new Set(nextItems.filter((s) => rowParts.some((parts) => parts.some((p) => nextMatchesPart(s, p)))));

  return rows.flatMap((row, ri) => {
    const parts = rowParts[ri], asked = row.to_user_id === who.by;
    const handedOut = new Set((row.payload.notes ?? []).filter((n) => n.by !== row.from_user_id).flatMap((n) => n.handed?.parts ?? []));
    const handedAll = new Set((row.payload.notes ?? []).flatMap((n) => n.handed?.parts ?? []));
    const whole = all && asked && mine.length === 1;
    const done = parts.flatMap((p, i) => !handedOut.has(i) && (whole || closes(work, p, asked, isHome)) ? [i] : []);
    let cant: number[] = [];
    if (asked && cannot.length) {
      const words = cannot.flatMap((s) => s.words), named = parts.flatMap((p, i) => names_(words, p) ? [i] : []);
      cant = (named.length ? named : done.length ? parts.map((_, i) => i) : []).filter((i) => !done.includes(i) && !handedAll.has(i));
    }
    // Asked, and working on it: part of it is paid or in the way, and nothing is closed.
    const working = asked && parts.some((p) => !clash(p.who, did.flatMap((s) => s.words).filter(isHome)) && did.some((s) => !s.went && hitsPart(s.words, p, isHome)));
    const rowNextItems = nextItems.filter((s) =>
      parts.some((p) => nextMatchesPart(s, p)) ||
      ((done.length || working || cant.length) && !nextMatchedAnyRow.has(s))
    );
    const rowNext = rowNextItems.map((s) => s.text).join("، ");
    const planned = asked && !!rowNext && (did.length > 0 || !!opts.includeNext) &&
      rowNextItems.some((s) => parts.some((p) => nextMatchesPart(s, p)));
    if (!done.length && !cant.length && !working && !planned) return [];
    if (!done.length && !cant.length && !working) return [{ row, note: { ...who, next: rowNext } }];
    const note: WorkNote = { ...who };
    const text = quote(work) || (whole ? parts.map((p) => p.text).join("، ") : "");
    if (text) note.did = text;
    if (done.length) note.parts = done;
    if (cant.length) note.cant = cant;
    if (paid) note.paid = paid;
    if (open) note.open = open;
    if (rowNext) note.next = rowNext;
    return [{ row, note }];
  });
}

export interface Item { row: string; part: string; state: "done" | "yes" | "no" | "wait"; own?: boolean }
export interface Standing {
  items: Item[];
  /** The items nobody has done. */
  left: Item[];
  /** What is done, in the words of who did it. */
  did: Array<{ text: string; name: string; by: string }>;
  /** «قطعة الشاشة مش موجودة»: said on the way, and nobody has settled it since. */
  open: Array<{ text: string; name: string }>;
  /** «الفني جاي الساعة وحدة». */
  next: Array<{ text: string; name: string }>;
  paid: Array<{ name: string; by: string; amount: number; at: string }>;
}

/** The same thing, asked twice: would doing [b] do [a]? */
function covers(a: Part, b: Part): boolean {
  // «تسلف لابها» is not «تودي اللاب للمحل»: two asks with no verb in common are two things.
  if (clash(a.who, b.who) || (a.verbs.length > 0 && b.verbs.length > 0 && !a.verbs.some((v) => b.verbs.includes(v)))) return false;
  const within = hits(a.things, b.things) === a.things.length;
  const takes = (p: Part) => p.who.length > 0 && p.verbs.some((v) => TAKES.test(v));
  return (within && a.things.length > 0) || (takes(a) && takes(b) && (within || hits(b.things, a.things) === b.things.length));
}

/** Where the questions stand: their parts, what was said since, and what was paid. */
export function standing(rows: AskRow | readonly AskRow[], names: readonly string[] = []): Standing {
  const out: Standing = { items: [], left: [], did: [], open: [], next: [], paid: [] }, all: Array<Item & { p: Part; to: string }> = [];
  for (const row of [rows].flat()) {
    const parts = partsOf(row.payload.question ?? "", names), state: Array<Item["state"] | undefined> = parts.map(() => undefined);
    // Each thought of their answer speaks for the parts it names; one that names none, for the rest.
    const clauses = (row.payload.answer ?? "").split(/[،,.]|\s(?=(?:بس|لكن)\s)/).flatMap((c) => {
      const v = verdictOf(c);
      return v ? [{ v, at: parts.flatMap((p, i) => names_(about(c), p) ? [i] : []) }] : [];
    });
    for (const c of clauses) for (const i of c.at) state[i] = c.v;
    for (const c of clauses) if (!c.at.length) parts.forEach((_, i) => state[i] ??= c.v);
    let open: Standing["open"] = [], next: Standing["next"] = [];
    const done = new Set<number>(), handed = new Set<number>(), own = new Set<number>();
    for (const n of row.payload.notes ?? []) {
      for (const i of n.cant ?? []) if (!own.has(i) && !handed.has(i)) state[i] = "no";
      for (const i of n.parts ?? []) done.add(i);
      for (const i of n.handed?.parts ?? []) {
        if (n.by === row.from_user_id) (handed.delete(i), own.add(i), state[i] = "yes");
        else (own.delete(i), handed.add(i));
      }
      // What was in the way and is done now is not in the way.
      const now = about(n.did ?? "").filter(isThing);
      open = open.filter((o) => !hits(about(o.text).filter(isThing), now));
      // «هعدي بالليل أجيب العيش»: the one it stopped says they will do that very thing, so it is no longer unsolved.
      const will = !!n.next && plain(n.next).split(" ").some((w) => WILL_DO.test(w));
      if (will) open = open.filter((o) => o.name !== n.name || !hits(about(o.text).filter(isThing), about(n.next!).filter(isThing)));
      if (n.open) open.push({ text: n.open, name: n.name });
      next = n.next ? [{ text: n.next, name: n.name }] : [];
      if (will && n.by === row.to_user_id) {
        const nw = about(n.next!);
        parts.forEach((p, i) => {
          if (!done.has(i) && !handed.has(i) && !n.cant?.includes(i) && state[i] !== "no" && names_(nw, p)) state[i] = "yes";
        });
      }
      // One message may report on several rows: once is enough.
      if (n.did && !out.did.some((d) => d.by === n.by && d.text === n.did)) out.did.push({ text: n.did, name: n.name, by: n.by });
      if (n.paid && !out.paid.some((x) => x.by === n.by && x.at === n.at && x.amount === n.paid)) out.paid.push({ name: n.name, by: n.by, amount: n.paid, at: n.at });
    }
    for (const o of open) if (!out.open.some((x) => x.text === o.text)) out.open.push(o);
    for (const o of next) if (!out.next.some((x) => x.text === o.text)) out.next.push(o);
    parts.forEach((p, i) => {
      if (handed.has(i)) return;
      all.push({
        row: row.id, part: p.text, state: done.has(i) ? "done" : state[i] ?? "wait",
        ...(own.has(i) && !done.has(i) ? { own: true } : {}), p, to: row.to_user_id ?? "",
      });
    });
  }
  const other = (a: typeof all[number], s: Item["state"]) => all.some((b) => b.row !== a.row && b.state === s && covers(a.p, b.p));
  // Asked again and they said yes: their earlier no to the same thing is over («فني البوتاجاز» at 4:30, then at 4:45).
  const again = (a: typeof all[number]) => all.some((b) => b.row !== a.row && b.to === a.to && b.state === "yes" && hits(a.p.things, b.p.things) > 0);
  out.items = all.flatMap((a) => {
    const { p: _, to: __, ...item } = a;
    if (a.state !== "done" && other(a, "done")) return [{ ...item, state: "done" as const }];
    return (a.state === "no" || a.state === "wait") && (other(a, "yes") || again(a)) ? [] : [item];
  });
  out.left = out.items.filter((i) => i.state !== "done");
  return out;
}

// ── taking over somebody else's job ──────────────────────────────────────────────────────────────────────────────────
const WILL_STEM =
  "جيب|ييب|ودي|وصل|روح|عدي|نزل|طلع|رجع|لحق|جي|شتري|شري|ستلم|سلم|كلم|تصل|دق|دفع|سدد|حاسب|حول|ستني|ستنا|نتظر|ستقبل|قعد|جلس|عطي|ادي|حضر|" +
  "خلص|عمل|سوي|جهز|رتب|جدد|حجز|صلح|ركب|نضف|نظف|طبخ|شيك|غسل|بعت|رسل|دز|طرش|شيل|ساعد|سوق|سلف|طبع|صور|كشف|فحص|عبي|ملي|شحن|شوف|دبر|تولي|تكفل";
const WILL_OBJ = "(?:ها|هم|ه|ني|نا|ك|كم|ج|لك|لج|لكم|لها|له|لهم|هالك|هولك|هالكم|هالج)?";
const WILL_DO = new RegExp(`^[وف]?(?:(?:[هح]ا?|با?)(?:اخ[ذد]|${WILL_STEM}|مر)|a?ا(?:خ[ذد]|${WILL_STEM}|مر))${WILL_OBJ}$`.replace("a?", ""));
const REPL_PRON = is("[وف]?(?:بدال|بدل|مكان|عن)(?:ك|ج|كم|ه|ها|هم)");
const REPL_PREP = is("[وف]?(?:بدل|بدال|مكان|عن)");
const LEAVE_ON = is("[وف]?(?:خلي|خل|خلو|سيب|سيبي|سيبو|اترك|اتركي|اتركو)(?:ها|ه|هم)?");
const ON_ME_AFTER = is("انا|اني|خلاص|تمام|ماشي|حاضر|يا|ولا|بدل|بدال|مكان|عن|(?:بدال|بدل|مكان|عن)(?:ك|ج|كم|ه|ها|هم)|بكره|بكرا|باجر|اليوم|النهارده|الحين|الحينه|دلوقتي|دلوقت|الصبح|الظهر|الضهر|العصر|المغرب|بليل|بالليل");
const NOT_BEFORE_ON = is("[وف]?(?:رد|ردي|ردوا|دق|دقي|دقوا|اتصل|اتصلي|مر|مري|سلم|سلمي|كلم|كلمي|خاف|اضحك|ازعل|صلي|شيك|دور|حافظ|تعال|تعالي|روح|روحي|نادي)");
const QUOTE_VERB = is("[وف]?(?:قال|قالت|قالوا|قالو|قالي|قالتلي|قالولي|قالك|قالتلك|قالكم|قو?لت(?:ل?(?:ك|ج|كم|ه|ها|هم))?|يقول|تقول|يقولون|بيقول|بتقول|بيقولوا|قايل|قايله|قائل|قائله)");
const REASSURE = /(?:^| )(?:ولا يهم(?:ك|ج|كم)|ما ?علي(?:ك|ج|كم)|(?:لا |ما ?)تشيل(?:ين|ون)? هم|ماتشيلش هم|(?:لا |ما ?)تقلق(?:ي|وا|ون|ش|يش)?|ماتقلق(?:ش|يش)?|(?:لا |ما ?)تحات(?:ي|ين|ون)|(?:مفيش|ما ?فيه?|ماكو) مشكله|^لا(?= خلاص))/g;
const STEP_IN = has("[وف]?(?:خلاص|ابشر(?:ي|وا)?|فالك|فالج|عيوني)");
const TAKE_OFFER = has("[وف]?(?:تحب\\S*|تبي\\S*|تبغ[يا]\\S*|تريدي?\\S*|ود[كج]|ودكم|عايزني|عاوزني|عايزاني|عاوزاني|محتاجني|محتاجاني|ممكن|ينفع|يمكن|احتمال|ياريت|ليت|نفسي|اتمني|[هحب]?ا?حاول)");
const TAKE_Q = has("مين|منو|امتي|متي|فين|وين|ليه|ليش|ازاي|كيف|كام|كم|هل|ايه|وش|ايش|شنو|شو");
const TAKE_PAST = has("[وف]?(?:كنت|كنا|كان|كانت|كانوا|امس|امبارح|البارح|البارحه|زمان)");
const TAKE_JOKE = has("[وف]?(?:[هحب]?[ان]?هزر\\S*|[هحب]?[ان]?مزح\\S*|[هحب]?[ان]?تغشمر\\S*|هزار|مزح|مزحه|غشمره|نكته|ههه\\S*)");
const SELF_PRON = is("[وف]?(?:انا|اني)");
const INNI_OPEN = is("[وف]?(?:خلاص|تمام|ماشي|حاضر|طيب|طب|زين|اوكي?|والله|ايوه|اه|ابشر\\S*|فالك|فالج|فالكم|عيوني|راسي|تامر\\S*|يمه|يبه|يما)");
const INNI_NOT_SUBJ = is("[وف]?(?:المشكله|الفكره|المهم|الظاهر|الحقيقه|الصراحه|القصد|الموضوع|السالفه)");
const TAKE_NEG = /(?:^| )(?:[وف]?(?:مش|مو|مب|موب|مهوب|ماني|مانيب|منيب|لا|مقدرش|ماقدرش|مااقدرش|ماقدر|ماروم|مبقدرش?|مينفعش|ماينفعش|صعب|صعبه|مستحيل|معرفش|ماعرفش|مالي|ماليش)|(?<!(?:قبل|بعد|اول|وقت|زي|مثل|بدل|مكان) )ما(?! دام)|[وف]?ما?(?:قدر|روم|عرف|نفع|روح|جيب|اخد|اخذ|ودي|وصل|شتري|دفع|سلم|ستلم|كلم|خلص|[هب]\S{2,})\S*ش)(?= |$)/;
const THIRD_SUBJ = is("[وف]?(?:هو|هي|هم|حد|احد|واحد|غيري|ناس|العيال|الولاد)");
const TIME_PRE = is("قبل|بعد|عند|صلاه|وقت|في|ف|علي|لحد|لغايه|لين|من");
const MEAL_THING = is("[وف]?(?:العشا|الغدا)");
const TAKE_NOISE = is(
  "[وف]?(?:خلاص|تمام|ماشي|حاضر|طيب|طب|ابشر\\S*|زين|اوكي?|والله|يهم\\S*|تشيل\\S*|هم|تقلق\\S*|تحات\\S*|تخاف\\S*|فالك|فالج|فالكم|عيوني|راسي|تامر\\S*|يمه|يبه|يما|جماعه|شباب|بنات|بسيطه|سهله|عادي|خير|مشكله|حبيب\\S*|" +
    "(?:علي|بي|ب|في|من|ل|مع|ويا|عند|ورا)(?:ك|ج|كم|ه|ها|هم|ي|يا|نا)|(?:ال)?(?:موضوع|شغله|مشوار|مهمه|حكايه|قصه|طلب|طريق|سكه)|طريقي|سكتي|بنفسي|لحالي|لوحدي|" +
    "راجع\\S*|طالع\\S*|نازل\\S*|رايح\\S*|جاي\\S*|مار\\S*|معدي\\S*|راح|رح|قريب\\S*|بدري|متاخر|بسرعه|فورا|حالا|ضروري|تحت|فوق|بره|برا|هناك|هنا|" +
    "باجر|باچر|الحينه|اليوم|النهارده|توني|دقايق|دقيقه|ساعه|كله|كلها|كلهم|حيل|وايد|مره)",
);
const MAY_ON_ME = /(?:^| )(?:(?:خلي|خل|خلو|سيب|سيبي|سيبو|اترك|اتركي|اتركو)(?:ها|ه|هم)?(?: \S+){0,5} عليا?|عليا? (?:انا|اني|بدال\S*|بدل\S*|مكان\S*|عن\S*)|\S+ عليا(?=$| )|\S+ علي$)/;
const MAY_MARK = /(?:^| )[وف]?(?:بدال\S*|بدل\S*|مكان\S*|عن(?:ك|ج|كم|ه|ها|هم)?|(?:انا|اني) اللي|خلاص|ولا يهم\S*|ما ?علي(?:ك|ج|كم)|تشيل\S* هم|تقلق\S*|تحات\S*|ابشر\S*|فالك|فالج)(?= |$)/;

/** Cheap, before any read of the database. */
export function mayTakeOver(said: string): boolean {
  if (!said || /[؟?]/.test(said) || said.length > 500) return false;
  const p = plain(said);
  const w = p.split(" ");
  const hasWill = w.some((x) => WILL_DO.test(x));
  const emphAna = w.some((x, i) => WILL_DO.test(x) && SELF_PRON.test(w[i + 1] ?? ""));
  return MAY_ON_ME.test(p) || (hasWill && (MAY_MARK.test(p) || emphAna || /(?:^| )(?:انا|اني) فاضي[ه]?(?= |$)/.test(p)));
}

/** Parts somebody else is taking over. [] = not a takeover, or any doubt. */
export function takesOver(
  said: string, by: string, rows: readonly AskRow[], names: readonly string[] = [],
): Array<{ row: AskRow; parts: number[] }> {
  if (!mayTakeOver(said) || PRIVATE.test(plain(said)) || TAKE_JOKE.test(plain(said)) || sensitiveTopic(said)) return [];
  const allNames = [...new Set([...names, ...rows.flatMap((r) => [r.payload.to_alias, r.payload.from_alias])].filter((n): n is string => !!n))];
  const isHome = homeOf(allNames);
  const fullNames = allNames.map((n) => plain(n)).filter(Boolean);
  const singleHome = (w: string) => fullNames.find((n) => n === w) ??
    (() => {
      const m = fullNames.filter((n) => !TITLES.test(w) && n.split(" ").at(-1) === w);
      return m.length === 1 ? m[0] : undefined;
    })();
  const personAt = (w: readonly string[], i: number): { name: string; len: number } | null => {
    const two = i + 1 < w.length ? `${w[i]} ${w[i + 1]}` : "";
    if (two && fullNames.includes(two)) return { name: two, len: 2 };
    const one = i < w.length ? singleHome(w[i]) : undefined;
    return one ? { name: one, len: 1 } : null;
  };
  const sameHolder = (holder: string, target: string) => {
    const h = plain(holder);
    return !!h && (h === target || (!TITLES.test(target) && h.split(" ").at(-1) === target && !fullNames.some((n) => n === target && n !== h)));
  };

  // Open parts on rows NOT addressed to the speaker, using standing() so already-done/covered parts are excluded.
  const st = standing(rows, allNames);
  const openParts = rows.flatMap((row) => {
    if (row.to_user_id === by) return [];
    const parts = partsOf(row.payload.question ?? "", allNames);
    return st.left.filter((l) => l.row === row.id).flatMap((l) => {
      const holderId = l.own ? row.from_user_id : (row.to_user_id ?? "");
      if (holderId === by) return [];
      const index = parts.findIndex((p) => p.text === l.part);
      if (index < 0) return [];
      const holderName = l.own ? (row.payload.from_alias ?? "") : (row.payload.to_alias ?? "");
      return [{ row, index, part: parts[index], state: l.state as "yes" | "no" | "wait", holderId, holderName }];
    });
  });
  if (!openParts.length) return [];

  // Split into clauses without cutting inside «كريم قال: …» or «لو تعبان، …».
  const SPLIT_AFTER_PERSON = is("تكفي|تكفين|بالله|لاهنت|لاهنتي|معلش|جب|هات|هاتي|جيبي|ييبي|اشتر|اشتري|خذي|خدي|وصلي|اعمل|اعملي|سو|سوي|رتبي|جهزي|كلمي|دقي|شيكي|عبي|لا|ما|مش|مو|لو|من|بعد");
  const rawClauses = said
    .split(/[،,.؛!\n]+|\s+(?=(?:بس|لكن|لاكن)\s)/)
    .flatMap((c) => {
      const t = tokens(c).filter((x) => x.word);
      const out: string[] = [];
      let start = 0;
      for (let i = 1; i < t.length; i++) {
        const w = t[i].word;
        const afterDid = t.slice(start, i).some((y) => didWord(y.word)) &&
          /^[وف](?:خلاص|خلي|خل|خلو|سيب|سيبو|اترك|انا|اني|ولا)/.test(w);
        // «… وفيصل تكفى جب شاي وقهوة معك وسعد لا تنسى اللحم والخضار»: split before addressed relatives.
        const addressed = w.startsWith("و") && w.length > 1 && (() => {
          const afterW = t.map((x) => x.word);
          const stripped = [...afterW];
          stripped[i] = w.slice(1);
          const pm = personAt(stripped, i);
          return !!pm && SPLIT_AFTER_PERSON.test(afterW[i + pm.len] ?? "");
        })();
        if (afterDid || addressed) {
          out.push(rawOf(t.slice(start, i)));
          start = i;
        }
      }
      out.push(rawOf(t.slice(start)));
      return out;
    })
    .map((s) => s.trim()).filter(Boolean);

  const picked = new Map<string, Set<number>>();
  let prevQuote = false, prevCond = false, priorAvailable = false;
  for (const clause of rawClauses) {
    const t = tokens(clause).filter((x) => x.word), w = t.map((x) => x.word), joined = w.join(" ");
    const endsQuote = w.length > 0 && QUOTE_VERB.test(w.at(-1)!);
    const startsCond = /^[وف]?(?:لو|اذا)(?= |$)/.test(joined);
    const skip = prevQuote || prevCond || w.some((x) => QUOTE_VERB.test(x)) || /(?:^| )[وف]?(?:لو|اذا)(?= |$)/.test(joined) ||
      TAKE_OFFER.test(joined) || TAKE_Q.test(joined) || TAKE_PAST.test(joined);
    prevQuote = endsQuote;
    prevCond = startsCond;
    if (skip) continue;

    // Strip reassurance phrases before checking negation.
    let reassured = false;
    const cleaned = joined.replace(REASSURE, () => (reassured = true, " ")).replace(/\s+/g, " ").trim();
    if (!cleaned || TAKE_NEG.test(cleaned)) continue;
    if (/(?:^| )(?:انا|اني) (?:فاضي[ه]?|متفرغ[ه]?)(?= |$)/.test(cleaned)) priorAvailable = true;

    // «إني» is Gulf women's «أنا» only at a subject position (or after «علي» with no verb); «قلتلك/أعرف/مع إني…» means "that I".
    const cw = cleaned.split(" "), inniAt = cw.findIndex((x) => is("[وف]?اني").test(x));
    if (inniAt >= 0) {
      const afterOn = inniAt > 0 && (cw[inniAt - 1] === "علي" || cw[inniAt - 1] === "عليا") && !cw.slice(inniAt + 1).some((x) => WILL_DO.test(x));
      const pre = cw.slice(0, inniAt);
      const subjPre = pre.every((x, j) =>
        INNI_OPEN.test(x) || x === "يا" || (j > 0 && pre[j - 1] === "يا") || isHome(x) ||
        (/^ال.{2,}/.test(x) && !INNI_NOT_SUBJ.test(x)) || REPL_PRON.test(x) ||
        (/^[وف]?(?:بدل|بدال|مكان)$/.test(x) && j + 1 < pre.length && isHome(pre[j + 1]))
      );
      if (!afterOn && !subjPre) continue;
    }

    // Inspect «بدل / بدال / مكان / عن» spans: non-person after بدل/بدال = thing/day substitution.
    const consumed = new Set<number>();
    let replaced: string | null = null, hasRepl = false, thingSub = false;
    for (let i = 0; i < w.length; i++) {
      if (REPL_PRON.test(w[i])) { hasRepl = true; consumed.add(i); continue; }
      if (!REPL_PREP.test(w[i])) continue;
      const p = personAt(w, i + 1);
      if (p) {
        if (sameHolder(by, p.name)) { thingSub = true; break; }
        replaced = p.name;
        hasRepl = true;
        for (let k = i; k <= i + p.len; k++) consumed.add(k);
        i += p.len;
      } else if (/^[وف]?(?:بدل|بدال)$/.test(w[i])) {
        thingSub = true;
        break;
      }
    }
    if (thingSub) continue;

    // Check Form 1 (first-person will-do + mark) and Form 2 (on-me).
    const hasAna = w.some((x) => SELF_PRON.test(x));
    const anaIlli = /(?:^| )[وف]?(?:انا|اني) اللي(?= |$)/.test(joined);
    let verbAt = -1;
    for (let i = 0; i < w.length; i++) {
      if (consumed.has(i) || !WILL_DO.test(w[i])) continue;
      // Reject past 3rd-person homographs («كريم أخذها», «أمر عادي», «اشترى»).
      if (/^[وف]?امر$/.test(w[i]) && !/^علي/.test(w[i + 1] ?? "") && !hasAna && !has("راح|رح").test(w.slice(0, i).join(" "))) continue;
      if (/^[وف]?اخ[ذد]/.test(w[i]) && !/^[وف]?آ/.test(t[i].raw) && !hasAna && !hasRepl && !has("راح|رح").test(w.slice(0, i).join(" "))) continue;
      if (/ى$/.test(t[i].raw) && !/ستن[ىي]$/.test(w[i])) continue;
      // Reject if a 3rd-person subject precedes the verb (after any «أنا/إني», so fronted objects like «تيتة أنا هوصلها» stay valid).
      const afterAna = w.slice(0, i).findLastIndex((x) => SELF_PRON.test(x));
      const before = w.slice(afterAna + 1, i).filter((_, k) => !consumed.has(afterAna + 1 + k) && w[afterAna + k] !== "يا");
      if (before.some((x) => THIRD_SUBJ.test(x) || (isHome(x) && !SELF_PRON.test(x)))) continue;
      verbAt = i;
      break;
    }
    const emphaticTake = verbAt >= 0 && SELF_PRON.test(w[verbAt + 1] ?? "");
    const stepsIn = verbAt >= 0 && !hasRepl && !anaIlli && (
      emphaticTake || ((reassured || STEP_IN.test(joined) || priorAvailable) && (hasAna || priorAvailable))
    );
    const willTake = verbAt >= 0 && (hasRepl || anaIlli || stepsIn);

    let onIdx = -1;
    for (let i = 0; i < w.length; i++) {
      if (consumed.has(i) || !(w[i] === "عليا" || w[i] === "علي")) continue;
      if (i > 0 && NOT_BEFORE_ON.test(w[i - 1])) continue;
      const tail = w.slice(i + 1).filter((_, k) => !consumed.has(i + 1 + k));
      const tailOk = tail.every((x, k) => ON_ME_AFTER.test(x) || (k > 0 && tail[k - 1] === "يا"));
      if (!tailOk) continue;
      if (w[i] === "علي" && tail.length > 0 && !ON_ME_AFTER.test(tail[0])) continue;
      onIdx = i;
      break;
    }
    const hasLeave = onIdx > 0 && w.slice(0, onIdx).some((x) => LEAVE_ON.test(x));
    const onAna = onIdx >= 0 && (w[onIdx + 1] === "انا" || w[onIdx + 1] === "اني");

    // Extract named thing/person words (excluding consumed replacement spans, verbs, marks, fillers).
    // Stop before «دام» (since/because): «دام نورة مشغولة» explains why, it does not name the part's subject.
    const damAt = w.indexOf("دام");
    const scanEnd = damAt > 0 ? damAt : w.length;
    const namedThings: string[] = [], namedHome: string[] = [];
    for (let i = 0; i < scanEnd; i++) {
      const x = w[i];
      if (consumed.has(i) || i === onIdx || WILL_DO.test(x) || LEAVE_ON.test(x) || is("[وف]?علي[ا]?").test(x)) continue;
      if (i > 0 && w[i - 1] === "يا") continue;
      if (MEAL_THING.test(x) && !(i > 0 && TIME_PRE.test(w[i - 1]))) { namedThings.push(x); continue; }
      if (x.length < 3 || TAKE_NOISE.test(x) || SMALL.test(x) || WHEN.test(x)) continue;
      if (isHome(x)) namedHome.push(x);
      else if (about(x).length) namedThings.push(x);
    }

    const onMe = onIdx >= 0 && (hasLeave || onAna || hasRepl || (onIdx > 0 && (namedThings.length > 0 || namedHome.length > 0)));
    if (!willTake && !onMe) continue;
    // «ولا يهمك أنا هكلمك بكرة» comforts; it takes a job only when it names one or says «ها».
    if (stepsIn && !onMe && !namedThings.length && !namedHome.length && !/(?:ها|هم|ه)$/.test(w[verbAt])) continue;

    // Candidate resolution.
    const pool = replaced ? openParts.filter((c) => sameHolder(c.holderName, replaced!)) : openParts;
    if (!pool.length) continue;

    let chosen: typeof pool = [];
    if (namedThings.length || namedHome.length) {
      const words = [...namedThings, ...namedHome];
      chosen = pool.filter((c) =>
        !clash(c.part.who, namedHome) &&
        (names_(words, c.part) || (namedThings.some((x) => MEAL_THING.test(x)) && hits(namedThings, plain(c.part.text).split(" ")) > 0))
      );
    } else if (replaced) {
      chosen = pool;
    } else {
      const nos = pool.filter((c) => c.state === "no"), waits = pool.filter((c) => c.state === "wait");
      chosen = nos.length === 1 ? nos : nos.length > 1 ? [] : waits.length === 1 ? waits : waits.length > 1 ? [] : pool.length === 1 ? pool : [];
    }
    // «الدوا غالي عليا»: alone before «عليا» stands the job itself, not what it is like.
    if (!willTake && !hasLeave && !onAna && !hasRepl) chosen = chosen.filter((c) => names_([w[onIdx - 1]], c.part));
    // «أنا هاخد الدوا» may be her own dose: a medicine job never moves on that unless it names who is taken.
    if (verbAt >= 0 && /اخ[ذد]/.test(w[verbAt]) && !hasRepl && !onMe && !namedHome.length) chosen = chosen.filter((c) => !medical(c.part.text));
    for (const c of chosen) (picked.get(c.row.id) ?? picked.set(c.row.id, new Set()).get(c.row.id)!).add(c.index);
  }

  return rows.flatMap((row) => {
    const s = picked.get(row.id);
    return s?.size ? [{ row, parts: [...s].sort((a, b) => a - b) }] : [];
  });
}

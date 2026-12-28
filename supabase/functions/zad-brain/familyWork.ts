// What was done of what was asked, from people's own words: «شريت التمر والحلا ودفعت ٣٦٠ ريال، بس الخياط كان مقفل» leaves the
// clothes open, and «أنا استلمت الثياب الصبح» from somebody nobody asked closes them. Pure, and nothing is stored but what was said:
// the plan is read out of it every time, so it can't go stale. A yes is not a thing done.

import type { AskRow } from "./execAgentAsk.ts";
import { VERB } from "./familyOrders.ts";
import { about, agree, has, is, plain, PRIVATE, rawOf, SMALL, type Token, tokens, verdictOf, WHEN } from "./familyQuestion.ts";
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
const PAST = "جب|جيب|يب|شر[يه]|اشتر[يه]|خد|اخد|خذ|اخذ|استلم|سلم|ود[يه]|كلم|اتصل|دق[يه]|دفع|سدد|حاسب|حول|خلص|انه[يه]|جدد|عمل|سو[يه]|حجز|طلب|صلح|ركب|غير|شحن|طبع|بع|رسل|ارسل|دز[يه]|طرش|جهز|رتب|" +
  `نضف|نظف|غسل|طبخ|سخن|فتح|قفل|شغل|راجع|لغ[يه]|نقل|بدل|حط[يه]|شل|رم[يه]|عب[يه]|مل[يه]|قابل|حضر|صور|قدم|فحص|كشف|لحق|زر|دبر|شيك|${WENT}`;
const I = "(?:ت|نا)", IT = "(?:ها|هم|ه|لك|لكم|لها|له|لهم|هالك|هولك|هالكم)?";
/** «جبت», «دفعنا», «شريتها»: the speaker did it («دفعت» may be her, and that is as good). */
const I_DID = new RegExp(`^[وف]?(?:${PAST})${I}${IT}$`), I_WENT = new RegExp(`^[وف]?(?:${WENT})${I}${IT}$`);
/** «أنا دافع الفاتورة أمس»: done only with a past day, because «أنا شاري الدوا بكرة» is still to come. */
const PART_DID = new RegExp(`^[وف]?(?:دافع|مسدد|شاري|مشتري|جايب|يايب)(?:ه|ين)?${IT}$`);
const SELF_DID = is("انا|احنا|اني"), PAST_DAY = has("امس|امبارح|البارح|البارحه");
/** «ميعاد الكشف اتغير» is a visit that moved; «اللمبة اتغيرت» is a job done. */
const MOVED = /(?:^| )\S{0,2}(?:موعد|ميعاد|كشف|مراجعه|متابعه|جلسه|تحليل)\S*(?: \S+){0,4} (?:اتغير|اتغيرت|تغير|تغيرت)(?= |$)/;
/** «الفني جا ونظف», «تيتة خلصت», «الدوا وصل», «اتصلح». */
const IT_DID = is("[وف]?(?:خلص|خلصت|خلصوا|وصل|وصلت|وصلوا|جا|جه|جت|اجا|نظف|نضف|صلح|ركب|شيك|كشف|جاب|جابت|جابوا|استلم|استلموا|سلم|دفع|دفعوا|خذ|خد|اخد|اخذ|تم|تمت|ات(?:صلح|دفع|عمل|جاب|سلم|غسل|طبخ|نضف|نظف|ركب|فحص|جدد|حجز|اشتر)\\S{0,2}|انتهي|انتهت|انحل|انحلت)");
const NEGATED = new RegExp(`^[وف]?ما?(?:${PAST}|نسي|لقي|قدر|عرف)${I}(?:ها|هم|هو|و|ه)?ش$`), NOT = is("[وف]?(?:ما|مش|مو|مب|موب|لسه|للحين|لحين|بعدني|بعدنا)");
const FORGOT = has("[وف]?(?:ما ?)?نسي(?:ت|نا)(?:ها|ه|هم)?");
const IN_THE_WAY = has("[وف]?(?:مالقيت|مالقيتها|مالقيته|مقفل|مقفله|مقفول|قافل|قافله|مسكر|مسكره|مصكر|مصكره|ناقص|ناقصه|خلصان|خلصانه|اتاجل|تاجل|اتاجلت|اتنقل|اتنقلت|اتلغي|اتلغت|مفيش|مافي|ماكو|(?:مش|مو|مب|موب) (?:موجود|موجوده|متوفر|متوفره)|" +
  `(?:باقي|فاضل) [انيت](?:${PAST})\\S{0,3})`);
const COMING = is("[وف]?(?:جاي|جايه|جايين|راجع|راجعه|طالع|طالعه|رايح|رايحه|نازل|نازله|[هحب]?[يتن]?(?:جي|يجي|وصل|رجع|كمل|خلص|عبي|ركب|سلم)\\S{0,3}|[هح]\\S{3,}|ب[اترن]\\S{2,}|بي\\S{2,})");
const BUT = is("[وف]?(?:بس|لكن|لاكن)"), THEN = is("و(?:الحين|الحينه|دلوقتي|دلوقت|بعدين|بعدها)"), BECAUSE = is("[وف]?(?:عشان|علشان|عشاني|لان\\S*|اصل|اصلي|بسبب)");
const SAID = is("[وف]?(?:قال|قالي|قالوا|قالت|قالتلي|قالولي)");
const NOT_A_REPORT = is("[وف]?(?:لو|اذا|لما|ياريت|يمكن|ممكن|كنت|كان)");
// Where a person starts talking about themself: cut there, so a reason never travels.
const OWN = is("[وف]انا|[وف]?(?:عندي|ورايا|تعبان\\S*|مشغول\\S*|مضطر\\S*|مشوار\\S*)");
const LEAD_IN = is("قال|قالي|قالوا|قالت|طلع|طلعت|تمام|خلاص|ابشر|ابشري|انا|احنا|ماشي|حاضر|اوكي|اوك|طيب|طب|الحمد|الحمدلله|لله|انشالله|ان|شا|الله|يمه|يبه|يما|ايوه|اه|زين|والله|توني|لحظه|علي|فكره");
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
    const opens = BUT.test(w) || THEN.test(w) || BECAUSE.test(w) || (SAID.test(w) && !BUT.test(before?.word ?? "")) ||
      (/^[وف]/.test(w) && w.length > 1 && (didWord(w) || NEGATED.test(w) || COMING.test(w) || NOT.test(w) || IN_THE_WAY.test(w) || FORGOT.test(w))) ||
      (last.some((y) => didWord(y.word) || PART_DID.test(y.word)) && ((NOT.test(w) && didWord(next)) || NEGATED.test(w)));
    if (before && (/[،,.؛!\n]$/.test(before.raw) || opens) && !(last.length === 1 && BUT.test(before.word))) pieces.push([x]);
    else last.push(x);
  }
  return pieces.flatMap((c, i): Said[] => {
    if (BECAUSE.test(c[0]?.word ?? "")) return []; // why it was not done stays with them
    const quoted = c.some((x, j) => j < 2 && SAID.test(x.word)); // «قال …» is somebody else's words
    let droppedSelf = false;
    while (c.length > 1 && (BUT.test(c[0].word) || LEAD_IN.test(c[0].word) || c[0].word === "يا")) {
      if (SELF_DID.test(c[0].word)) droppedSelf = true;
      c.splice(0, c[0].word === "يا" ? 2 : 1);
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
    const no = blocked || CANNOT.test(w.slice(mine).join(" ")) || FORGOT.test(joined) || w.some((x) => NEGATED.test(x)) || (at < 0 && w.some((x, j) => NOT.test(x) && j + 1 < w.length));
    const kind = no ? "not" : at >= 0 ? "did" : w.some((x) => COMING.test(x)) ? "next" : null;
    if (!kind || (quoted && !blocked && !(kind === "next" && AT_A_TIME(joined)))) return [];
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
}

/** «خلصتهم», «تم»: all of it, with no word of what. */
const ALL_DONE = /^(?:(?:تمام|خلاص|الحمد لله|الحمدلله|ايوه|اه|انا|ابشر|ابشري|يا \S+) )*(?:تم|تمت|اتعمل|اتعملت|(?:خلص|عمل|سوي|جب|شري|اشتري)(?:ت|نا)(?:ها|هم|ه|هالك|هولك)|خلصت|خلصنا)(?: (?:خلاص|كله|كلها|كلهم|كل حاجه|كل شي|الحمد لله|الحمدلله|والحمد لله|بدري|من بدري))*$/;

/** Cheap, before any read of the database. */
export const mayReport = (said: string): boolean => ALL_DONE.test(plain(said)) || workSaid(said).some((s) => s.kind === "did");
/** «شريت التمر والحلا ودفعت ٣٦٠ ريال» was spent on «التمر والحلا». */
export function spentOn(said: string): string {
  const drop = (w: string) => didWord(w) || PART_DID.test(w) || /^\S?\d/.test(w) || is(`[وب]?${CURRENCY}|ب|كلها|كله|كلهم|اونلاين|كاش|امس|امبارح|النهارده|اليوم|احتياط`).test(w);
  return workSaid(said).filter((s) => s.kind === "did" && !s.went && s.words.length)
    .map((s) => trim(rawOf(tokens(s.text).filter((x) => x.word && !drop(x.word))))).filter(Boolean).join("، ").slice(0, 60);
}
/** Never put off: the asker is told now that nobody has it. */
export const medical = (text: string): boolean => /(?:^| )[وفبل]?(?:ال|لل)?(?:دوا|ادويه|علاج|انسولين|ابر|دكتور|دكتوره|طبيب|اشعه|تحليل|تحاليل|معمل|مستشفي|مستوصف|عمليه|كشف|صيدليه)(?= |$)/.test(plain(text));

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
  const t = tokens(question.slice(from)).filter((x) => x.word && !is("تقدر|تقدري|تقدرين|تقدروا|تقدرون").test(x.word)), parts: Token[][] = [[]];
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

const hits = (words: readonly string[], list: readonly string[]) => words.filter((w) => list.some((x) => agree(x, w))).length;
const clash = (a: readonly string[], b: readonly string[]) => a.length > 0 && b.length > 0 && !hits(a, b);
const names_ = (words: readonly string[], p: Part) => hits([...p.things, ...p.who], words) > 0;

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
  // «… بس ما استلمت الثياب» said after it takes it back.
  const last = Math.max(...solid.filter((s) => names_(s.words, part)).map((s) => s.i)), of = about(part.text).filter((w) => !isHome(w));
  return !work.some((s) => s.kind === "not" && s.i > last && hits(of, s.words) > 0);
}

const CANNOT = /(?:^| )[وف]?(?:(?:مش|ما|مو|مب|موب) (?:[هحب]?ا?(?:قدر|روم|عرف)|ب?روم|يمديني|قادر|قادره|هقدر|فاضي|فاضيه)|مقدرش|ماقدرش|ماقدر|ماروم)/;
const AT_A_TIME = (s: string) => plain(s).split(" ").some((w) => WHEN.test(w) && !/^(?:من|بعد|قبل|الي|لحد|لغايه|ل|يوم)$/.test(w)) || /(?:^| )الساعه (?:\d|وحده|واحده|تنتين|اتنين|ثلاث|تلاته|اربع|خمس|ست|سبع|تمان|ثمان|تسع|عشر)/.test(plain(s));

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
): Array<{ row: AskRow; note: WorkNote }> {
  const work = workSaid(said), all = ALL_DONE.test(plain(said));
  if (!(all || work.length) || PRIVATE.test(plain(said)) || sensitiveTopic(said)) return [];
  const isHome = homeOf(names), mine = rows.filter((r) => r.to_user_id === who.by);
  const did = work.filter((s) => s.kind === "did"), cannot = work.filter((s) => s.kind === "not" && CANNOT.test(plain(s.raw)));
  const paid = work.reduce((sum, s) => sum + s.paid, 0), next = work.filter((s) => s.kind === "next" && AT_A_TIME(s.text)).map((s) => s.text).join("، ");
  const blocked = work.filter((s) => s.blocked);
  const open = work.filter((s) => s.blocked || (s.kind === "not" && !CANNOT.test(plain(s.raw)) && !FORGOT.test(plain(s.raw)) && blocked.some((b) => Math.abs(b.i - s.i) === 1)))
    .map((s) => s.text).join("، ");

  return rows.flatMap((row) => {
    const parts = partsOf(row.payload.question ?? "", names), asked = row.to_user_id === who.by;
    const whole = all && asked && mine.length === 1;
    const done = parts.flatMap((p, i) => whole || closes(work, p, asked, isHome) ? [i] : []);
    let cant: number[] = [];
    if (asked && cannot.length) {
      const words = cannot.flatMap((s) => s.words), named = parts.flatMap((p, i) => names_(words, p) ? [i] : []);
      cant = (named.length ? named : done.length ? parts.map((_, i) => i) : []).filter((i) => !done.includes(i));
    }
    // Asked, and working on it: part of it is paid or in the way, and nothing is closed.
    const working = asked && parts.some((p) => !clash(p.who, did.flatMap((s) => s.words).filter(isHome)) && did.some((s) => !s.went && names_(s.words, p)));
    if (!done.length && !cant.length && !working) return [];
    const note: WorkNote = { ...who };
    const text = quote(work) || (whole ? parts.map((p) => p.text).join("، ") : "");
    if (text) note.did = text;
    if (done.length) note.parts = done;
    if (cant.length) note.cant = cant;
    if (paid) note.paid = paid;
    if (open) note.open = open;
    if (next) note.next = next;
    return [{ row, note }];
  });
}

export interface Item { row: string; part: string; state: "done" | "yes" | "no" | "wait" }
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
    const done = new Set<number>();
    for (const n of row.payload.notes ?? []) {
      for (const i of n.cant ?? []) state[i] = "no";
      for (const i of n.parts ?? []) done.add(i);
      // What was in the way and is done now is not in the way.
      const now = about(n.did ?? "").filter(isThing);
      open = open.filter((o) => !hits(about(o.text).filter(isThing), now));
      if (n.open) open.push({ text: n.open, name: n.name });
      next = n.next ? [{ text: n.next, name: n.name }] : [];
      // One message may report on several rows: once is enough.
      if (n.did && !out.did.some((d) => d.by === n.by && d.text === n.did)) out.did.push({ text: n.did, name: n.name, by: n.by });
      if (n.paid && !out.paid.some((x) => x.by === n.by && x.at === n.at && x.amount === n.paid)) out.paid.push({ name: n.name, by: n.by, amount: n.paid, at: n.at });
    }
    for (const o of open) if (!out.open.some((x) => x.text === o.text)) out.open.push(o);
    for (const o of next) if (!out.next.some((x) => x.text === o.text)) out.next.push(o);
    parts.forEach((p, i) => all.push({ row: row.id, part: p.text, state: done.has(i) ? "done" : state[i] ?? "wait", p, to: row.to_user_id ?? "" }));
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

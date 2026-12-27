// What was done of what was asked, from people's own words: «شريت التمر والحلا ودفعت ٣٦٠ ريال، بس الخياط كان مقفل» leaves the
// clothes open, and «أنا استلمت الثياب الصبح» from somebody nobody asked closes them. Pure, and nothing is stored but what was said:
// the plan is read out of it every time, so it can't go stale. A yes is not a thing done.

import type { AskRow } from "./execAgentAsk.ts";
import { VERB } from "./familyOrders.ts";
import { about, agree, has, is, plain, PRIVATE, rawOf, SMALL, type Token, tokens, verdictOf, WHEN } from "./familyQuestion.ts";
import { normalizeDigits } from "./fastPath.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

/** One thing somebody said about a matter after it was asked. RLS: the asker and the asked read it, so only what may be passed on. */
export interface WorkNote { by: string; name: string; at: string; text: string }

// ── one message ──────────────────────────────────────────────────────────────────────────────────────────────────────
export interface Said {
  kind: "did" | "not" | "next";
  text: string;
  words: string[];
  paid: number;
  /** «مريت الخياط»: they were there, which is not the thing itself. */
  went: boolean;
}

const WENT = "رح|روح|مر[يه]|عد[يه]|نزل|طلع|خرج|رجع|وصل";
const PAST = "جب|جيب|يب|شر[يه]|اشتر[يه]|خد|اخد|خذ|اخذ|استلم|سلم|ود[يه]|كلم|اتصل|دق[يه]|دفع|سدد|حول|خلص|انه[يه]|جدد|عمل|سو[يه]|حجز|طلب|صلح|ركب|غير|شحن|طبع|بع|رسل|ارسل|دز[يه]|طرش|جهز|رتب|" +
  `نضف|نظف|غسل|طبخ|سخن|فتح|قفل|شغل|راجع|لغ[يه]|نقل|بدل|حط[يه]|شل|رم[يه]|عب[يه]|مل[يه]|قابل|حضر|صور|قدم|فحص|كشف|لحق|زر|دبر|شيك|${WENT}`;
const I = "(?:ت|نا)", IT = "(?:ها|هم|ه|لك|لكم|لها|له|لهم|هالك|هولك|هالكم)?";
/** «جبت», «دفعنا», «شريتها»: the speaker did it («دفعت» may be her, and that is as good). */
const I_DID = new RegExp(`^[وف]?(?:${PAST})${I}${IT}$`), I_WENT = new RegExp(`^[وف]?(?:${WENT})${I}${IT}$`);
/** «الفني جا ونظف», «تيتة خلصت», «الدوا وصل», «اتصلح». */
const IT_DID = is("[وف]?(?:خلص|خلصت|خلصوا|وصل|وصلت|وصلوا|جا|جه|جت|اجا|نظف|نضف|صلح|ركب|شيك|كشف|جاب|جابت|جابوا|استلم|استلموا|سلم|دفع|دفعوا|خذ|خد|اخد|اخذ|تم|تمت|ات(?:صلح|دفع|عمل|جاب|سلم|غسل|طبخ|نضف|نظف|ركب|فحص|جدد|حجز|اشتر)\\S{0,2}|انتهي|انتهت|انحل|انحلت)");
const NEGATED = new RegExp(`^[وف]?ما?(?:${PAST}|نسي|لقي|قدر|عرف)${I}(?:ها|هم|هو|و|ه)?ش$`), NOT = is("[وف]?(?:ما|مش|مو|مب|موب|لسه|بعدني|بعدنا)");
const IN_THE_WAY = has("[وف]?(?:نسيت|نسيتها|نسيته|مالقيت|مالقيتها|مالقيته|مقفل|مقفله|مقفول|قافل|قافله|مسكر|مسكره|مصكر|مصكره|ناقص|ناقصه|خلصان|خلصانه|اتاجل|تاجل|اتاجلت|مفيش|مافي|ماكو)");
const COMING = is("[وف]?(?:جاي|جايه|جايين|راجع|راجعه|طالع|طالعه|رايح|رايحه|نازل|نازله|[هحب]?[يتن]?(?:جي|يجي|وصل|رجع|كمل|خلص|عبي|ركب|سلم)\\S{0,3}|[هح]\\S{3,}|ب[اترن]\\S{2,}|بي\\S{2,})");
const BUT = is("[وف]?(?:بس|لكن|لاكن)"), THEN = is("و(?:الحين|الحينه|دلوقتي|دلوقت|بعدين|بعدها)"), BECAUSE = is("[وف]?(?:عشان|علشان|عشاني|لان\\S*|اصل|اصلي|بسبب)");
const LEAD_IN = is("تمام|خلاص|ابشر|ابشري|انا|احنا|ماشي|حاضر|اوكي|اوك|طيب|طب|الحمد|الحمدلله|لله|انشالله|ان|شا|الله|يمه|يبه|يما|ايوه|اه|زين|والله|توني|لحظه|علي|فكره");
const NUMBER = "(\\d[\\d,]*(?:\\.\\d+)?)", CURRENCY = "(?:جنيه|ج|ريال|درهم|دينار|د ?ك)";
const PAID = new RegExp(`(?:${NUMBER} ?${CURRENCY}(?= |$)|(?:^| )[وف]?(?:دفعت|دفعنا|دفع|سددت|كلفت|كلفني|كلفتني) (?:له |لهم )?${NUMBER}(?= |$))`, "g");
/** Not paid: what is in hand, what was, what will be. */
const NOT_PAID = /(?:^| )(?:من|من ال|معايا|معاي|معانا|معنا|باقي|فاضل|ناقص|محتاج|محتاجه|عايز|عايزه|عاوز|هدفع|هيكلف|هتكلف|بيكلف|سعره|بكام)(?: \S+)? ?$/;

function paidIn(text: string): number {
  const p = plain(normalizeDigits(text).replace(/(\d)[,٬](?=\d{3})/g, "$1")).replace(/(^| )(ال|ب)(?=\d)/g, "$1$2 ");
  let sum = 0;
  for (const m of p.matchAll(PAID)) if (!NOT_PAID.test(p.slice(0, m.index))) sum += Number((m[1] ?? m[2]).replace(/,/g, ""));
  return sum;
}

const didWord = (w: string) => I_DID.test(w) || IT_DID.test(w);
/** A message in its pieces, each a thing done, a thing not done, or what comes next. [] = it reports nothing. */
export function workSaid(said: string): Said[] {
  if (/[؟?]/.test(said) || said.length > 500) return [];
  const pieces: Token[][] = [[]], t = tokens(said).filter((x) => x.word);
  for (const [i, x] of t.entries()) {
    const last = pieces.at(-1)!, before = last.at(-1), next = t[i + 1]?.word ?? "", w = x.word;
    const opens = BUT.test(w) || THEN.test(w) || BECAUSE.test(w) ||
      (/^[وف]/.test(w) && w.length > 1 && (didWord(w) || NEGATED.test(w) || COMING.test(w) || NOT.test(w) || IN_THE_WAY.test(w))) ||
      (last.length > 1 && ((NOT.test(w) && didWord(next)) || NEGATED.test(w)));
    if (before && (/[،,.؛!\n]$/.test(before.raw) || opens) && !(last.length === 1 && BUT.test(before.word))) pieces.push([x]);
    else last.push(x);
  }
  return pieces.flatMap((c): Said[] => {
    if (BECAUSE.test(c[0]?.word ?? "")) return []; // why it was not done stays with them
    while (c.length > 1 && (BUT.test(c[0].word) || LEAD_IN.test(c[0].word) || c[0].word === "يا")) c.splice(0, c[0].word === "يا" ? 2 : 1);
    const w = c.map((x) => x.word), at = w.findIndex((x, i) => didWord(x) && !NOT.test(w[i - 1] ?? ""));
    const no = IN_THE_WAY.test(w.join(" ")) || w.some((x) => NEGATED.test(x)) || (at < 0 && w.some((x, i) => NOT.test(x) && i + 1 < w.length));
    const kind = no ? "not" : at >= 0 ? "did" : w.some((x) => COMING.test(x)) ? "next" : null;
    if (!kind) return [];
    // «توني اتذكرت اقول لكم انا شريت …»: from what they did on.
    const text = rawOf(kind === "did" && I_DID.test(w[at]) ? c.slice(at) : c).replace(/^[\s،,.]*[وف](?=\p{L}{2,}(?:[\s،,.]|$))/u, "").replace(/[\s،,.؛]+$/, "");
    return [{ kind, text, words: about(text), paid: kind === "did" ? paidIn(text) : 0, went: kind === "did" && w.every((x) => !didWord(x) || I_WENT.test(x)) }];
  });
}

/** «خلصتهم», «تم»: all of it, with no word of what. */
const ALL_DONE = /^(?:(?:تمام|خلاص|الحمد لله|الحمدلله|ايوه|اه|انا|ابشر|ابشري|يا \S+) )*(?:تم|تمت|اتعمل|اتعملت|(?:خلص|عمل|سوي|جب|شري|اشتري)(?:ت|نا)(?:ها|هم|ه|هالك|هولك)|خلصت|خلصنا)(?: (?:خلاص|كله|كلها|كلهم|كل حاجه|كل شي|الحمد لله|الحمدلله|والحمد لله|بدري|من بدري))*$/;

// ── one matter ───────────────────────────────────────────────────────────────────────────────────────────────────────
export interface Part {
  text: string;
  words: string[];
  /** «تروح المدرسة»: being there is all of it. */
  goes: boolean;
}
const GOES = is("روح|مر|عدي|نزل|طلع|خرج|رجع|وصل|جي|يجي");
const HERS = /^[وف]?ت\p{L}{2,}(?:ي|ين)(?:ها|هم|ه)?$/u;
const ASIDE = is("بسرعه|ضروري|حالا|فورا|جنيه|ريال|درهم|دينار|مين|فيكم|لو|ولو|فاضي|فاضيه|بدل|لازم|شغلتين|نخلص");

/** «تقدر تجيب التمر والحلا وتمر الخياط تاخذ الثياب؟» is three things, and one done leaves the others. */
export function partsOf(question: string, names: readonly string[] = []): Part[] {
  const home = new Set(names.flatMap((n) => plain(n).split(" "))), isHome = (w: string) => home.has(w) || home.has(w.replace(/^[ولبف]/, ""));
  const from = question.search(/[:：](?=\s)/) + 1; // «شغلتين: إبر الأنسولين ودفتر السيارة»
  const t = tokens(question.slice(from)).filter((x) => x.word && !is("تقدر|تقدري|تقدرين|تقدروا|تقدرون").test(x.word)), parts: Token[][] = [[]];
  for (const x of t) {
    const thing = /^و(?=.{3})/.test(x.word) && !VERB.test(x.word) && !HERS.test(x.word) && !isHome(x.word) && ![WHEN, SMALL, ASIDE].some((r) => r.test(x.word) || r.test(x.word.slice(1)));
    if (parts.at(-1)!.length && (VERB.exec(x.word)?.[1] === "و" || (HERS.test(x.word) && x.word.startsWith("و")) || thing)) parts.push([x]);
    else parts.at(-1)!.push(x);
  }
  return parts.map((c) => {
    if (c.length > 1 && /(?:هم|ها|ه)$/.test(VERB.exec(c.at(-1)!.word)?.[5] ?? "")) c.pop(); // «…، تخلصهم»
    const why = c.findIndex((x) => BECAUSE.test(x.word)), own = (why > 0 ? c.slice(0, why) : c).filter((x) => !VERB.test(x.word) && !HERS.test(x.word));
    const named = about(rawOf(own)).filter((w) => !ASIDE.test(w)), words = named.filter((w) => !isHome(w)), verbs = c.flatMap((x) => VERB.exec(x.word)?.[4] ?? []);
    return {
      text: rawOf(c).replace(/^و(?=\p{L}{3,})/u, "").replace(/[\s؟?.،,]+$/, ""), words: words.length ? words : named,
      goes: verbs.length > 0 && verbs.every((v) => GOES.test(v)),
    };
  });
}

/** Does [work] close [part]? Somebody who was not asked has to name all of it, or two words of it. */
function closes(work: readonly Said[], part: Part, asked: boolean): boolean {
  const did = work.filter((s) => s.kind === "did"), names = (list: readonly Said[]) => part.words.filter((w) => list.some((s) => s.words.some((x) => agree(x, w)))).length;
  const n = names(did);
  return n > 0 && names(did.filter((s) => !s.went || part.goes)) > 0 && (asked || n >= 2 || n === part.words.length);
}

/** The rows [said] reports on. [me] was asked, or did what somebody else was asked to do. A private message reports nothing. */
export function reportsOn(said: string, me: string, rows: readonly AskRow[], names: readonly string[] = []): AskRow[] {
  const work = workSaid(said), all = ALL_DONE.test(plain(said));
  if (!(all || work.some((s) => s.kind === "did")) || PRIVATE.test(plain(said)) || sensitiveTopic(said)) return [];
  const hit = rows.filter((r) => partsOf(r.payload.question ?? "", names).some((p) => closes(work, p, r.to_user_id === me)));
  const mine = rows.filter((r) => r.to_user_id === me);
  return hit.length || !all || mine.length !== 1 ? hit : mine;
}

export interface Standing {
  /** What is done, in the words of who did it. */
  did: Array<{ text: string; name: string; by: string }>;
  /** Parts nobody has done. [refused] = who was asked can't. */
  left: Array<{ part: string; refused: boolean }>;
  /** «قطعة الشاشة مش موجودة», «الفريون ناقص»: said on the way, and nobody has settled it since. */
  open: Array<{ text: string; name: string }>;
  /** «الفني جاي الساعة وحدة». */
  next: Array<{ text: string; name: string }>;
  paid: Array<{ name: string; by: string; amount: number; at: string }>;
}
const CANNOT = /(?:^| )[وف]?(?:(?:مش|ما|مو|مب|موب) (?:[هحب]?ا?(?:قدر|روم|عرف)|يمديني|قادر|قادره|هقدر|فاضي|فاضيه)|مقدرش|ماقدرش|ماقدر|(?:نسيت|ما ?نسيت) (?:ا?قول|اعلم|ا?بلغ))/;
const AT_A_TIME = (s: string) => plain(s).split(" ").some((w) => WHEN.test(w) && !/^(?:من|بعد|قبل|الي|لحد|لغايه|ل|يوم)$/.test(w)) || /(?:^| )الساعه (?:\d|وحده|واحده|تنتين|اتنين|ثلاث|تلاته|اربع|خمس|ست|سبع|تمان|ثمان|تسع|عشر)/.test(plain(s));

/** Where one question stands: its parts, what was said since, and what was paid. */
export function standing(row: AskRow, names: readonly string[] = []): Standing {
  const parts = partsOf(row.payload.question ?? "", names), out: Standing = { did: [], left: [], open: [], next: [], paid: [] }, done = new Set<Part>();
  for (const n of row.payload.notes ?? []) {
    const work = workSaid(n.text), did = work.filter((s) => s.kind === "did"), all = ALL_DONE.test(plain(n.text));
    for (const p of parts) if (all || closes(work, p, n.by === row.to_user_id)) done.add(p);
    // What was in the way and is done now is not in the way.
    out.open = out.open.filter((o) => !did.some((s) => about(o.text).some((w) => s.words.some((x) => agree(x, w)))));
    for (const s of work) {
      if (s.kind === "did" && about(s.text).length > (s.paid ? 1 : 0) && !(s.went && did.length > 1)) out.did.push({ text: s.text, name: n.name, by: n.by });
      if (s.kind === "not" && s.words.length && !CANNOT.test(plain(s.text))) out.open.push({ text: s.text, name: n.name });
    }
    if (all && !did.some((s) => about(s.text).length)) out.did.push({ text: parts.map((p) => p.text).join("، "), name: n.name, by: n.by });
    const paid = work.reduce((sum, s) => sum + s.paid, 0);
    if (paid) out.paid.push({ name: n.name, by: n.by, amount: paid, at: n.at });
    // The last word on what comes next is the one that holds.
    if (work.length) out.next = work.filter((s) => s.kind === "next" && AT_A_TIME(s.text)).map((s) => ({ text: s.text, name: n.name }));
  }
  const last = row.payload.notes?.findLast((n) => n.by === row.to_user_id)?.text ?? row.payload.answer ?? "", refused = verdictOf(last) === "no";
  for (const p of parts) if (!done.has(p)) out.left.push({ part: p.text, refused });
  return out;
}

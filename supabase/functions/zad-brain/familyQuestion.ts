// A question to a relative, and their own words back to the one who asked (production exam, 26 Dec: «هسأل هالة ومريم» and nobody
// was asked; هالة answered, and Zad offered to move her own appointment). Pure: what was said, what it answers, and what may be
// passed on. The turn itself is familyQuestionTurn.ts. Neither file calls a model.
//
// A wrong match here tells one relative what another said about something else, so the bar is high: in doubt it is null, and the
// model takes the message as before.

import { type FamilyPartner, isQuestion, resolvePartner, toSeveral } from "../_shared/familyRelay.ts";
import { kinRelation, resolveKin } from "../_shared/kinship.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { fold, normalizeDigits, parseFastPath, SECOND_ORDER } from "./fastPath.ts";
import { scamMessage, transferRequest } from "./moneySafety.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

/** One spelling per letter, digits as 12, no punctuation. \b never matches Arabic, so words are cut on spaces. */
export const plain = (s: string): string =>
  fold(normalizeDigits(s)).replace(/\u0307/g, "").replace(/[^\p{L}\p{N}\s]/gu, " ").replace(/ء(?=\s|$)/g, "").replace(/\s+/g, " ").trim();
export const is = (list: string) => new RegExp(`^(?:${list})$`);
export const has = (list: string) => new RegExp(`(?:^|\\s)(?:${list})(?=\\s|$)`);

export const joinNames = (names: readonly string[]): string => names.join(" و");
export const asked = (text: string) => `${text.trim().replace(/[\s.،,!؟?]+$/, "")}؟`;
const cut = (text: string) => text.length > 90 ? `${text.slice(0, 90)}…` : text;

// ── Who is who at home ───────────────────────────────────────────────────────────────────────────────────────────────

/** [id] null = a name at home with no account. «?» = a relative Zad can't tell which: the relay asks. */
export interface Person { name: string; id: string | null }
export type Book = (phrase: string) => Person["id"] | undefined;

const TITLE = is("ماما|بابا|تيتا|تيته|جدو|خالتو|خالتي|عمتو|عمتي|خالو|خالي|عمو|عمي|طنط|عم|خال|ابله|استاذ|استاذه|حاج|حاجه|الحاج|الحاجه|اختي|اخويا|ابني|بنتي|مراتي|جوزي");

/** Looks a plain phrase up among the family and the names at home with no account. undefined = nobody. */
export function nameBook(
  partners: readonly FamilyPartner[], people: ReadonlyArray<{ name: string; relation: string | null }>, speakerRole: string | null,
): Book {
  const book: Book = (phrase) => {
    if (!phrase) return undefined;
    const same = partners.filter((p) => [p.alias, p.label, ...(p.aliases ?? [])].some((n) => n && plain(n) === phrase));
    if (same.length) return same.length > 1 ? "?" : same[0].userId;
    if (people.some((p) => plain(p.name) === phrase)) return null;
    // resolvePartner reads any one known word of a longer phrase as the person («هالة هتيجي»), so it gets single words only.
    const [first, second, more] = phrase.split(" ");
    if (second) return !more && TITLE.test(first) ? book(second) : undefined;
    const found = resolvePartner(partners, phrase, speakerRole);
    if (found.kind === "ok") return found.partner.userId;
    if (found.kind === "ambiguous") return "?";
    if (resolveKin(phrase, people.map((p) => ({ ...p, userId: "" })), speakerRole).kind === "ok") return null;
    return kinRelation(phrase) ? "?" : undefined;
  };
  return book;
}

export interface Token { raw: string; word: string }
export const tokens = (text: string): Token[] => text.trim().split(/\s+/).map((raw) => ({ raw, word: plain(raw) }));
export const rawOf = (list: readonly Token[]) => list.map((t) => t.raw).join(" ");
/** A name as it was typed, without the marks around it («لـهالة،» after its «ل» is «هالة»). */
const nameOf = (raw: string) => raw.replace(/^[^\p{L}\p{N}]*ـ*|[^\p{L}\p{M}\p{N}]+$/gu, "");

/** The person at [i]: up to three words, the longest first. [lam] = «لهالة», «للعيلة». [joined] = «ومريم». */
export function personAt(t: readonly Token[], i: number, book: Book, lam: boolean, joined: boolean): { person: Person; next: number } | null {
  for (let n = Math.min(3, t.length - i); n > 0; n--) {
    const first = t[i], rest = t.slice(i + 1, i + n);
    const cuts = [0, ...(joined && first.word.startsWith("و") ? [1] : [])].flatMap((c) => lam && first.word[c] === "ل" ? [c + 1] : lam && !joined ? [] : [c]);
    for (const c of cuts) {
      const id = book([first.word.slice(c), ...rest.map((x) => x.word)].join(" "));
      if (id !== undefined) return { person: { id, name: nameOf([first.raw.slice(c), ...rest.map((x) => x.raw)].join(" ")) }, next: i + n };
    }
  }
  return null;
}

/** «هالة ومريم، ماما نادية»: the names from [i], and where they end. null = the list holds somebody unknown. */
export function peopleAt(t: readonly Token[], i: number, book: Book, lam: boolean): { people: Person[]; next: number } | null {
  const people: Person[] = [];
  for (let at = personAt(t, i, book, lam, false); at; ) {
    people.push(at.person);
    i = at.next;
    if (t[i]?.word === "و" || t[i]?.word === "") i++;
    const comma = /[،,]$/.test(t[i - 1].raw), and = t[i]?.word.startsWith("و") || t[i - 1].word === "و";
    at = t[i] && (comma || and) ? personAt(t, i, book, false, true) ?? (lam ? personAt(t, i, book, true, true) : null) : null;
    // «هالة وسمير» with no سمير at home is not one question to هالة. «هالة وصلت؟» is.
    if (!at && and && !/^و(?:صل|اخد|اقف|قت|رق|اجب|لا(?=$))/.test(t[i]?.word ?? "")) return null;
  }
  return { people, next: i };
}

// ── «اسأل هالة ومريم مين فيهم تقدر…» ─────────────────────────────────────────────────────────────────────────────────

export const ASK_VERB = is("و?ف?(?:اسال|اسالي|تسال|تسالي)"), LOOK_VERB = is("و?(?:شوف|شوفي|شوفلي|كلم|كلمي|تشوف|تشوفي|تكلم|تكلمي)");
export const TELL_VERB = is("و?(?:قول|قولي|قل|ابعت|ابعتي|ابعث|ارسل|ارسلي|بلغ|بلغي|خبر|خبري|تقول|تقولي|تبعت|تبعتي|تبلغ|تبلغي)");
export const NO_LAM = is("و?ت?(?:بلغ|بلغي|خبر|خبري)");
const POLITE = is("طب|طيب|بقولك|معلش|زاد|يازاد|يا زاد|ممكن|ياريت|يا ريت|لو سمحت|لو سمحتي|من فضلك|عايزك|عايزاك|عاوزك|عاوزاك|ابيك|ابغاك");
/** «شوف هالة فاضية»: a question once Zad was told to look, and enough of one alone. */
const LOOKED_AT = is("فاضي|فاضيه|موجود|موجوده|مشغول|مشغوله|محتاج|محتاجه|عايز|عايزه|عاوز|عاوزه|خلص|خلصت|وصل|وصلت|راجع|راجعه|صحي|صحيت|فين|[هح][تي]\\S{2,}");
/** «… وقولي ردها»: what Zad should do with the answer, not part of the question. «… وقولي لمريم …» is a second order and stays. */
export const THEN_TELL_ME =
  /[\s،,]+و(?:قول(?:ّ?ي|لي|ولي|يلي|\s+لي)|عرّ?ف(?:ني|يني)|بلّ?غ(?:ني|يني)|خبّ?ر(?:ني|يني)|رد(?:ي)? عليا)(?:\s+(?:ال)?(?:رد(?:ها|هم|ه|ت|وا)?|قال(?:ت|وا)?|هي|هم|هو|لما|أول|اول|على|بعد|بسرعة)(?:\s.*)?)?[\s.؟?!]*$/u;

const HIS_VERB = /^([هحب]?)ي((?:قدر|عرف|رجع|جي|يجي|وصل|روح|جيب|ستن|خلص|عمل|كون|بق|حب|حتاج|شتر|ساعد|اخد|سافر|صح|نام|اكل|حضر|خرج|نزل|فض|قابل|شوف|كلم|ود)\p{L}{0,3})$/u;
const HIS_THING: Record<string, string> = { "عنده": "عندك", "عندها": "عندك", "معاه": "معاك", "معاها": "معاك", "وراه": "وراك", "وراها": "وراك" };

/** What the relative reads. The asker's words, said to them: «هيرجع امتى» is «هترجع امتى؟», and «مين فيهم» is «مين فيكم». */
function toThem(rest: string, several: boolean): string | null {
  const t = tokens(rest.replace(/^[\s،,:;-]+/, "").replace(THEN_TELL_ME, "")).filter((x) => x.word || x.raw === "؟");
  while (t.length && is("لو|اذا|هل|ان|اني|هو|هي").test(t[0].word)) t.shift();
  if (!t.length || (t.length === 1 && !LOOKED_AT.test(t[0].word)) || is("عن|علي|عقل").test(t[0].word)) return null;
  for (let i = is("امتي|ليه|ازاي|فين").test(t[0].word) ? 1 : 0; i < t.length; i++) {
    const verb = HIS_VERB.exec(t[i].word), thing = !several && HIS_THING[t[i].word];
    if (thing) t[i].raw = thing;
    else if (verb) t[i].raw = t[i].raw.replace("ي", "ت");
    else break;
  }
  return asked(several ? toSeveral(rawOf(t)) : rawOf(t));
}

/** Where the sentence starts after «ممكن», «يا زاد», «لو سمحت»… */
function startOf(t: readonly Token[]): number {
  let start = 0;
  for (let n = 2; n > 0; n = POLITE.test(t.slice(start, start + n).map((x) => x.word).join(" ")) ? (start += n, 2) : n - 1);
  return start;
}

export interface FamilyAsk { to: Person[]; group: string | null; text: string; reminder?: boolean; about?: string }

/**
 * «اسأل/شوف/كلم <names> …» and «قول/ابعت ل<names> … ؟», or null: the model takes it. [anywhere] = also in the middle of the
 * message («الفني جاي الاتنين، اسأل هالة…»), with what was said before it kept in the question.
 */
export function readAsk(said: string, book: Book, groupOf: (to: string) => string | null, anywhere = false): FamilyAsk | null {
  if (said.length > 400 || scamMessage(said) || transferRequest(said)) return null;
  const t = tokens(said), start = startOf(t);
  const isVerb = (w: string) => ASK_VERB.test(w) || LOOK_VERB.test(w) || TELL_VERB.test(w);
  const verbs = anywhere ? t.map((_, i) => i).filter((i) => i >= start && isVerb(t[i].word)) : isVerb(t[start]?.word ?? "") ? [start] : [];
  for (const v of verbs) {
    const verb = t[v].word, tell = TELL_VERB.test(verb), lam = tell && !NO_LAM.test(verb);
    let i = v + 1;
    if (tell && t[i]?.word === "رساله") i++;
    let to: Person[] = [], group: string | null = null;
    for (let n = 3; n > 0 && !group; n--) {
      const phrase = rawOf(t.slice(i, i + n)).replace(/[،,]+$/, "");
      if ((!lam || phrase.startsWith("ل")) && groupOf(phrase)) (group = phrase.replace(/^لل/, "ال").replace(/^ل(?=كل)/, ""), i += n);
    }
    if (!group) {
      const found = peopleAt(t, i, book, lam);
      if (!found?.people.length) continue;
      ({ people: to, next: i } = found);
    }
    if (tell && t[i]?.word === "رساله") i++;
    const rest = rawOf(t.slice(i)), several = !!group || to.length > 1;
    // «مين يقدر يوصل ماما؟ اسأل هالة ومريم»: the question came first, in full.
    const earlier = rawOf(t.slice(start, v)).trim();
    if (ASK_VERB.test(verb) && !plain(rest.replace(THEN_TELL_ME, "")) && /^[^؟?]+[؟?]$/.test(earlier)) {
      return { to, group, text: several ? toYou(earlier) : earlier };
    }
    const text = toThem(rest, several);
    const whole = plain(rest.replace(THEN_TELL_ME, ""));
    if (!text || SECOND_ORDER.test(whole) || has("و(?:اسال|اسالي|قولها|قوله|ابعتي|كلم|كلمي)").test(whole)) continue;
    if (!ASK_VERB.test(verb) && !isQuestion(rest) && !(LOOK_VERB.test(verb) && LOOKED_AT.test(plain(rest).split(" ")[0]))) continue;
    const before = rawOf(t.slice(start, v)).replace(/[\s،,.]+و?$/, "");
    return { to, group, text: before ? `${before}، ${text}` : text };
  }
  return null;
}
const toYou = (q: string) => q.replace(/(?<!\p{L})في(?:نا|هم)(?!\p{L})/gu, "فيكم").replace(/(?<!\p{L})مننا(?!\p{L})/gu, "منكم");
/** The order comes after its question. */
export const askedFirst = (said: string): boolean => /[؟?]\s*(?:طب\s+|ممكن\s+)?ت?[اأ]?س[أا]لي?\s/.test(said);
/** Worth reading who is at home for. */
export function mayAsk(said: string): boolean {
  const t = tokens(said), verb = t[startOf(t)]?.word ?? "";
  if (ASK_VERB.test(verb) || askedFirst(said)) return true;
  return LOOK_VERB.test(verb) ? isQuestion(said) || t.some((x) => LOOKED_AT.test(x.word)) : TELL_VERB.test(verb) && isQuestion(said);
}

// ── What is an answer ────────────────────────────────────────────────────────────────────────────────────────────────

const YES = "اه|اها|ايوه|ايوا|اي|نعم|تمام|ماشي|حاضر|اكيد|طبعا|اوك|اوكي|ok|okay|yes|evet|tamam|موافق|موافقه|ابشر|ابشري|زين";
/** «not», in the words of each country. */
const NOT = "مش|مو|مب|موب|مهوب|ما|ماني|مانيب|منيب";
const NO = `لا|لاء|no|نو|${NOT}|مقدرش|ماقدرش|مااقدرش|ماقدر|مابقدر|ماروم|مابروم|مينفعش|ماينفعش|للاسف|اسف|اسفه|[ابم]عتذر|معتذره|صعب|صعبه|مستحيل|معرفش|ماعرفش|مدري|مادري|مبقدرش?|مشغول|مشغوله`;
const CAN = "[هحب]?ا?قدر|[هحب]?نقدر|[ب]?[ان]?روم|يمديني|قادر|قادره|ممكن|ينفع|فاضي|فاضيه|متفرغ|متفرغه|موجود|موجوده|متاح|متاحه|[هح]ا?كون|بكون|[هح]ا?بقي|[هح]ا?فضي|[هح]ا?حاول|يمكن|احتمال|غالبا";
/** An answer without what is only manner: «يا حبيبتي» goes, «إن شاء الله» and «فالك طيب» are a yes. */
const answerOf = (s: string): string =>
  plain(s).replace(/(?:ان ?شا|باذن) ?ا?لله|فا?ل[كج] طيب|من عيوني|علي راسي/g, "اكيد").replace(/[هح]ا?عمل اللي قو?لت\S*(?: عليه)?/g, "اكيد")
    .replace(/(^| )يا (?!ريت)\S+/g, "$1").replace(/^(?:انا |احنا )?(?:في|ف) (?:السكه|الطريق) و?/, "").replace(/\s+/g, " ").trim();
const STARTS = is(`${YES}|${NO}|${CAN}`);
/** The same words in another person, and «عارف»: they say how it is, not what it is about. */
const ABILITY = is(`${YES}|${NO}|${CAN}|[هحب]?[اتين]?(?:قدر|عرف)(?:ي|ين|وا|و|ون)?|فاضيين|موجودين|مشغولين|عارف|عارفه|متاكد|متاكده`);
export const FILLER = is("انا|احنا|والله|طب|طيب|بص|بصي|معلش|هو|هي|صراحه|الصراحه|بصراحه|زاد|يا|خلاص|بجد|السموحه|سموحه|عذرا|اعذرني|اعذريني|سامحني|سامحيني|عادي|ما?تقلق\\S*");
export const WHEN = /^[وفبل]{0,2}(?:ال|لل)?(?:\d{1,4}|يوم|يومين|ايام|سبت|حد|احد|اتنين|اثنين|تلات|ثلاثا|اربع|اربعا|خميس|جمعه|نهارده|بكره|بكرا|باجر|باكر|غدا|ليله|بعد|بعدها|قبل|قبلها|ساعه|ساعتين|صبح|ضهر|ظهر|عصر|مغرب|عشا|ليل|بليل|فجر|مسا|نص|ربع|تلت|اسبوع|شهر|جاي|جايه|دلوقتي|دلوقت|حين|لحد|لغايه|من|الي|ل)$/;
export const SMALL = is(
  "[وف]?(?:في|علي|عن|مع|انا|انت|انتي|انتو|احنا|هو|هي|هم|ده|دي|دول|دا|اللي|ان|اني|انه|انها|اننا|لو|اذا|بس|كمان|برضه|برضو|خلاص|يا|زاد|او|لا|لكن|كل|كده|مين|ايه|ليه|فين|ازاي|امتي|كام|هل|حاجه|شي|شويه|" +
    "فيكم|فينا|فيهم|فيه|منكم|مننا|منهم|منه|عندي|عندك|عنده|عندها|عندكم|عندنا|معايا|معاك|معاه|معاها|ليا|ليك|لي|لك|له|لها|كان|كنت|كانت|[هح]?[ايتن]?(?:كون|بقي)(?:ي|وا)?|عشان|علشان|لان|والله|تاني|خالص|اوي|جدا|فعلا|بتاع(?:ي|ك|ه|ها|نا|كم|هم)?|بتاعت(?:ي|ك|ه|ها|نا|كم|هم)?|مال(?:ي|ك|ه|ها|نا)|حقي)",
);
/** After «لا» or «مش هقدر»: the reason or another offer, still the same answer. */
const REASON = is(
  "[وف]?(?:عشان|علشان|عشاني|لان|لاني|لاننا|اصل|اصلي|بسبب|عندي|عندنا|ورايا|ورانا|مسافر|مسافره|بره|برا|تعبان|تعبانه|نايم|نايمه|راجع|راجعه|خارج|خارجه|رايح|رايحه|جاي|جايه|(?:ال)?شغل|شغلي|(?:ال|ب)?دوام|ب?دوامي|" +
    "طلع|طلعلي|طالع|جالي|جاني|مضطر|مضطره|مرتبط|مرتبطه|خليه|خليها|خلوه|خلوها|نخليه|نخليها|الاحسن|الافضل)",
);
/** «ما أروم أسوق اليوم» to «تقدر توصلنا؟»: another word for the same trip. */
const TRIP = /^[هحب]?[انتي]?(?:وصل|ودي|سوق|روح|جي|يجي|يي|نزل|طلع|مر|عدي|لحق)(?:ك|كم|ها|ه|هم|نا|ج)?$/;

/** Every shape a word may take around its root: «تستنيه»، «هستنى»، «الفني». Two words agree when one shape is the same. */
function shapes(word: string): Set<string> {
  const w = /^[هحب]?[اتين]{1,2}ج(?:ي|وا?)$/.test(word) ? "ييجي" : word; // «آجي/تيجي/هنيجي»
  const bare = [w, w.replace(/^[وفبك]?(?:ال|لل)/, "")];
  const roots = [...bare, ...bare.map((b) => b.replace(/^(?:[وف]?[هحب]?[اتين]|[وفهحبل]|م(?=ست))/, ""))];
  const ends = roots.flatMap((r) => [r, r === "تمرين" ? r : r.replace(/(?:ها|هم|كم|ني|نا|وا|ين|ات|ون|تي|ك|ه|ت)$/, "")]);
  return new Set([...ends, ...ends.map((e) => e.replace(/[ايوه]$/, ""))].filter((s) => s.length >= 3));
}
export const about = (text: string): string[] =>
  [...new Set(plain(text).split(" "))].filter((w) => w.length >= 3 && !WHEN.test(w) && !SMALL.test(w) && !ABILITY.test(w));
export const agree = (a: string, b: string): boolean => {
  const other = shapes(b);
  return [...shapes(a)].some((s) => other.has(s));
};
/** The words of [text] that [question] is about too. */
const shared = (text: string, question: string): string[] => {
  const q = about(question);
  return about(text).filter((w) => q.some((x) => agree(w, x)));
};
/** «الاثنين»، «الاتنين»، «لاتنين»: one spelling. */
const oneDay = (w: string) => w.replace(/^[وفبل]{0,2}(?=\d|ال)/, "").replace(/^لل|^ال/, "").replace(/ث/g, "ت").replace(/^ا/, "").replace(/(?<=.{2})[اه]$/, "");
const whens = (text: string) => plain(text).split(" ").filter((w) => WHEN.test(w) && !/^(?:من|بعد|قبل|الي|لحد|لغايه|ل|حد|يوم)$/.test(w)).map(oneDay);
const DAYS = is("سبت|حد|تنين|تلات|ربع|خميس|جمع|نهارد|بكر|غد");
const days = (text: string) => whens(text).filter((w) => DAYS.test(w));

/** The same thing asked twice: the same words, or two of them, and not about two different days. */
export function sameMatter(a: string, b: string): boolean {
  if (plain(a) === plain(b)) return true;
  const [da, db] = [days(a), days(b)];
  if (da.length && db.length && !da.some((d) => db.includes(d))) return false;
  if (shared(a, b).length >= 2) return true;
  // «فاضية يوم الأربعاء؟» and «فاضية الأربعاء الساعة ١؟» are about nothing but the time.
  const [wa, wb] = [whens(a), whens(b)];
  return !about(a).length && !about(b).length && da.length > 0 && (wa.every((w) => wb.includes(w)) || wb.every((w) => wa.includes(w)));
}

export const ZAD_VERB = has(
  "[وف]?(?:سجل|سجلي|ضيف|ضيفي|ضف|اضف|زود|زودي|فكرني|فكريني|ذكرني|ذكريني|نبهني|نبهيني|صحيني|امسح|امسحي|احذف|احذفي|شيل|شيلي|احجز|احجزي|احسب|احسبي|رتب|رتبي|الغي|اكتب|اكتبي|احفظ|احفظي|افتكر|افتكري|اسال|اسالي)",
);
export const LEADS_WITH_ORDER = /^(?:شوف|شوفي|قول|قولي|قوليلي|ابعت|ابعتي|بلغ|بلغي|اعمل|اعملي|هات|هاتي|غير|غيري|عدل|عدلي|اجل|اجلي|انقل|انقلي|كلم|كلمي|خلي|شغل|دور|دوري|وقف|رجع|حط|حطي|اقترح|ساعدني|وريني|اديني|عايز|عايزه|عاوز|عاوزه|محتاج|محتاجه)(?=\s|$)/;
const ASKS_ZAD = /^(?:ممكن|ينفع|تقدر|تقدري)\s+ت\S{2,}/;
export const QUESTION_WORD = has("مين|امتي|متي|فين|وين|ليه|ليش|ازاي|كيف|كام|كم|بكام|هل|ايه|وش|ايش|شنو|شو");
const NOT_SURE = has("يمكن|احتمال|غالبا|معرفش|ماعرفش|مدري|مادري|(?:مش|مو|مب) (?:عارف|عارفه|متاكد|متاكده|اكيد)|ما (?:اعرف|ادري)|[هحب]ا?حاول");
const LATER = has("هقولك|هقوللك|[هب]?رد علي[كج]|بعدين|[هب]شوف|[هب]فكر|لسه مش عارف|لسه مش عارفه");
export const SPENT = /جنيه|ريال|درهم|دينار|^(?:صرفت|دفعت|اشتريت|جبت|سجل)/;

/** An order or a question to Zad, or «هقولك بعدين»: never an answer to somebody else. */
export function forZad(said: string): boolean {
  // «… من ١٢ ونص، ينفع؟» still answers.
  const text = said.replace(/[\s،,]+(?:ينفع|ماشي|تمام|اوك|أوك|كويس|موافق|موافقة)\s*[؟?]+\s*$/, "");
  const p = plain(text), fast = parseFastPath(text);
  // «هقدر بعد ١٥» reads like an item and its price; the first word says it is not.
  if (fast && fast.kind !== "relay" && (!/^log_/.test(fast.kind) || SPENT.test(p) || !STARTS.test(p.split(" ")[0]))) return true;
  // «ماتقولش لحد ليه» at the end asks Zad nothing.
  const qText = p.replace(/(?:^|\s)[وف]?(?:ما ?|م|لا )ت(?:قول|عرف|علم|حك|بلغ|خبر)\S*(?: \S+){0,3} (?:ليه|ليش)\s*$/, "");
  return ZAD_VERB.test(p) || LEADS_WITH_ORDER.test(p) || ASKS_ZAD.test(p) || LATER.test(p) || /[؟?]/.test(text) || (QUESTION_WORD.test(qText) && !NOT_SURE.test(p));
}

/** «قول لكريم إني مش هقدر» and «قوله لا»: the words for the asker. null = it is not said to one who asked. */
function toldTo(said: string, open: readonly AskRow[]): { words: string; rows: readonly AskRow[]; named: boolean } | null {
  const t = tokens(said), at = (i: number) => t[i]?.word ?? "";
  let i = 0, rows = open, named = false;
  if (is("و?(?:قوله|قولها|قوليله|قوليلها|بلغه|بلغها|بلغيه|بلغيها)").test(at(0))) i = 1;
  else if (is("و?(?:قول|قولي|بلغ|بلغي|رد|ردي|خبر|خبري)").test(at(0))) {
    if (is("له|لها|عليه|عليها").test(at(1))) i = 2;
    else {
      const from = at(1) === "علي" ? 2 : 1, rest = `${t.slice(from).map((x) => x.word).join(" ")} `;
      rows = open.filter((r) => [r.payload.from_alias ?? ""].some((n) => n && (rest.startsWith(`${plain(n)} `) || rest.startsWith(`ل${plain(n)} `))));
      if (!rows.length) return null;
      named = true;
      i = from + plain(rows[0].payload.from_alias!).split(" ").length;
    }
  } else return null;
  if (is("ان|اني|انه|انها|اننا").test(at(i))) i++;
  return i < t.length ? { words: rawOf(t.slice(i)), rows, named } : null;
}

/** «قول لكريم إني …» about [row]: they order it said, so they let their words go. */
export const ordersIt = (said: string, row: AskRow): boolean => toldTo(said, [row]) !== null;

/** [sure] false = little ties it to the question ([on], maybe nothing: «اه»), so what Zad said last decides (answersIt). [told] = «قول له …». */
export interface AnswerMatch { row: AskRow; words: string; on: string[]; sure: boolean; told: boolean }

export const GENERIC_HEAD = is("(?:ال)?(?:فاتوره|فواتير|قسط|اقساط|اشتراك|ايجار|دكتور|دكتوره|طبيب|عياده|مستشفي|مستوصف|مشوار|ميعاد|موعد)");
const PAY_HEAD = is("(?:ال)?(?:فاتوره|فواتير|قسط|اقساط|اشتراك|ايجار)");
const PAY_VERB_WORD = is("(?:[وف]?[هحب]?[اتين]?)(?:دفع|سدد|حاسب)(?:ت|نا|ها|هم|ه)?");
const HOW_PAID = is("(?:ب|من|في)?(?:ال)?(?:كاش|نقدي|فيزا|كارت|بطاقه|محفظه|تطبيق|ابلكيشن|بنك|انستاباي|فوري|تحويل|اونلاين|فلوس|مبلغ)");
/** «دفعت فاتورة الكهربا» must not answer «تقدر تدفع فاتورة الميه؟» when both name a different bill. */
function clashesSpecific(words: string, question: string): boolean {
  const isPay = (w: string) => PAY_HEAD.test(w) || PAY_VERB_WORD.test(w);
  const ws = about(words), qs = about(question);
  if (!ws.some(isPay) || !qs.some(isPay)) return false;
  // «كاش», «بالفيزا», «من التطبيق» say how it was paid, not which bill.
  const wSpec = ws.filter((w) => !isPay(w) && !HOW_PAID.test(w)), qSpec = qs.filter((w) => !isPay(w));
  return wSpec.length > 0 && qSpec.length > 0 && !wSpec.some((w) => qSpec.some((x) => agree(w, x)));
}

/** Which open question a message answers, or null. [quoted] = the message it replies to, when the app says so (Telegram). */
export function matchAnswer(said: string, open: readonly AskRow[], quoted: string | null = null): AnswerMatch | null {
  if (!open.length) return null;
  const told = toldTo(said, open), words = told?.words ?? said.trim();
  if (forZad(words)) return null;
  const replied = quoted ? open.find((r) => plain(quoted).includes(plain(r.payload.question ?? "").slice(0, 60))) : undefined;
  if (replied) return { row: replied, words, on: [], sure: true, told: !!told };
  const when = whens(words);
  const [best] = (told?.rows ?? open)
    .map((row) => ({ row, common: shared(words, row.payload.question ?? ""), when: whens(row.payload.question ?? "").filter((w) => when.includes(w)) }))
    .sort((a, b) => b.common.length - a.common.length || b.when.length - a.when.length || Date.parse(b.row.created_at) - Date.parse(a.row.created_at));
  if (clashesSpecific(words, best.row.payload.question ?? "")) return null;
  const match = (sure: boolean): AnswerMatch => ({ row: best.row, words, on: [...best.common, ...best.when], sure: sure || !!told?.named, told: !!told });
  if (best.common.length >= 2) return match(true);
  const t = answerOf(words).split(" ");
  while (t.length > 1 && FILLER.test(t[0])) t.shift();
  const only = (...kinds: RegExp[]) => t.every((w) => kinds.some((k) => k.test(w)));
  // «هستنى الفني»: the question's own verb in the first person starts an answer like «اه» does; «على ٨ كده» answers «امتى».
  // The very word of the question is its noun: «الدوا ده ينفع للحامل» is not an answer to «تقدر تجيب الدوا؟».
  const noun = (w: string) => w.replace(/^(?:[وفبل]?ال|لل)/, ""), asks = plain(best.row.payload.question ?? "").split(" ").map(noun);
  const starts = STARTS.test(t[0]) || (/^(?:[هحب]?[ان]|[هح])/.test(t[0]) && best.common.includes(t[0]) && !asks.includes(noun(t[0]))) ||
    (has("امتي|متي|كام|كم").test(plain(best.row.payload.question ?? "")) && when.length > 0 && only(WHEN, SMALL, ABILITY));
  if (!starts || quoted) return null;
  if (best.common.length) return match(false);
  // «مش هقدر أدفع القسط» is about something else; «مش هقدر، عندي امتحان» is not.
  const known = (w: string) => ABILITY.test(w) || SMALL.test(w) || WHEN.test(w) || FILLER.test(w);
  const at = t.findIndex((w, i) => i > 0 && (REASON.test(w) || !known(w))), next = t[at], then = t[at + 1];
  if (!next || REASON.test(next)) return match(false);
  return TRIP.test(next) && asks.some((w) => TRIP.test(w)) && (!then || known(then)) ? match(false) : null;
}

/** Zad's own question of a moment ago has the better claim to «آه», and to «لا مش هقدر الاتنين» when it was about that day too. */
export function answersIt({ row, on, sure }: AnswerMatch, last: { text: string; at?: string } | null, nowMs: number): boolean {
  if (sure || !last || plain(last.text).includes(plain(row.payload.question ?? "").slice(0, 60))) return true;
  const at = Date.parse(last.at ?? "");
  if (/[؟?]/.test(last.text) && !(nowMs - at > 30 * 60_000)) {
    const mine = [...plain(last.text).split(" "), ...whens(last.text)];
    return on.length > 0 && !on.some((w) => mine.some((m) => m === w || agree(m, w)));
  }
  return on.length > 0 || at < Date.parse(row.created_at); // «آه» alone: Zad said something since, or nobody knows when
}

// ── What may be passed on ────────────────────────────────────────────────────────────────────────────────────────────

export const PRIVATE = new RegExp(
  "(?:^|\\s)[وف]?(?:(?:ما ?|م|لا )ت(?:قول|عرف|علم(?!ت)|حك|بلغ|جيب|طر|خبر|فتن|ذكر)\\S*|(?:ما ?|م)حدش? (?:يعرف|يدري)|(?:حد|احد) (?:يعرف|يدري)|سر|سري|سرا|" +
    "بين[ين]? وبين[كج]|بيني وبين[كج]|بينا|بيننا|(?:من غير|بدون) ما (?:يعرف|تعرف|تقول|حد|احد|يدري|يدرون)|" +
    "(?:مش|مو|مب|ما|م|لا) ?(?:عايز|عاوز|حابب|حاب|ابي|ابغي|ابغا|ابا|اريد|ودي)(?:ها|هم|ه)?(?: \\S+){0,4} [يت](?:عرف\\S*|در(?:ي|و|وا|ون)|علم\\S*|سمع\\S*))(?=\\s|$)",
);
const AGREED_COMING = "بيي|بيجي|جاي|هيجي|هييجي";
const REFUSES = has(
  `لا|no(?! (?:problem|worries|issue))|nope|cant|can t|cannot|won ?t(?! (?:forget|be late|be long|miss|let))|hayır|hayir|olmaz|maalesef|yapamam|gidemem|gelemem|gelemiyorum|alamam|edemem|yetişemem|yetisemem|katılamam|katilamam|[وف]?(?:مقدرش|ماقدرش|مااقدرش|ماقدر|مابقدر|مبقدرش?|ماروم|مابروم|(?:ماراح|مارح|مبقتش|مابقتش|معدتش|ماعدتش) (?:${CAN}|${AGREED_COMING}|[هحب]?ا?عرف|[هح]\\S+)|(?:${NOT}) (?:(?:راح|رح|عاد|صرت|بقيت|اظن|اتوقع|اعتقد) )?(?:${CAN}|${AGREED_COMING}|[هحب]?ا?عرف|[هح]\\S+)|لست جاي|مشغول|مشغوله|م(?:ا |ا)?[هح]?ينفعش?|مستحيل|صعب|صعبه|للاسف|[ابم]عتذر|معتذره)`,
);
const AGREES = has(`${YES}|${CAN}|${AGREED_COMING}|[هح]\\S{3,}`);
const HOUR = "[0-9٠-٩]{1,2}(?::[0-9٠-٩]{2})?(?!\\s*(?:[اأ]يام|يوم|شهور|شهر|سن|[اأ]ساب|ساعات|مر|عيال|جن|ريال|[0-9٠-٩]))";
const PART = "(?:\\s*(?:ونص|ونصف|وربع|وتلت|[إا]لا ربع|[إا]لا تلت))?(?:\\s*(?:الصبح|الضهر|الظهر|العصر|المغرب|العشا|بالليل|بليل|الفجر|مساء|صباحا))?";
/** Never put off: the asker is told now that nobody has it. */
export const medical = (text: string): boolean =>
  /(?:^| )[وفبل]?(?:ال|لل)?(?:دوا(?:ه|ها|هم|ي|ك|نا)?|ادويه|علاج(?:ه|ها|هم|ي|ك|نا)?|انسولين|ابر|دكتور|دكتوره|طبيب|اشعه|تحليل|تحاليل|معمل|مستشفي|مستوصف|عمليه|كشف|صيدليه)(?= |$)/.test(plain(text));

const TIMES = new RegExp(
  // «مش هقدر غير بعد ٥» without its «غير» says the opposite.
  `(?:(?<!\\p{L})(?:غير|[إا]لا)\\s+)?(?:(?:من|بعد|قبل|لحد|لغاية|على|لين)\\s+(?:الساعة\\s+|الساعه\\s+)?|الساعة\\s+|الساعه\\s+)${HOUR}${PART}(?:\\s*(?:لـ|لحد|لغاية|لين|إلى|الى|ل)\\s*(?:الساعة\\s+|الساعه\\s+)?${HOUR}${PART})?` +
    "|يوم\\s+(?:السبت|الحد|ال[أا]حد|ال[إا]تنين|ال[إا]ثنين|التلات|الثلاثاء|ال[أا]ربع(?:اء|ا)?|الخميس|الجمع[ةه])|النهارد[ةه]|بكر[ةه]|الليل[ةه]|(?<!\\p{L})(?:اليوم|باجر|باچر)(?!\\p{L})",
  "gu",
);

/** A no in its words and a yes in its meaning: «لا مفيش مانع», «مو مشغول», «لا خلاص هعدي عليه» («لا خلاص» alone stays a no). */
const NO_PROBLEM =
  /(?:(?<= |^)لا )?(?:(?:مش|موب?|مب|مهوب|ماني|مانيب) (?:مشكله|مشغوله?|صعبه?|مستحيل|بعيده?)|(?:مفيش|ما ?فيه?|ماكو|م(?:ا |ا)?عندي?(?:ش|يش)?) (?:مشكله|مانع)|(?:لا |م|ما ?)تشيل\S* هم|م[ا]?تقلق\S*|ولا يهم[كج]|عادي|[ابم]عتذر (?:علي|عن) التاخير)|(?<= |^)لا(?= خلاص(?: \S+)? [هح]\S{3,})|(?<= |^)no (?:problem|worries|need|rush|traffic)(?= |$)/g;
/** «لا تخبر راشد» is a privacy ask, not a refusal — stripped only after PRIVATE already read the raw words. */
const DO_NOT_TELL = /(?:^| )لا ت(?:قول|خبر|علم|حك|بلغ|طر|فتن|ذكر|نس)\S*/g;
/** «هكون في الشغل لحد ٥»: where they will be instead. */
const ELSEWHERE = /(?<= |^)(?:انا |[هحب]?ا?كون )+(?:(?:في|ف) (?:ال)?(?:شغل|دوام|جامعه|كليه|مدرسه|درس|امتحان|اجتماع|مستشفي|مشوار|طريق|سفر)|بره|برا|مسافر\S*|مشغول\S*|نايم\S*)/g;
/** «آسف» alone answers; «آسف على التأخير، هجيبه» does not refuse. */
const SORRY = /^(?:(?:والله|معلش) )*(?:اسفه?|سوري|نو|no)(?: (?:والله|معلش|جدا|اوي))*$/;
const meaning = (words: string): string => answerOf(words).replace(NO_PROBLEM, "تمام").replace(DO_NOT_TELL, "").replace(ELSEWHERE, "مشغول").replace(SORRY, "لا");
export type Verdict = "yes" | "no" | null;
/** Can they, in their own words? null = not said, or not sure. */
export function verdictOf(words: string): Verdict {
  const p = meaning(words);
  return NOT_SURE.test(p) ? null : REFUSES.test(p) ? "no" : has(`${YES}|${CAN}|${AGREED_COMING}`).test(p) ? "yes" : null;
}

/** Opens a reason, or a new thought, inside an answer. */
const HELD_BACK = "طلع|طلعلي|طالع|طالعه|جالي|جاني|تعبان|تعبانه|مسافر|مسافره|رايح|رايحه|مضطر|مضطره|مرتبط|مرتبطه";
const BECAUSE = is(`[وف]?(?:عشان|علشان|عشاني|لان\\S*|اصل|اصلي|بسبب|عندي|عندنا|ورايا|ورانا|${HELD_BACK})`), IS_REASON = is(`[وف]?(?:${HELD_BACK})`);
const TURNS = is(`[وف]?(?:بس|لكن|${NOT}|مقدرش|ماقدرش|مااقدرش|ماقدر|ماروم)`);
/** Says when, where to or who instead, and nothing of why. */
const ARRANGES = is(
  "[وف]?(?:غير|الا|البيت|بدري|متاخر|طول|وقت|وقتي|فراغ|معلش|شكرا|مره|المره|تاني|تانيه|غيري|بدالي|حد|خليه|خليها|خلوه|خلوها|خلي|نخليه|نخليها|الاحسن|الافضل|اسالوا?|اسالي|شوفوا?|شوفي|راجع|راجعه|جاي|جايه|نازل|نازله|[هحب]?[انتي]?(?:رجع|كون|ستني|ستناه|ستناها|تاخر|اتاخر))",
);
/** Cannot end what is left of a cut clause. */
const LOOSE = is("[وف]?(?:في|علي|عن|مع|ف|ع|من|الي|عشان|علشان|اللي|ان|اني|انه|انها|لو|اذا|بس|كمان|او|لكن|حاجه|كل|بدل|بعد|قبل|لحد|لغايه|بسبب|اصل|كنت|كان|كانت|غير|وانا|و)");
/** «فاضل سكر؟»، «عايزة إيه؟»: a no there is about things, and hides nobody's reason. */
const OF_THINGS = has("فاضل|ناقص\\S*|فيه|محتاج\\S*|عايز\\S*|عاوز\\S*|تب(?:ي|ين|ون|غي\\S*)|عندنا|عندكم|ايه|وش|شنو|شو|كام|بكام|انهي|خلص");
const OF_THEM = has(`[هح]?[تي]قدر\\S*|تروم\\S*|يمديك\\S*|ينفع|ممكن|فاضي\\S*|متفرغ\\S*|مشغول\\S*|[هح]ت\\S+|رايح\\S*|جاي\\S*`);

/** An answer in its thoughts: cut at a comma, and before a reason. */
function thoughts(words: string): Token[][] {
  const out: Token[][] = [[]], opens = (w: string) => BECAUSE.test(w) || TURNS.test(w);
  for (const x of tokens(words)) {
    const last = out.at(-1)!;
    if (last.length && (/[،,.؛!؟?]$/.test(last.at(-1)!.raw) || (opens(x.word) && last.some((y) => !opens(y.word))))) out.push([x]);
    else last.push(x);
  }
  return out.filter((c) => c.length);
}

/**
 * What of an answer may reach the asker. The rest is not stored either: the asker can read the row. text null = private, and no yes
 * or no in it. [told] = they ordered it said; [names] = who is at home.
 *
 * - Marked private, or a sensitive topic: the yes or the no and its hours.
 * - A no: whether, when and who instead. Its reason stays with its owner (the owner's rule, 26 Dec), so a word this file does not
 *   know is held, and an engagement is «حاجة» with its hours.
 */
export function shareable(
  words: string, { question = "", told = false, names = [] }: { question?: string; told?: boolean; names?: readonly string[] } = {},
): { text: string | null; kept: boolean } {
  const p = meaning(words), all = { text: words.trim().slice(0, 500), kept: false };
  const hours = (list: readonly Token[][]) => list.flatMap((c) => rawOf(c).match(TIMES) ?? []).map((w) => w.trim());
  const unsure = NOT_SURE.test(p), verdict = unsure ? "مش متأكد" : REFUSES.test(p) ? "لا" : AGREES.test(p) ? "أيوه" : null;
  const parts = thoughts(words), says = (c: readonly Token[]) => verdictOf(rawOf(c)) !== null || NOT_SURE.test(plain(rawOf(c)));
  const asks = about(question), home = new Set(names.flatMap((n) => plain(n).split(" ")));
  const plainly = (w: string) => [ABILITY, SMALL, WHEN, FILLER, ARRANGES, TRIP].some((r) => r.test(w)) || home.has(w) || asks.some((x) => agree(x, w));
  const safe = ({ word }: Token, i: number, c: readonly Token[]) =>
    !word || c[i - 1]?.word === "يا" || (BECAUSE.test(word) && !IS_REASON.test(word)) || TURNS.test(word) || plainly(word) || plainly(word.replace(/^[وف](?=.{2})/, ""));
  if (PRIVATE.test(plain(words)) || sensitiveTopic(words)) {
    // Asked two things: «هسلفها اللاب الساعة ٤ بس مقدرش أروح البنك» are two answers, and one «لا» would hide the yes.
    const two = parts.filter((c) => !BECAUSE.test(c[0].word) && c.every(safe) && !PRIVATE.test(plain(rawOf(c))));
    const said = two.map((c) => verdictOf(rawOf(c)) ?? (AGREES.test(plain(rawOf(c))) ? "yes" : null));
    if (!unsure && said.includes("yes") && said.includes("no")) return { text: two.map(rawOf).join(" ").slice(0, 500), kept: true };
    const safeParts = parts
      .filter((c) => !BECAUSE.test(c[0].word))
      .map((c) => {
        const cp = plain(rawOf(c));
        const m = PRIVATE.exec(cp);
        if (!m) return c;
        const keepCount = cp.slice(0, m.index).trim().split(/\s+/).filter(Boolean).length;
        return c.slice(0, keepCount);
      })
      .filter((c) => c.length > 0);
    const near = hours(safeParts.filter(says));
    const times = [...new Set(near.length ? near : hours(safeParts))];
    if (verdict === "لا" && times.length >= 2) {
      const safeText = safeParts.length ? plain(safeParts.map(rawOf).join(" ")) : plain(words);
      const refuse = /^(?:.* )?(?:مش|مقدرش|ماقدرش)(?: |$)/.test(safeText) ? "مش هقدر" : "ما أقدر";
      const isDay = (x: string) => /^(?:الليلة|الليله|اليوم|النهاردة|النهارده|بكرة|بكره|باجر|باچر|يوم\s+\S+)$/.test(x.trim());
      if (times.length === 2) {
        return {
          text: isDay(times[0]) && isDay(times[1])
            ? `${refuse} ${times[0]} ولا ${times[1]}`
            : `${refuse} ${times[0]} ${times[1]}`,
          kept: true,
        };
      }
      return { text: refuse, kept: true };
    }
    return { text: verdict && [verdict, ...times].join("، "), kept: true };
  }
  const q = plain(question);
  if (told || !verdict || (OF_THINGS.test(q) && !OF_THEM.test(q))) return all;

  const kept: string[] = [], busy: string[] = [];
  for (const c of parts) {
    const cutAt = c.findIndex((x, i) => !safe(x, i, c)), whole = cutAt < 0 && !(c.length < 2 && BECAUSE.test(c[0].word));
    // A yes keeps all it says, but for what they are busy with at some hour.
    if (whole || (verdict === "أيوه" && !(/^[وف]?(?:بس )?(?:عندي|ورايا)/.test(plain(rawOf(c))) && hours([c]).length))) {
      kept.push(rawOf(c));
      continue;
    }
    const left = c.slice(0, Math.max(cutAt, 0));
    while (left.length && LOOSE.test(left.at(-1)!.word)) left.pop();
    if (!BECAUSE.test(c[0].word) && says(left)) kept.push([rawOf(left), ...hours([c.slice(cutAt)])].join(" "));
    else busy.push(...hours([c]));
  }
  if (kept.length === parts.length && !busy.length && kept.join(" ") === rawOf(parts.flat())) return all;
  let text = kept.join(" ").replace(/^[وف](?=مش|ما|م[ياق])/, "").replace(/[\s،,.؛]+$/, "");
  if (!says(tokens(text))) text = [verdict, text].filter(Boolean).join("، ");
  if (busy.length && !hours([tokens(text)]).length) text += `، عندي حاجة ${busy.join(" ")}`;
  return { text: text.slice(0, 500), kept: true };
}

// ── «ردوا عليك؟» ─────────────────────────────────────────────────────────────────────────────────────────────────────

const REPLIED = has([
  "(?:رد|ردت|ردوا|ردو|جاوب|جاوبت|جاوبوا) (?:عليك|عليا|علينا|لسه|ولا)", "(?:مين|حد|محدش|احد) (?:رد|جاوب)",
  "(?:فيه|في|جالك|جاك|وصلك|جه|وصل) (?:اي )?(?:رد|ردود)", "(?:قال|قالت|قالوا|قالو|قالك|قالتلك|قالولك)(?: لك)? (?:ايه|وش|شنو|ايش)",
  "(?:ايه|وش|شنو|ايش) (?:قال|قالت|قالوا|رد|ردت|ردوا|ردهم|ردها|رده)", "(?:ردهم|ردها|رده|الرد|رد \\S+) (?:كان )?(?:ايه|وصل|جه)", "\\S+ (?:رد|ردت|ردوا|جاوبت)$",
].join("|"));
/** «ردوا عليك؟»، «مين رد؟»، «هالة قالت إيه؟». «ماما ردت عليا» tells, and does not ask. */
export function asksForReplies(said: string): boolean {
  const p = plain(said);
  return said.length <= 120 && (/[؟?]/.test(said) || has("مين|حد|ايه|وش|شنو|ايش|لسه").test(p) || /(?:^|\s)(?:رد|ردت|ردوا) عليك$/.test(p)) &&
    said.split(/[؟?.!\n]/).some((s) => REPLIED.test(plain(s)) && plain(s).split(" ").length <= 9);
}
const REPLY_WORD = is("رد\\S*|الرد|جاوب\\S*|قال\\S*|وصل\\S*|جالك|عليك|عليا|علينا|محدش|زاد|ايش|شنو|اي");
/** The people named in a message, and its other words. */
export function namedIn(said: string, book: Book): { ids: Person["id"][]; rest: string } {
  const t = tokens(said), ids: Person["id"][] = [], rest: string[] = [];
  for (let i = 0; i < t.length;) {
    const at = personAt(t, i, book, false, true);
    if (at) (ids.push(at.person.id), i = at.next);
    else rest.push(t[i++].word);
  }
  return { ids, rest: rest.filter((w) => !REPLY_WORD.test(w)).join(" ") };
}

export interface Reply { id: string; name: string; answer: string | null }

const coversText = (part: string, question: string) => {
  const q = about(question), p = about(part);
  return q.length > 0 && q.every((w) => p.some((x) => agree(w, x)));
};

/** Each person's newest question in [rows] (newest first), with their words when they answered. */
function peopleOf(rows: readonly AskRow[], question?: string): Reply[] {
  const people = new Map<string, Reply>();
  for (const r of rows) {
    if (r.status === "done" && !r.payload.answer) continue; // somebody else did it: no reply is awaited
    if (r.payload.notes?.some((n) => n.handed?.all || (question && n.handed?.of?.some((t) => coversText(t, question))))) continue;
    const id = r.to_user_id ?? "";
    if (!people.has(id)) people.set(id, { id, name: r.payload.to_alias ?? "فرد من العيلة", answer: r.status === "done" ? r.payload.answer ?? null : null });
  }
  return [...people.values()].reverse();
}
export const repliesOn = (rows: readonly AskRow[], question: string): Reply[] => peopleOf(rows.filter((r) => sameMatter(r.payload.question ?? "", question)), question);

/** Their words, then who has not answered yet. */
export function repliesText(people: readonly Reply[]): string {
  const waiting = people.filter((p) => !p.answer).map((p) => p.name);
  return [
    ...people.filter((p) => p.answer).map((p) => `${p.name}: «${p.answer}»`),
    ...(waiting.length ? [`لسه مفيش رد من ${joinNames(waiting)}.`] : []),
  ].join("\n");
}

/** The answer to «ردوا عليك؟», from [rows] and what namedIn found. null = they were not asked, or it is about something else. */
export function repliesAnswer(rows: readonly AskRow[], { ids, rest }: ReturnType<typeof namedIn>): string | null {
  const matters: AskRow[][] = [];
  for (const r of rows) {
    const same = matters.find((m) => sameMatter(m[0].payload.question ?? "", r.payload.question ?? ""));
    if (same) same.push(r);
    else matters.push([r]);
  }
  const named = matters.map((m) => ({ question: m[0].payload.question ?? "", people: peopleOf(m).filter((p) => !ids.length || ids.includes(p.id)) }))
    .filter((m) => m.people.length);
  const meant = named.filter((m) => shared(rest, m.question).length > 0);
  // «الدكتور قال إيه؟» is not about them. «هالة قالت إيه عن العزومة؟» gets what she did answer, with its question over it.
  const elsewhere = !meant.length && about(rest).length > 0;
  if (elsewhere && !ids.length) return null;
  const shown = (meant.length ? meant : named).slice(0, 3);
  if (!shown.length) return null;
  return shown.map((m) => (shown.length > 1 || elsewhere ? `على «${cut(m.question)}»:\n` : "") + repliesText(m.people)).join("\n\n");
}

/** What the asker is told when an answer arrives; the last awaited one brings them all. [typed] = people's words and names, kept as they are. */
export function answerNews(row: AskRow, sent: readonly AskRow[]): { title: string; body: string; typed: string[] } {
  const people = repliesOn(sent, row.payload.question ?? ""), question = cut(row.payload.question ?? ""), who = row.payload.to_alias ?? "العيلة";
  const waiting = people.filter((p) => !p.answer).map((p) => p.name);
  const typed = [question, who, row.payload.answer ?? "", ...people.flatMap((p) => [p.name, p.answer ?? ""])].filter(Boolean);
  const urgent = verdictOf(row.payload.answer ?? "") === "no" && !waiting.length &&
    !people.some((p) => p.answer && verdictOf(p.answer) === "yes") && medical(row.payload.question ?? "")
    ? "\nمحتاج حد تاني دلوقتي، ومايتأجلش."
    : "";
  if (!waiting.length && people.length > 1) return { title: "كل اللي سألتهم ردوا", body: repliesText(people) + urgent, typed };
  return {
    title: `رد من ${who}`,
    body: `«${row.payload.answer}»\nعلى سؤالك: «${question}»` + (waiting.length ? `\nباقي رد ${joinNames(waiting)}.` : "") + urgent, typed,
  };
}

// ── «هالة فاضية يوم الأربعاء؟» ───────────────────────────────────────────────────────────────────────────────────────

const FREE = "فاضي|فاضيه|متفرغ|متفرغه";
const BE = "[هح]?[تي](?:بقي|كون)";
const BUSY_WITH = "وراها? (?:ايه|حاجه|مواعيد|شغل)";
const STATE = new RegExp(`^(?:(?:${BE} )?(?:${FREE}|مشغول|مشغوله|موجود|موجوده)|${BE} (?:في البيت|هنا)|[هح]?[تي]قدر \\S+|${BUSY_WITH})(?=\\s|$)`);
const AT_HOME = has(`(?:${BE} )?(?:${FREE}|موجود)|${BE} (?:في البيت|هنا)|[هح]?ي(?:قدر|ستني|فضي)`);
const OURS = has("فينا|فيهم|فيكم|مننا|(?:في|من) (?:البيت|العيله|بيتنا)|عندنا");
/** «تقدر تاكل بيض؟» is about her, not about her time. */
const CAN_ONLY = /^[هح]?[تي]قدر|(?:^|\s)[هح]?يقدر/;
const WONDER = is("طب|طيب|هل|هي|هو|تفتكر|تفتكري|ياتري|يا تري|زاد|يا زاد|بقولك|معلش|تعرف|تعرفي|عارف|عارفه");

/** Worth reading who is at home for: a question with «فاضي/هيبقى/تقدر» in it, and not about the customer. */
export function mayAskFreeTime(said: string): boolean {
  const p = plain(said);
  if (said.length > 160 || has("انا|احنا|انت|انتي").test(p)) return false;
  if (has("مين|حد").test(p)) return AT_HOME.test(p);
  return (/[؟?]/.test(said) || has(`هل|${FREE}`).test(p)) && has(`${FREE}|مشغول|مشغوله|موجود|موجوده|${BE}|[هح]?[تي]قدر|${BUSY_WITH}`).test(p);
}

/** Whose time is asked about ([who] null = anyone at home) and the question to put to them; null = not such a question. */
export function readFreeTime(said: string, book: Book): { who: Person | null; text: string } | null {
  let t = tokens(said).filter((x) => x.word);
  for (let n = 2; n > 0; n = WONDER.test(t.slice(0, n).map((x) => x.word).join(" ")) ? (t = t.slice(n), 2) : n - 1);
  const words = (from: number, to?: number) => t.slice(from, to).map((x) => x.word).join(" ");
  const timed = t.some((x) => WHEN.test(x.word) && !/^(?:من|ل|حد|بعد|قبل)$/.test(x.word));
  const all = words(0);
  if (/^(?:مين|حد|فيه حد|في حد)(?=\s)/.test(all)) {
    const waits = has("[هح]?يستني").test(all);
    if (!AT_HOME.test(all) || !(waits || timed || (OURS.test(all) && !CAN_ONLY.test(all)))) return null;
    return { who: null, text: asked(toYou(rawOf(t))) };
  }
  for (const first of [0, 1]) {
    // «هالة فاضية…» or «فاضية هالة…».
    if (first && !STATE.test(words(0, 1))) break;
    for (let n = 3; n > 0; n--) {
      const id = t.length > first + n - 1 ? book(words(first, first + n)) : undefined;
      if (id === undefined || id === "?") continue;
      const rest = first ? [t[0], ...t.slice(1 + n)] : t.slice(n), state = rest.map((x) => x.word).join(" ");
      if (!STATE.test(state) || ((/موجود/.test(state) || CAN_ONLY.test(state)) && !timed)) return null;
      const text = rest.length > 1 ? toThem(rawOf(rest), false) : asked(rawOf(rest));
      return text ? { who: { id, name: nameOf(rawOf(t.slice(first, first + n))) }, text } : null;
    }
  }
  return null;
}

// ── The offer, and the «آه» after it ─────────────────────────────────────────────────────────────────────────────────

export const offerToAsk = (names: readonly string[], text: string): string => `أسأل ${joinNames(names)}: «${text}»؟`;
const OFFER = /(?:^|\s)أسأل ([^«»:؟?\n]{2,120}): «([^»]{2,400})»\s*؟/;
const SEND_IT = "(?:ابعت|ابعث|ارسل|دز|طرش)(?:ي?(?: ?ل(?:ه|ها|هم)|ها? ?ل(?:ه|ها|هم)|ه|ها|هم)|ي)?";
const POLITE_YES = "يا زاد|زاد|لو سمحت|لو سمحتي|من فضلك|ياريت|يا ريت|كلهم|دلوقتي|الحين";
const AGREED = new RegExp(`^(?:${YES}|يلا|ياريت|يا ريت|اسال(?:ي|هم|ها|ه|يهم|يها|يه)?|${SEND_IT})(?: (?:اسال(?:ي|هم|ها|ه|يهم|يها|يه)?|${SEND_IT}|${POLITE_YES}))*$`);

/** «آه» or «أيوه اسألهم» to Zad's own offer: who to ask, and what. */
export function readYesToOffer(said: string, last: string, book: Book): FamilyAsk | null {
  const offer = OFFER.exec(last);
  if (!offer || !AGREED.test(plain(said))) return null;
  const found = peopleAt(tokens(offer[1]), 0, book, false);
  return found?.people.length ? { to: found.people, group: null, text: offer[2] } : null;
}
export const mayAgreeToOffer = (said: string, last: string): boolean => OFFER.test(last) && AGREED.test(plain(said));

// «تحب أبلّغ هالة: «…»؟»: the offer to tell news nobody asked for (familyNews.ts). The shadda may be dropped on the way back.
const TELL_OFFER = /(?:^|\s)أبل\u0651?غ ([^«»:؟?\n]{2,120}): «([^»]{2,400})»\s*؟/;
const AGREED_TELL = new RegExp(`^(?:${YES}|يلا|ياريت|يا ريت|بلغ(?:ي|هم|ها|ه)?|${SEND_IT})(?: (?:بلغ(?:ي|هم|ها|ه)?|${SEND_IT}|${POLITE_YES}))*$`);
/** «آه» with no question in what the app shows as Zad's last words: it may answer a line Zad sent by himself, which only the server holds. */
export const mayAgreeToSent = (said: string, last: string): boolean => !/[؟?]/.test(last) && (AGREED.test(plain(said)) || AGREED_TELL.test(plain(said)));
export const mayAgreeToTell = (said: string, last: string): boolean => TELL_OFFER.test(last) && AGREED_TELL.test(plain(said));
export function readYesToTell(said: string, last: string, book: Book): { to: Person[]; text: string } | null {
  if (!mayAgreeToTell(said, last)) return null;
  const offer = TELL_OFFER.exec(last)!, found = peopleAt(tokens(offer[1]), 0, book, false);
  return found?.people.length ? { to: found.people, text: offer[2] } : null;
}

// ── «مش هقدر، طلع عندي امتحان» after a yes ───────────────────────────────────────────────────────────────────────────

/** Worth reading what they answered: it says whether they can. */
export const mayChangeAnswer = (said: string): boolean => /قدر|قادر|روم|رايم|يمديني|فاضي|مشغول|متفرغ|هينفع|م(?:ا)?ينفعش/.test(plain(said)) && verdictOf(said) !== null;
/** They answered, and now say the opposite. [answered] = the questions put to them that they answered. */
export function changedAnswer(said: string, answered: readonly AskRow[], last: string): AnswerMatch | null {
  const now = verdictOf(said);
  if (!now) return null;
  const match = matchAnswer(said, answered.filter((r) => ![null, now].includes(verdictOf(r.payload.answer ?? ""))));
  return match && (match.sure || match.on.length || (has("\\S*قدر|\\S*روم|يمديني|هينفع").test(plain(said)) && !/[؟?]/.test(last))) ? match : null;
}
export const changedNews = (row: AskRow, answer: string) => ({
  title: `${row.payload.to_alias ?? "فرد من العيلة"}: الرد اتغيّر`,
  body: `«${answer}»\nعلى سؤالك: «${cut(row.payload.question ?? "")}»` +
    (verdictOf(answer) === "no" && medical(row.payload.question ?? "") ? "\nمحتاج حد تاني دلوقتي، ومايتأجلش." : ""),
  typed: [row.payload.to_alias ?? "", answer, cut(row.payload.question ?? "")].filter(Boolean),
});

// ── «مين هيوصل ماما؟» ────────────────────────────────────────────────────────────────────────────────────────────────

const DOES = "(?:يوصل|يودي|يجيب|يروح|ياخد|ياخذ|يستني|يشتري|يقعد|يساعد)";
const WHO_GOES = new RegExp(`^(?:(?:طب|طيب|و|هو|خلاص) )*و?مين (?:(?:اللي|فينا|فيهم|خلاص|دلوقتي) )*[هح]?${DOES}(ني|نا)?\\S*(?=\\s|$)`);
/** Who does it, asked again after somebody was asked. [me] = «يوصلني». */
export function whoGoes(said: string): { text: string; me: boolean } | null {
  if (said.length > 120) return null;
  const part = said.split(/(?<=[؟?\n])/).find((s) => WHO_GOES.test(plain(s)));
  return part ? { text: part.trim(), me: WHO_GOES.exec(plain(part))![1] === "ني" } : null;
}
/** The questions of [rows] about this, the closest matter only. */
export function askedAbout(rows: readonly AskRow[], text: string): AskRow[] {
  const day = days(text), near = rows.filter((r) => !r.payload.notes?.some((n) => n.handed?.all))
    .map((r) => ({ r, q: r.payload.question ?? "" }))
    .filter(({ q }) => !day.length || !days(q).length || days(q).some((d) => day.includes(d)))
    .map(({ r, q }) => ({ r, n: shared(text, q).length })).filter((x) => x.n > 0);
  const top = near.toSorted((a, b) => b.n - a.n || (a.r.payload.question?.length ?? 0) - (b.r.payload.question?.length ?? 0))[0];
  return top ? near.filter((x) => (x.n >= 2 || x.n >= top.n) && sameMatter(x.r.payload.question ?? "", top.r.payload.question ?? "")).map((x) => x.r) : [];
}
/** One matter to the one who asked: who said yes, or that nobody did yet. */
export function whoText(people: readonly Reply[]): string {
  const yes = people.filter((p) => p.answer && verdictOf(p.answer) === "yes").map((p) => p.name);
  return `${yes.length ? `اللي أكّد: ${joinNames(yes)}.` : "لسه محدش أكّد."}\n${repliesText(people)}`;
}

/** «محتاجة حد يوصلني»: the question to put to the others, in the third person, with the time and not the reason. */
const NEEDS_SOMEONE = /(?:محتاج|محتاجه|عايز|عايزه|عاوز|عاوزه|ابغي|ابي|ابغا)\s+(?:حد|احد|واحد)\s+(يوصل|يودي|ياخد|ياخذ)ني(?=\s|$)/;
export function readNeed(said: string, me: string): string | null {
  const p = plain(said), hit = NEEDS_SOMEONE.exec(p);
  if (!hit || PRIVATE.test(p) || has("[وف]?(?:مش|مو|لو|كنت|كان)").test(p.slice(0, hit.index))) return null;
  const when = [...new Set((said.match(TIMES) ?? []).map((w) => w.trim()))].join(" ");
  return `مين يقدر ${hit[1]} ${me}${when ? ` ${when}` : ""}؟`;
}

// Every order to the family in one message: «معنا ١٨٠٠ ريال، اسأل فهد يجيب التمر ويمر الخياط، وشوف أبو فهد يكلم الفني» (live exam,
// 27 Dec: Zad said it had asked them both, and had asked nobody). Pure: who is asked, and the words each one reads. readAsk in
// familyQuestion.ts reads one question; this reads one order or more, each with somebody's name and what they should do.
//
// A wrong reading sends a relative something nobody said, so in doubt it is null, and the model takes the message as before.

import {
  about, ASK_VERB, asked, type Book, type FamilyAsk, FILLER, forZad, is, LEADS_WITH_ORDER, NO_LAM, peopleAt, type Person, personAt, plain, PRIVATE, rawOf, SMALL, SPENT,
  TELL_VERB, THEN_TELL_ME, type Token, tokens, WHEN, ZAD_VERB,
} from "./familyQuestion.ts";
import { parseFastPath } from "./fastPath.ts";
import { scamMessage, transferRequest } from "./moneySafety.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

export interface FamilyOrders {
  orders: FamilyAsk[];
  /** What the message says besides the orders and the money in hand is only words around them, so no model has to read it. */
  whole: boolean;
}

/** «شوف/كلم/خلي/فكر فهد …», with no «ل» before the name; «دز حق دلال». */
const TO_ONE = is("و?ف?(?:ت?(?:شوف|شوفي|كلم|كلمي|خلي|خل|فكر|فكري|ذكر|ذكري|نبه|نبهي)|شوفلي|شوفيلي)");
const SEND = is("و?(?:دز|دزي|طرش|طرشي|رسل|رسلي)");
/** «عايزين خالو طارق يجيب الكتب»: a wish, and an order only next to another one. */
const WISH = is("و?(?:عايز|عايزه|عايزين|عاوز|عاوزه|عاوزين|محتاجين|ابي|نبي|ابغي|نبغي|ابغا|نبغا|ابا|نبا|بدي|بدنا)");
/** «مش عايزة أسأل كريم», «قالت لي اسأل كريم»: not said to Zad. */
const NOT_SAID = is("مش|ما|مو|لا|بلاش|بدون|عايز|عايزه|عاوز|عاوزه|لازم|هروح|رايح|رايحه|كنت|هبقي|و?قال|و?قالت|قالي|قالتلي|قاللي|قالولي|قلت|قلتله|قلتلها|بيقول|بتقول|لي|لو|لما");

/** What somebody can be asked to do. «يوم», «تيتة» and «تمر» are not verbs. */
const STEMS = "قدر|عرف|رجع|جي|يجي|وصل|روح|جيب|ييب|(?<=ي)يب|ستني|ستنا|نطر|خلص|عمل|سوي|كون|بقي|شتري|شري|ساعد|اخد|اخذ|سافر|صحي|حضر|خرج|نزل|طلع|دخل|قابل|شوف|كلم|كلف|ودي|مر|عدي|دفع|سدد|حول|حجز|" +
  "ستلم|سلم|ستقبل|سلف|ستلف|جدد|صلح|ركب|غير|بدل|نقل|شيل|حط|رمي|عبي|ملي|شحن|طبع|صور|بعت|رسل|جهز|رتب|نضف|نظف|غسل|كوي|طبخ|سخن|فتح|قفل|سكر|شغل|طفي|ذاكر|راجع|لحق|تابع|رد|اتصل|تصل|دق|كمل|شيك|كشف|قيس|سقي|زور|حضن|حاول|سال|طمن|فك|وقف|لغي|ضيف|فحص";
const TAIL = "(?:وا|و|ون)?(?:ها|هم|ه|لي|لنا|له|لها|لهم|لك|لكم|ني|نا|ك|كم|هولي|هالي|هوله|هاله|هالها|همله|هملي)?";
export const VERB = new RegExp(`^([وف]?)([هحب]?)([يت])(${STEMS})(${TAIL})$`);
/** «يستقبل», and any other verb said of him right after his name. «يوم», «يعني» are not. */
const HE = /^(?!يوم|يعني|يمين|يسار|يمكن|يدوي)[هحب]?ي\p{L}{2,}$/u;
/** The one who goes there also does what comes next: «يمر الخياط ياخذ الثياب», and not «يكلم الفني يصلح». */
const GOES = is("قدر|عرف|رجع|جي|يجي|روح|نزل|طلع|خرج|دخل|مر|عدي|حاول|لحق|اخد|اخذ|سافر");
const SUBORDINATE = is("[وف]?(?:عشان|علشان|لان|لانه|لانها|لما|اللي|الي)");
const LEADS = is("لو|اذا|هل|ان|انه|انها|يمكن|بس|كمان|برضه|برضو|عشان|علشان");
/** «تاخد بالها من نفسها»: every word of it would have to change. */
const OF_THEMSELF = is("[وب]?(?:بال|نفس|حساب|صحت|روح)(?:ه|ها|هم)");
const NOW = is("الحين|الحينه|دلوقتي|دلوقت|حالا|فورا|بسرعه|ضروري|النهارده|اليوم|بكره|بكرا|باجر");

/** «يجيب» → «تجيب», «تجيب» → «تجيبي» (Gulf «تجيبين»), and nothing before the verb after «تقدر». */
export function toYou({ raw, word }: Token, woman: boolean, gulf: boolean): string {
  const bare = raw.replace(/^([وف]?)[هحب]?[يت](?=\p{L})/u, "$1ت"), v = VERB.exec(word);
  if (!woman || !v) return bare;
  const core = /^([\p{L}]+)([^\p{L}]*)$/u.exec(bare), [, , , , stem, tail] = v;
  if (!core || /^(?:مر|وا|و|ون)$/.test(stem === "مر" ? stem : tail)) return bare;
  const base = core[1].slice(0, core[1].length - tail.length), end = gulf ? "ين" : "ي";
  return (/[يىا]$/.test(base) ? base.slice(0, -1) : base) + end + tail + core[2];
}

/** One order in the words its reader sees: «تقدر تجيب التمر والحلا وتمر الخياط تاخذ الثياب؟». null = no verb there. */
export function words(body: readonly Token[], several: boolean, wish: boolean, book: Book, gulf: boolean): string | null {
  let i = 0;
  while (i < body.length && LEADS.test(body[i].word)) i++;
  // «يشوف لو يقدر يحضر»: what they are asked is whether they can.
  if (/^[يت]شوف$/.test(body[i]?.word ?? "") && is("لو|اذا|ان").test(body[i + 1]?.word ?? "")) i += 2;
  const when: Token[] = [];
  while (i < body.length && NOW.test(body[i].word)) when.push(body[i++]);
  const first = body[i], known = first && VERB.exec(first.word);
  if (body.some((x) => OF_THEMSELF.test(x.word))) return null;
  if (!first || !(known || (!wish && HE.test(first.word))) || known?.[1]) return null;
  const woman = !several && first.word.replace(/^[هحب](?=ت)/, "").startsWith("ت"), can = known?.[4] === "قدر";
  const mine = woman ? "ت" : "ي";
  const out = [...when.map((x) => x.raw), toYou(first, woman, gulf)];
  let goes = !known || GOES.test(known[4]), other: string | null = null, sub = false;
  for (let j = i + 1; j < body.length; j++) {
    const x = body[j], v = VERB.exec(x.word);
    if (/^وه[وي]$/.test(x.word) && other === null) { // «وهو جاي»
      out.push(woman ? "وإنتي" : "وإنت");
      continue;
    }
    if (SUBORDINATE.test(x.word)) sub = true;
    else if (is("و?(?:لو|اذا)").test(x.word)) goes = true, other = null, sub = false; // «ولو فاضي يروح البنك»
    else if (v && (v[3] === mine || other === null)) {
      const same = v[3] === mine, and = v[1] !== "";
      // «ويمر» goes back to the one who is asked, unless somebody else is already doing things: «يكلم الفني ييجي ويصلح».
      const theirs = same && (and ? other !== mine : goes && !sub);
      if (theirs) {
        out.push(toYou(x, woman, gulf));
        goes = GOES.test(v[4]), other = null, sub = false;
        continue;
      }
      other = v[3];
    } else if (personAt(body, j, book, false, true)) goes = false;
    out.push(x.raw);
  }
  const you = several ? (gulf ? "تقدرون" : "تقدروا") : woman ? (gulf ? "تقدرين" : "تقدري") : "تقدر";
  if (can) return asked(out.join(" "));
  return asked(`${you} ${out.join(" ")}`);
}

const NUMBER = "(?:\\d[\\d,.]*|الف|الفين|ميه|ميتين)";
/** «معنا ١٨٠٠ ريال للعزيمة»: what they have is theirs to tell, so no relative reads it. */
const IN_HAND = new RegExp(
  `(?:^|\\s)[وف]?(?:معايا|معاي|معي|وياي|معانا|معنا|ويانا|عندي|عندنا|فاضل|فاضلي|فاضلنا|باقي|باقيلي)(?:\\s(?:معايا|معانا|معنا|بس|حوالي|كاش|مبلغ|(?:في|ف)\\s\\S+))*\\s${NUMBER}` +
    "(?:\\s(?:الف|الاف|و\\S*ميه|جنيه|ريال|درهم|دينار|كاش|بس|(?:في|ف) (?:الدرج|المحفظه|البوك|الجيب|جيبي|ايدي)|بال(?:درج|محفظه|بوك|جيب)))*(?=\\s|$)",
  "g",
);

/**
 * The orders in [said], or null. [groupOf] knows «العيلة». Somebody unknown among the names, a story («قالتلي اسأل كريم»), money to
 * send, or an order with no verb in it: null.
 */
export function readOrders(said: string, book: Book, groupOf: (to: string) => string | null, gulf = false): FamilyOrders | null {
  if (said.length > 600 || /[؟?]/.test(said) || scamMessage(said) || transferRequest(said)) return null;
  const t = tokens(said.replace(THEN_TELL_ME, ""));
  interface Found { at: number; from: number; to: Person[]; group: string | null; wish: boolean }
  const found: Found[] = [];
  for (let i = 0; i < t.length; i++) {
    const w = t[i].word, wish = WISH.test(w), tell = TELL_VERB.test(w) || SEND.test(w);
    if (wish || tell || ASK_VERB.test(w) || TO_ONE.test(w)) {
      let from = i + 1;
      if (tell && t[from]?.word === "رساله") from++;
      const haq = tell && t[from]?.word === "حق";
      if (haq) from++;
      const lam = tell && !haq && !NO_LAM.test(w);
      const name = t[from]?.raw.replace(/[،,]+$/, "") ?? "", group = (!lam || name.startsWith("ل")) && groupOf(name) ? name.replace(/^لل/, "ال") : null;
      const at = group ? { people: [], next: from + 1 } : peopleAt(t, from, book, lam);
      if (!at) return null; // «هالة وسمير» with no سمير at home
      if (!group && !at.people.length) continue;
      if (!wish && i > 0 && NOT_SAID.test(t[i - 1].word)) return null;
      found.push({ at: i, from: at.next, to: at.people, group, wish });
      i = at.next - 1;
    } else if (found.length && w.length > 1 && w.startsWith("و") && !VERB.test(w)) {
      // «… وأبو يوسف يروح البنك»: the verb before it still holds.
      const next = personAt(t, i, book, false, true);
      if (next && /^(?!ل)/.test(w) && VERB.exec(t[next.next]?.word ?? "")?.[1] === "") {
        found.push({ at: i, from: next.next, to: [next.person], group: null, wish: found.at(-1)!.wish });
        i = next.next - 1;
      }
    }
  }
  if (!found.length || (found.length === 1 && found[0].wish)) return null;
  const ends = (x: Token) => /[.!\n]$/.test(x.raw);
  // «… وسجل ٥٠ جنيه قهوة»: from there on it is said to Zad, not to them.
  const toZad = ({ word }: Token) => [word, word.replace(/لي$/, "")].some((w) => ZAD_VERB.test(w) || (w.startsWith("و") && LEADS_WITH_ORDER.test(w.slice(1))));
  const orders: FamilyAsk[] = [], around: Token[][] = [t.slice(0, found[0].at)];
  let more = false;
  for (const [k, o] of found.entries()) {
    const part = t.slice(o.from, found[k + 1]?.at), last = part.findIndex(ends), own = part.findIndex(toZad);
    const end = Math.min(last < 0 ? part.length : last + 1, own < 0 ? part.length : own);
    const body = part.slice(0, end).filter((x) => x.word);
    if (end < part.length) around.push(part.slice(end));
    more ||= own >= 0;
    while (body.length && is("و|كمان|برضه|برضو").test(body.at(-1)!.word)) body.pop();
    const several = !!o.group || o.to.length > 1, text = words(body, several, o.wish, book, gulf);
    if (!text) return null;
    // «اسأل بدر يخلصهم», «الفني جاي الاتنين، شوف هالة تستنى»: they have to read what it is about.
    let context = "";
    if (about(rawOf(body)).length < 2) {
      const barePronoun = body.some((x) => /^(?:ها|هم|ه|هولي|هالي|هوله|هاله|هالها)$/.test(VERB.exec(x.word)?.[5] ?? ""));
      const hasZadBefore = k === 0 && (around[0].some(toZad) || SPENT.test(plain(rawOf(around[0])).replace(IN_HAND, " ")));
      if (hasZadBefore && barePronoun) return null;
      context = k === 0 ? tidy(rawOf(around[0])) : "";
      if (context && (PRIVATE.test(plain(context)) || sensitiveTopic(context))) return null;
      if (!context && barePronoun) return null;
      if (context) around[0] = [];
    }
    orders.push({ to: o.to, group: o.group, text: context ? `${context}، ${text}` : text });
  }
  const rest = around.map((c) => plain(rawOf(c)).replace(IN_HAND, " ").trim()).filter(Boolean);
  const said_ = rest.flatMap((r) => r.split(" ")).filter((w) => w && ![SMALL, WHEN, FILLER, NOW].some((r) => r.test(w)) && !/^(?:لل|ال|ب)?\S{0,2}$/.test(w));
  const whole = !more && said_.length <= 2 && !rest.some((r) => SPENT.test(r) || parseFastPath(r));
  return { orders, whole };
}

/** What Zad is asked to do himself: «وتضيف لبن للقايمة» may be said to him. */
const ZAD_DOES = is("ضيف|لغي|بعت|رسل|رتب|شوف|حجز|تابع|راجع|شغل|غير|بدل|حول|وقف|جدد|صور|قدر|عرف|رد|كلم|سال|اتصل|تصل");

/**
 * «وتعمل الغدا» right after «سألت هالة: «تقدري تجيبي العيال؟»» is one more thing for her: the same words as an order with her name in
 * it. null = nobody was asked just before, or it may be said to Zad.
 */
export function moreForThem(said: string, last: string): string | null {
  const [, who, you] = /^سألت ([^:\n]{2,60}): «(?:[^»\n]*\s)?(تقدر\S*) [^»\n]*»/.exec(last) ?? [];
  const more = /^\s*و\s*(?=[يت])/u.exec(said), rest = more ? said.slice(more[0].length).trim() : "";
  const verb = VERB.exec(plain(rest).split(" ")[0]);
  if (!who || !verb || (last.match(/سألت /g) ?? []).length > 1 || forZad(rest)) return null;
  const toHer = verb[3] === "ت";
  if (toHer !== /^تقدر(?:ي|ين)$/.test(you) || (toHer && ZAD_DOES.test(verb[4]))) return null;
  return `خلي ${who} ${rest}`;
}

/** The words before the orders without the money in hand, as they were typed. */
function tidy(text: string): string {
  const t = tokens(text), p = t.map((x) => x.word).join(" ");
  let out = t;
  for (const m of p.matchAll(IN_HAND)) {
    const from = p.slice(0, m.index).split(" ").filter(Boolean).length, n = m[0].trim().split(" ").length;
    out = [...t.slice(0, from), ...t.slice(from + n)];
  }
  return rawOf(out).replace(/^[\s،,.]*و(?=\p{L}{3,})/u, "").replace(/[\s،,.:]+$/, "").trim();
}

const ORDER = is("و?ف?ت?(?:اسال|اسالي|سال|سالي|شوف|شوفي|شوفلي|كلم|كلمي|خلي|خل|فكر|فكري|ذكر|ذكري|نبه|نبهي|قول|قولي|قل|ابعت|ابعتي|بلغ|بلغي|خبر|خبري|دز|دزي|طرش|طرشي|رسل|رسلي)");
/** Worth reading who is at home for. A wish is one only with a verb of somebody else close after it, so «عايز أسجل…» reads nothing. */
export function mayOrder(said: string): boolean {
  const w = plain(said).split(" ");
  return w.some((x, i) => ORDER.test(x) || (WISH.test(x) && w.slice(i + 2, i + 5).some((v) => VERB.test(v))));
}

// Every order to the family in one message: «معنا ١٨٠٠ ريال، اسأل فهد يجيب التمر ويمر الخياط، وشوف أبو فهد يكلم الفني» (live exam,
// 27 Dec: Zad said it had asked them both, and had asked nobody). Pure: who is asked, and the words each one reads. readAsk in
// familyQuestion.ts reads one question; this reads one order or more, each with somebody's name and what they should do.
//
// A wrong reading sends a relative something nobody said, so in doubt it is null, and the model takes the message as before.

import {
  about, ASK_VERB, asked, type Book, type FamilyAsk, FILLER, forZad, has, is, LEADS_WITH_ORDER, NO_LAM, peopleAt, type Person, personAt, plain, PRIVATE, rawOf, SMALL, SPENT,
  TELL_VERB, THEN_TELL_ME, type Token, tokens, WHEN, ZAD_VERB,
} from "./familyQuestion.ts";
import { parseFastPath } from "./fastPath.ts";
import { scamMessage, transferRequest } from "./moneySafety.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

export interface FamilyOrders {
  orders: FamilyAsk[];
  /** What the message says besides the orders and the money in hand is only words around them, so no model has to read it. */
  whole: boolean;
  /** True when the orders came from a who-has-what statement («سعد عليه … وفيصل عليه …») rather than an explicit ask/tell/imperative. */
  statement?: boolean;
  /** Preamble before the first order. */
  around?: string;
  /** True when something after an order belongs to Zad or is a non-reminder negation. */
  more?: boolean;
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
  "ستلم|سلم|ستقبل|سلف|ستلف|جدد|صلح|ركب|غير|بدل|نقل|شيل|حط|رمي|عبي|ملي|شحن|طبع|صور|بعت|رسل|جهز|رتب|نضف|نظف|غسل|كوي|طبخ|سخن|فتح|قفل|سكر|شغل|طفي|ذاكر|راجع|لحق|تابع|رد|اتصل|تصل|دق|كمل|شيك|كشف|قيس|سقي|زور|حضن|حاول|سال|طمن|فك|وقف|لغي|ضيف|فحص|" +
  "جلس|قعد|عطي|ادي|طلب|دبر|خلي";
const TAIL = "(?:وا|و|ون|ين|ي|ن)?(?:ها|هم|ه|لي|لنا|له|لها|لهم|لك|لكم|ني|نا|ك|كم|هولي|هالي|هوله|هاله|هالها|همله|هملي)?";
export const VERB = new RegExp(`^(?!تمرين$|تمري$)([وف]?)([هحب]?)([يت])(${STEMS})(${TAIL})$`, "u");
const is2ndFem = (v: RegExpExecArray | null): boolean =>
  !!v && v[3] === "ت" && (v[5].startsWith("ي") || (v[4].endsWith("ي") && v[5].startsWith("ن")));
/** «يستقبل», and any other verb said of him right after his name. «يوم», «يعني» are not. */
const HE = /^(?!يوم|يعني|يمين|يسار|يمكن|يدوي)[هحب]?ي\p{L}{2,}$/u;
/** The one who goes there also does what comes next: «يمر الخياط ياخذ الثياب», and not «يكلم الفني يصلح». */
const GOES = is("قدر|عرف|رجع|جي|يجي|روح|نزل|طلع|خرج|دخل|مر|عدي|حاول|لحق|اخد|اخذ|سافر");
const SUBORDINATE = is("[وف]?(?:عشان|علشان|لان|لانه|لانها|لما|اللي|الي)");
const LEADS = is("لو|اذا|هل|ان|انه|انها|يمكن|بس|كمان|برضه|برضو|عشان|علشان");
/** «تاخد بالها من نفسها»: every word of it would have to change. */
const OF_THEMSELF = is("[وب]?(?:بال|نفس|حساب|صحت|روح)(?:ه|ها|هم)");
const NOW = is("الحين|الحينه|دلوقتي|دلوقت|حالا|فورا|بسرعه|ضروري|النهارده|اليوم|بكره|بكرا|باجر");

const STATEMENT_BLOCK = has("كان|كانت|كانوا|كنت|امس|امبارح|البارح|اللي فات|قبل كده|قال|قالت|قالوا|قالي|قالتلي|قاللي|بيقول|بتقول");
const HABITUAL = /(?:^|\s)(?:كل يوم|كل اسبوع|دايما|دائما|عاده|يوميا)(?=\s|$)/;
const ON_ME = is("عليه|عليها|عليهم");
const NEG = is("لا|ما|مش|مو");
const REMIND_NEG = is("لا|ما");
const FORGET_VERB = /^تنس(?:ي|ين|وا|ون|اش|يش|وش)?$/;
const DONT_FORGET = /^(?:ما|م)تنس(?:ي|اش|يش|وش)$/;
const KIN_POSS = /^([وفبكل]?(?:جدت|عمت|خالت|والدت|زوجت|أخت|اخت|بنت|مرات|أبو|ابو|أخو|اخو|والد|ابن|جوز|زوج|عيال|ولاد|أم|ام))(ها|ه|هم)$/u;
const NOT_CHORE = is("(?:ال)?(?:دين|قسط|فلوس|سلف|امتحان|اختبار|مخالفه|قضيه|قرض|حراره|سخونه|تعب|ضغط|سكر|ميعاد|موعد|حق|غالي|صعب|تقيل|كتير|شغل|زحمه)");
const TAKES_OBJ = is("[وف]?[هحب]?[يتن]?(?:ودي|وصل|اخد|اخذ|جيب|ييب|زور|قابل|ساعد|شوف|كلم|ستلم|سلم|خلي|عطي|ادي|جلس|قعد)(?:ها|هم|ه)?|مع|عند|ويا");
const POLITE_ONE = is("تكفي|تكفين|بالله|لاهنت|لاهنتي|معلش");
const POLITE_TWO = /^(?:لو سمحت|لو سمحتي|من فضلك|بعد اذنك)$/;
const IMP_UNAMB = is("جب|هات|هاتي|جيبي|ييبي|اشتر|اشتري|خذي|خدي|وصلي|اعمل|اعملي|سو|سوي|رتبي|جهزي|كلمي|دقي|شيكي|عبي");
const IMP_AMB = is("جيب|ييب|خذ|خد|ود|ودي|وصل|مر|رتب|جهز|كلم|دق|شيك|عب");
const IMP_FEM_ONLY = is("هاتي|جيبي|ييبي|خذي|خدي|وصلي|اعملي|رتبي|جهزي|كلمي|دقي|شيكي");
const IMP_TO_YOU: Record<string, readonly [string, string, string]> = {
  جب: ["تجيب", "تجيبي", "تجيبين"], جيب: ["تجيب", "تجيبي", "تجيبين"],
  هات: ["تجيب", "تجيبي", "تجيبين"], هاتي: ["تجيبي", "تجيبي", "تجيبين"],
  جيبي: ["تجيبي", "تجيبي", "تجيبين"],
  ييب: ["تييب", "تييبي", "تييبين"], ييبي: ["تييبي", "تييبي", "تييبين"],
  اشتر: ["تشتري", "تشتري", "تشترين"], اشتري: ["تشتري", "تشتري", "تشترين"],
  خذ: ["تاخذ", "تاخذي", "تاخذين"], خد: ["تاخد", "تاخدي", "تاخدين"],
  خذي: ["تاخذي", "تاخذي", "تاخذين"], خدي: ["تاخدي", "تاخدي", "تاخدين"],
  ود: ["تودي", "تودي", "تودين"], ودي: ["تودي", "تودي", "تودين"],
  وصل: ["توصل", "توصلي", "توصلين"], وصلي: ["توصلي", "توصلي", "توصلين"],
  مر: ["تمر", "تمري", "تمرين"],
  رتب: ["ترتب", "ترتبي", "ترتبين"], رتبي: ["ترتبي", "ترتبي", "ترتبين"],
  جهز: ["تجهز", "تجهزي", "تجهزين"], جهزي: ["تجهزي", "تجهزي", "تجهزين"],
  كلم: ["تكلم", "تكلمي", "تكلمين"], كلمي: ["تكلمي", "تكلمي", "تكلمين"],
  دق: ["تدق", "تدقي", "تدقين"], دقي: ["تدقي", "تدقي", "تدقين"],
  شيك: ["تشيك", "تشيكي", "تشيكين"], شيكي: ["تشيكي", "تشيكي", "تشيكين"],
  عب: ["تعبي", "تعبي", "تعبين"], عبي: ["تعبي", "تعبي", "تعبين"],
  سو: ["تسوي", "تسوي", "تسوين"], سوي: ["تسوي", "تسوي", "تسوين"],
  اعمل: ["تعمل", "تعملي", "تعملين"], اعملي: ["تعملي", "تعملي", "تعملين"],
};

/** «يجيب» → «تجيب», «تجيب» → «تجيبي» (Gulf «تجيبين»), and nothing before the verb after «تقدر». */
export function toYou({ raw, word }: Token, woman: boolean, gulf: boolean): string {
  const bare = raw.replace(/^([وف]?)[هحب]?[يت](?=\p{L})/u, "$1ت"), v = VERB.exec(word);
  if (!woman || !v) return bare;
  const core = /^([\p{L}]+)([^\p{L}]*)$/u.exec(bare), [, , , , stem, tail] = v;
  if (!core || /^(?:مر|وا|و|ون|ين)$/.test(stem === "مر" ? stem : tail) || tail.startsWith("ي") || (stem.endsWith("ي") && tail.startsWith("ن"))) return bare;
  const base = core[1].slice(0, core[1].length - tail.length), end = gulf ? "ين" : "ي";
  return (/[يىا]$/.test(base) ? base.slice(0, -1) : base) + end + tail + core[2];
}

/** One order in the words its reader sees: «تقدر تجيب التمر والحلا وتمر الخياط تاخذ الثياب؟». null = no verb there. */
export function words(body: readonly Token[], several: boolean, wish: boolean, book: Book, gulf: boolean, secondPerson = false): string | null {
  let i = 0;
  while (i < body.length && LEADS.test(body[i].word)) i++;
  // «يشوف لو يقدر يحضر»: what they are asked is whether they can.
  if (/^[يت]شوف$/.test(body[i]?.word ?? "") && is("لو|اذا|ان").test(body[i + 1]?.word ?? "")) i += 2;
  const when: Token[] = [];
  while (i < body.length && NOW.test(body[i].word)) when.push(body[i++]);
  const first = body[i], known = first && VERB.exec(first.word);
  if (body.some((x) => OF_THEMSELF.test(x.word))) return null;
  if (!first || !(known || (!wish && HE.test(first.word))) || known?.[1]) return null;
  const woman = !several && (secondPerson
    ? is2ndFem(known) || body.some((x) => is2ndFem(VERB.exec(x.word)))
    : first.word.replace(/^[هحب](?=ت)/, "").startsWith("ت"));
  const can = known?.[4] === "قدر";
  const mine = known?.[3] ?? (woman ? "ت" : "ي");
  const out = [...when.map((x) => x.raw), toYou(first, woman, gulf)];
  let goes = !known || GOES.test(known[4]), other: string | null = null, sub = false, seenPerson = false;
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
    } else if (personAt(body, j, book, false, true)) {
      goes = false;
      seenPerson = true;
    } else if (!seenPerson && other === null) {
      const core = /^([\p{L}]+)([^\p{L}]*)$/u.exec(x.raw);
      const km = core && KIN_POSS.exec(core[1]);
      const expect = several ? "هم" : woman ? "ها" : "ه";
      if (km && km[2] === expect && !(/(?:^|[وفبكل])[أا]م$/.test(km[1]) && km[2] === "ه")) {
        out.push(`${km[1]}${several ? "كم" : "ك"}${core[2]}`);
        seenPerson = true;
        goes = false;
        continue;
      }
    }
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
  const plainAll = plain(said);
  const statementBlocked = STATEMENT_BLOCK.test(plainAll) || HABITUAL.test(plainAll) || PRIVATE.test(plainAll) || sensitiveTopic(said);
  type Mode = "explicit" | "on" | "stmt_verb" | "imp" | "remind";
  interface Found { at: number; from: number; to: Person[]; group: string | null; wish: boolean; mode: Mode; fem?: boolean; plural?: boolean; impWord?: string }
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
      found.push({ at: i, from: at.next, to: at.people, group, wish, mode: "explicit" });
      i = at.next - 1;
      continue;
    }
    const prevWord = i > 0 ? t[i - 1].word : "";
    const blockedBefore = i > 0 && (NOT_SAID.test(prevWord) || NEG.test(prevWord));
    // «على سعد التموين والموية»: preposition على before a relative.
    if (!statementBlocked && !blockedBefore && /^(?:و?علي)$/.test(w) && !personAt(t, i, book, false, i > 0)) {
      const p = personAt(t, i + 1, book, false, false);
      const nextW = t[p?.next ?? -1]?.word ?? "";
      if (p && nextW && !NOT_CHORE.test(nextW) && !/^\d/.test(nextW) && !NEG.test(nextW)) {
        found.push({ at: i, from: p.next, to: [p.person], group: null, wish: false, mode: "on", fem: false, plural: false });
        i = p.next - 1;
        continue;
      }
    }
    const person = !blockedBefore ? personAt(t, i, book, false, i > 0) : null;
    if (person) {
      const after = t[person.next]?.word ?? "";
      // «سعد عليه التموين والموية» / «أم سعد عليها …»
      if (!statementBlocked && ON_ME.test(after)) {
        const firstItem = t[person.next + 1]?.word ?? "";
        if (firstItem && !NOT_CHORE.test(firstItem) && !/^\d/.test(firstItem) && !NEG.test(firstItem)) {
          found.push({
            at: i, from: person.next + 1, to: [person.person], group: null, wish: false,
            mode: "on", fem: after === "عليها", plural: after === "عليهم",
          });
          i = person.next;
          continue;
        }
      }
      // «وفيصل تكفى جب شاي وقهوة معك»: direct imperative address.
      let impAt = person.next, hasPolite = prevWord === "يا", politeFem = false;
      if (POLITE_ONE.test(t[impAt]?.word ?? "")) {
        hasPolite = true;
        politeFem = /ين$|تي$/.test(t[impAt].word);
        impAt++;
      } else if (t[impAt] && t[impAt + 1] && POLITE_TWO.test(`${t[impAt].word} ${t[impAt + 1].word}`)) {
        hasPolite = true;
        politeFem = /تي$/.test(t[impAt + 1].word);
        impAt += 2;
      }
      const impW = t[impAt]?.word ?? "";
      if ((IMP_UNAMB.test(impW) || (hasPolite && IMP_AMB.test(impW))) && t[impAt + 1]?.word && !NEG.test(t[impAt + 1].word)) {
        found.push({
          at: i, from: impAt + 1, to: [person.person], group: null, wish: false,
          mode: "imp", impWord: impW, fem: politeFem || IMP_FEM_ONLY.test(impW),
        });
        i = impAt;
        continue;
      }
      // «وسعد لا تنسى اللحم والخضار» / «كريم ماتنساش العيش»
      const remNext = t[impAt + 1]?.word ?? "";
      const twoWordRem = REMIND_NEG.test(impW) && FORGET_VERB.test(remNext);
      const oneWordRem = DONT_FORGET.test(impW);
      if (twoWordRem || oneWordRem) {
        const bodyStart = twoWordRem ? impAt + 2 : impAt + 1;
        const verbTok = t[twoWordRem ? impAt + 1 : impAt];
        const rawVerb = verbTok.raw.replace(/[^\p{L}]+$/gu, "");
        if (t[bodyStart]?.word) {
          const plural = /(?:وا|ون|وش)$/.test(verbTok.word);
          const fem = !plural && (politeFem || /(?:ي|ين|يش)$/.test(rawVerb));
          found.push({
            at: i, from: bodyStart, to: [person.person], group: null, wish: false,
            mode: "remind", fem, plural,
          });
          i = bodyStart - 1;
          continue;
        }
      }
      // «نورة تجلس مع جدتها…»: bare present verb (no و/ف prefix, no ه/ح/ب future prefix).
      // A person right after «تودي/يودي/مع…» is the object of the clause before it, not a new order.
      const startsClause = found.length === 0 || w.startsWith("و") || /[،,.:؛!]\s*$/.test(t[i - 1]?.raw ?? "");
      const v = VERB.exec(after);
      if (!statementBlocked && startsClause && !TAKES_OBJ.test(prevWord) && v && v[1] === "" && v[2] === "") {
        found.push({ at: i, from: person.next, to: [person.person], group: null, wish: false, mode: "stmt_verb" });
        i = person.next - 1;
        continue;
      }
    }
    if (found.length && w.length > 1 && w.startsWith("و") && !VERB.test(w)) {
      // «… وأبو يوسف يروح البنك»: the verb before it still holds.
      const next = personAt(t, i, book, false, true);
      if (next && /^(?!ل)/.test(w) && VERB.exec(t[next.next]?.word ?? "")?.[1] === "") {
        found.push({ at: i, from: next.next, to: [next.person], group: null, wish: found.at(-1)!.wish, mode: "explicit" });
        i = next.next - 1;
      }
    }
  }
  if (!found.length || (found.length === 1 && found[0].wish)) return null;
  const statement = found.every((f) => f.mode === "on" || f.mode === "stmt_verb");
  if (statement) {
    const distinct = new Set(found.flatMap((f) => f.to.map((p) => p.id ?? p.name)));
    if (distinct.size < 2) return null;
  }
  const ends = (x: Token) => /[.!\n]$/.test(x.raw);
  // «… وسجل ٥٠ جنيه قهوة»: from there on it is said to Zad, not to them.
  const toZad = ({ word }: Token) => [word, word.replace(/لي$/, "")].some((w) => ZAD_VERB.test(w) || (w.startsWith("و") && LEADS_WITH_ORDER.test(w.slice(1))));
  const msgSecondPerson = found.some((f) => f.mode === "imp" || f.mode === "remind" || (f.mode === "stmt_verb" && is2ndFem(VERB.exec(t[f.from]?.word ?? ""))));
  const orders: FamilyAsk[] = [], around: Token[][] = [t.slice(0, found[0].at)];
  const aroundText = rawOf(around[0]).trim();
  let more = false;
  for (const [k, o] of found.entries()) {
    const part = t.slice(o.from, found[k + 1]?.at), last = part.findIndex(ends), own = part.findIndex(toZad);
    const negRem = part.findIndex((x, j) => {
      if (!x.word.startsWith("و")) return false;
      const p = personAt(part, j, book, false, true);
      return !!p && NEG.test(part[p.next]?.word ?? "") && !!part[p.next + 1]?.word;
    });
    const end = Math.min(last < 0 ? part.length : last + 1, own < 0 ? part.length : own, negRem < 0 ? part.length : negRem);
    const body = part.slice(0, end).filter((x) => x.word);
    if (end < part.length) around.push(part.slice(end));
    more ||= own >= 0 || negRem >= 0;
    while (body.length && is("و|كمان|برضه|برضو").test(body.at(-1)!.word)) body.pop();
    const several = !!o.group || o.to.length > 1;
    let text: string | null = null, reminder = false, aboutText: string | undefined;
    if (o.mode === "on") {
      if (about(rawOf(body)).length >= 1) {
        const prefix = o.plural ? "عليكم" : o.fem && !gulf ? "عليكي" : "عليك";
        text = asked(`${prefix} ${rawOf(body)}`);
      }
    } else if (o.mode === "imp" && o.impWord) {
      const forms = IMP_TO_YOU[o.impWord];
      if (forms && body.length > 0) {
        const verb = o.fem ? (gulf ? forms[2] : forms[1]) : forms[0];
        const you = o.fem ? (gulf ? "تقدرين" : "تقدري") : "تقدر";
        text = asked(`${you} ${verb} ${rawOf(body)}`);
      }
    } else if (o.mode === "remind") {
      if (about(rawOf(body)).length >= 1) {
        const plural = several || !!o.plural;
        const clauseSecondPerson = true;
        if (VERB.exec(body[0].word)) {
          text = words(body, plural, false, book, gulf, clauseSecondPerson);
        } else {
          const verb = plural ? (gulf ? "تجيبون" : "تجيبوا") : o.fem ? (gulf ? IMP_TO_YOU.جب[2] : IMP_TO_YOU.جب[1]) : IMP_TO_YOU.جب[0];
          const you = plural ? (gulf ? "تقدرون" : "تقدروا") : o.fem ? (gulf ? "تقدرين" : "تقدري") : "تقدر";
          text = asked(`${you} ${verb} ${rawOf(body)}`);
        }
        reminder = true;
        aboutText = rawOf(body);
      }
    } else {
      const clauseSecondPerson = msgSecondPerson || (o.at > 0 && t[o.at - 1]?.word === "يا") || body.some((x) => /^(?:انت|انتي|معك|عندك|عليك|لك)$/.test(x.word));
      text = words(body, several, o.wish, book, gulf, clauseSecondPerson);
    }
    if (!text) return null;
    // «اسأل بدر يخلصهم», «الفني جاي الاتنين، شوف هالة تستنى»: they have to read what it is about.
    let context = "";
    if (about(rawOf(body)).length < 2 && o.mode === "explicit") {
      const barePronoun = body.some((x) => /^(?:ها|هم|ه|هولي|هالي|هوله|هاله|هالها)$/.test(VERB.exec(x.word)?.[5] ?? ""));
      const hasZadBefore = k === 0 && (around[0].some(toZad) || SPENT.test(plain(rawOf(around[0])).replace(IN_HAND, " ")));
      if (hasZadBefore && barePronoun) return null;
      context = k === 0 ? tidy(rawOf(around[0])) : "";
      if (context && (PRIVATE.test(plain(context)) || sensitiveTopic(context))) return null;
      if (!context && barePronoun) return null;
      if (context) around[0] = [];
    }
    orders.push({
      to: o.to, group: o.group, text: context ? `${context}، ${text}` : text,
      ...(reminder ? { reminder: true, about: aboutText } : {}),
    });
  }
  const rest = around.map((c) => plain(rawOf(c)).replace(IN_HAND, " ").trim()).filter(Boolean);
  const said_ = rest.flatMap((r) => r.split(" ")).filter((w) => w && ![SMALL, WHEN, FILLER, NOW].some((r) => r.test(w)) && !/^(?:لل|ال|ب)?\S{0,2}$/.test(w));
  const whole = !more && said_.length <= 2 && !rest.some((r) => SPENT.test(r) || parseFastPath(r));
  return { orders, whole, ...(statement ? { statement: true } : {}), ...(aroundText ? { around: aroundText } : {}), ...(more ? { more: true } : {}) };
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
  const t = tokens(said), w = t.map((x) => x.word), p = w.join(" ");
  if (w.some((x, i) => ORDER.test(x) || (WISH.test(x) && w.slice(i + 2, i + 5).some((v) => VERB.test(v))))) return true;
  if (w.some((x) => /^[وف]?(?:عليه|عليها|عليهم)$/.test(x)) || w.filter((x) => /^[وف]?علي$/.test(x)).length >= 2) return true;
  if (w.filter((x) => { const v = VERB.exec(x); return !!v && v[2] === ""; }).length >= 2) return true;
  if (w.some((x, i) => POLITE_ONE.test(x) || DONT_FORGET.test(x) || (REMIND_NEG.test(x) && FORGET_VERB.test(w[i + 1] ?? "")))) return true;
  if (t.some((x, i) => IMP_UNAMB.test(x.word) && !/^[أإ]/.test(x.raw) && !(i > 0 && WISH.test(w[i - 1])))) return true;
  return /(?:^|\s)(?:لو سمحت|لو سمحتي|من فضلك|بعد اذنك)(?=\s|$)/.test(p);
}

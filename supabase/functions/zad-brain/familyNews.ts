// «ما بروم اجيب حمودي»: somebody says they can no longer do what the home counts on. Nobody asked, so there is nothing to close
// (familyReport.ts); this reads it so that Zad can offer to tell. What is returned is what goes out: what changed, never why.

import { type Book, namedIn, type Person, personAt, plain, PRIVATE, rawOf, type Token, tokens, WHEN } from "./familyQuestion.ts";
import { VERB, words as orderWords } from "./familyOrders.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

export interface News {
  text: string;
  /** Who it is about: never the one told. */
  about: Array<string | null>;
  /** Handed to one person at home in the same message: offer to ask them instead of telling the rest. */
  ask?: { to: Person; text: string };
}

const CANT = "(?:(?:مش|مو|مب|ما|م) ?(?:[هحب]ا?)?ا?(?:قدر|روم|لحق|عرف)ش?|(?:مش|مو|ماني|مانيب|منيب) قادره?|(?:ما ?)?(?:هي|ي)مديني)";
const ACT = "(?:[هحب]ا?)?(?:ا?وصل|ا?جيب|ا?خ[دذ]|ا?ودي|ا?مر|ا?روح|استقبل|استلم|ا?رجع|ا?قعد|ا?ذاكر|ا?حضر)";
const TRIGGERS = [
  new RegExp(`^و?${CANT} (?:ان |اني )?${ACT}(?= |$)`),
  /^(?:انا اللي|خلاص انا) [هحب]?(?:ا?جيب|ا?وصل|ا?خ[دذ])(?= |$)/,
  /^(?:انا )?(?:غيرت|قدمت|اخرت|اجلت|لغيت|نقلت) (?:ميعاد|معاد|موعد|درس|تمرين)(?= |$)/,
];
/** «ميرة تاخذ سيارتي وتمر على حمودي»: said after a name, and only when it is in the speaker's own car or place. */
const TAKES = /^(?:[هحب])?[تي](?:ا?خ[دذ]|جيب|وصل|مر)(?= |$)/;
const MINE = /(?:^| )(?:سيارتي|عربيتي|مكاني|بدالي|بدلي)(?= |$)/;
/** Their own flight moved: the one reason that is itself the news. */
const FLIGHT = /^(?:ا?ت?(?:قدم|اخر|اجل|لغ)\S* )?(?:رحلتي|طيارتي)(?= |$)/;
const MOVED = /(?:^| )\S?(?:قدم|اخر|اجل|لغ)\S*(?= |$)/;
/** All that may follow the last name or the flight: a place or a time. Anything else may be the reason. */
const TAIL = new RegExp(
  "^(?:[0-9][0-9:. ]*|(?:[وبلع]?(?:ال)?|لل)(?:مدرسه|حضانه|روضه|نادي|تمرين|درس|مطار|بيت|دوام|جامعه|مدرستها|مدرسته|بكره|بكرا|باجر|يوم|نهارده|ليله|صبح|ظهر|عصر|مغرب|عشا|مسا|ليل|" +
    "دكتور|دكتوره|طبيب|طبيبه|عياده|مستشفي|معمل|صيدليه|اشعه|موعد|ميعاد|معاد|كشف|مراجعه|سوق|مول|جمعيه|مركز|بنك|مكتب|محطه|مسجد|جامع|جيم|محل|خياط|" +
    "ساعه|احد|اثنين|اتنين|ثلاثا|تلات|اربعا|خميس|جمعه|سبت)|من|الي|لين|علي|في|عند|قبل|بعد|غير|الا)$",
);
/** «غير بعد …», «من …»: a clause cut right after one of these says something else. */
const OPEN = /^(?:من|الي|لين|علي|في|عند|قبل|بعد|غير|الا)$/, LIMIT = /^(?:غير|الا)$/;
/** All that may stand between «مش هقدر» and the last name: anything else («هدية», «تعبان») may be a surprise or the reason. */
const WITH = /^(?:و|ولا|مع|ويا|دوا|دواء|علاج|اوراق|ورق|انا|ان|اني|قادر|قادره)$/;
const THING = /^(?:دوا|دواء|علاج|اوراق|ورق)$/;
/** Where a reason starts, with or without a comma before it. */
const WHY = /^[وف]?(?:عشان|علشان|لان\S*|بسبب|اصل\S*|عندي|عندنا|ورايا|وراي|طلعلي|جالي)$/;
const UNSURE = /(?:^| )[وف]?(?:لو|اذا|ان كان|كنت|كان|يمكن|هل|ليه|ليش)(?= |$)/;

const words = (list: readonly Token[]) => list.map((t) => t.word).join(" ");

function clausesOf(said: string): Token[][] {
  const sentences = said.split(/(?<=[؟?!.\n])/).filter((s) => !/[؟?]/.test(s));
  return sentences.flatMap((s) => s.split(/[،,.؛!\n…]+/)).flatMap((c) => {
    const out: Token[][] = [[]];
    for (const t of tokens(c.replace(/[«»"]/g, " "))) WHY.test(t.word) ? out.push([]) : t.word && out.at(-1)!.push(t);
    return out.filter((x) => x.length);
  });
}

function handoverStartsAt(c: readonly Token[], i: number, book: Book): boolean {
  const t = c[i];
  if (!t) return false;
  let j = i;
  if (t.word === "و") j++;
  else if (t.word.startsWith("و") && !personAt(c, i, book, false, false)) {
    const rest = c.slice(i);
    const letIt = /^وخلي?$/.test(t.word);
    if (letIt) {
      const p = personAt(rest, 1, book, false, true);
      return !!(p && VERB.exec(rest[p.next]?.word ?? "")?.[1] === "");
    }
    const p = personAt(rest, 0, book, false, true);
    return !!(p && VERB.exec(rest[p.next]?.word ?? "")?.[1] === "");
  } else if (!/^و?خلي?$/.test(t.word)) return false;
  if (c[j] && /^و?خلي?$/.test(c[j].word)) j++;
  const p = personAt(c, j, book, false, true);
  return !!(p && VERB.exec(c[p.next]?.word ?? "")?.[1] === "");
}

function splitInlineHandovers(clauses: readonly Token[][], book: Book): Token[][] {
  const out: Token[][] = [];
  for (const c of clauses) {
    const trigAt = c.findIndex((_, i) => TRIGGERS[0].test(words(c.slice(i))));
    if (trigAt < 0) {
      out.push(c);
      continue;
    }
    let splitAt = -1;
    for (let i = trigAt + 1; i < c.length; i++) {
      if (namedIn(words(c.slice(trigAt, i)), book).ids.length > 0 && handoverStartsAt(c, i, book)) {
        splitAt = i;
        break;
      }
    }
    if (splitAt > 0) out.push(c.slice(0, splitAt), c.slice(splitAt));
    else out.push(c);
  }
  return out;
}

/** The clause from [from] to its last anchor, then places and times only. null = the cut would change what was said. */
function cutEnd(c: readonly Token[], to: number): number | null {
  let end = to;
  while (end < c.length && TAIL.test(c[end].word)) end++;
  while (end > to && OPEN.test(c[end - 1].word)) if (LIMIT.test(c[--end].word)) return null;
  return end;
}

function cut(c: readonly Token[], from: number, to: number): string | null {
  const end = cutEnd(c, to);
  return end === null ? null : c.slice(from, end).map((t) => t.raw).join(" ");
}

/** Only the act, names, places and times up to [to]. */
function onlyTheAct(c: readonly Token[], from: number, to: number, book: Book): boolean {
  const cant = new RegExp(`^و?${CANT}$`), act = new RegExp(`^و?(?:${ACT}|(?:غيرت|قدمت|اخرت|اجلت|لغيت|نقلت|ميعاد|معاد|موعد|اللي|خلاص))$`);
  for (let i = from; i < to;) {
    const at = personAt(c, i, book, false, true);
    if (at) i = at.next;
    else if (cant.test(words(c.slice(i, i + 2)))) i += 2;
    else if ([cant, act, WITH, TAIL].some((re) => re.test(c[i].word))) i++;
    else return false;
  }
  return true;
}

type Handover =
  | { kind: "none" }
  | { kind: "invalid" }
  | { kind: "ok"; to: Person; body: Token[] };

function parseHandover(c: readonly Token[], book: Book): Handover {
  if (!c.length || UNSURE.test(words(c)) || /(?:^| )كل يوم(?= |$)/.test(words(c))) return { kind: "none" };
  // «أو سامي يوديها» / «ولا سامي يوديها» as a second clause after a handover
  if (/^(?:او|ولا)$/.test(c[0].word)) {
    let j = 1;
    if (c[j] && /^و?خلي?$/.test(c[j].word)) j++;
    const p = personAt(c, j, book, false, true);
    if (p && VERB.exec(c[p.next]?.word ?? "")?.[1] === "") return { kind: "invalid" };
  }
  let i = 0;
  if (c[i].word === "و") i++;
  if (c[i] && /^و?خلي?$/.test(c[i].word)) i++;
  const at = personAt(c, i, book, false, true);
  if (!at) return { kind: "none" };
  // Check for another person before the verb («كريم أو سامي يوديها», «كريم وسامي يودوها»)
  const firstVerb = c.findIndex((t, j) => j >= at.next && VERB.exec(t.word)?.[1] === "");
  if (firstVerb > at.next) {
    for (let j = at.next; j < firstVerb; j++) {
      if (personAt(c, j, book, false, true)) return { kind: "invalid" };
    }
    return { kind: "none" };
  }
  if (firstVerb < 0) {
    // «كريم وسامي يودوها» / «كريم أو سامي يودوها»: plural defective verbs don't match VERB's stem.
    const second = /^(?:و|او|ولا)$/.test(c[at.next]?.word ?? "")
      ? personAt(c, at.next + 1, book, false, false)
      : c[at.next]?.word.startsWith("و") && !personAt(c, at.next, book, false, false)
        ? personAt(c, at.next, book, false, true)
        : null;
    if (second && /^[هحب]?[يت]\p{L}{2,}و(?:ا|ها|هم|ه)?$/u.test(c[second.next]?.word ?? "")) return { kind: "invalid" };
    return { kind: "none" };
  }
  if (at.person.id === null || at.person.id === "?") return { kind: "invalid" };
  return { kind: "ok", to: at.person, body: c.slice(at.next) };
}

interface Refusal {
  object: Token[];
  objectId: Person["id"];
  place: Token[];
}

function stripTail(raw: string, tail: string): string {
  return tail ? raw.replace(new RegExp(`${tail.split("").join("\\p{M}*")}(?=\\p{M}*[^\\p{L}\\p{N}]*$)`, "u"), "") : raw;
}

function keepPlace(place: readonly Token[], rest: readonly Token[]): Token[] {
  const restWords = new Set(rest.map((t) => t.word));
  const hasWhen = rest.some((t) => WHEN.test(t.word));
  const kept = place.filter((t) => !restWords.has(t.word) && !(hasWhen && WHEN.test(t.word)));
  while (kept.length && OPEN.test(kept.at(-1)!.word)) kept.pop();
  return kept;
}

function buildAskText(h: { to: Person; body: Token[] }, r: Refusal, book: Book, gulf: boolean): string | null {
  const vi = VERB.exec(h.body[0].word)?.[4] === "قدر" && h.body[1] && VERB.test(h.body[1].word) ? 1 : 0;
  const v = VERB.exec(h.body[vi].word);
  if (!v) return null;
  const tail = v[5];
  let filled: Token[] | null = null;
  if (tail === "ها" || tail === "ه" || tail === "هم") {
    const rest = h.body.slice(vi + 1);
    if (!rest.every((t) => TAIL.test(t.word) || MINE.test(t.word)) || cutEnd(rest, 0) === null) return null;
    const bareVerb: Token = { raw: stripTail(h.body[vi].raw, tail), word: h.body[vi].word.slice(0, h.body[vi].word.length - tail.length) };
    filled = [...h.body.slice(0, vi), bareVerb, ...r.object, ...keepPlace(r.place, rest), ...rest];
  } else if (tail === "" && /^علي(?:ها|ه|هم)$/.test(h.body[vi + 1]?.word ?? "")) {
    const rest = h.body.slice(vi + 2);
    if (!rest.every((t) => TAIL.test(t.word) || MINE.test(t.word)) || cutEnd(rest, 0) === null) return null;
    filled = [...h.body.slice(0, vi + 1), { raw: "على", word: "علي" }, ...r.object, ...keepPlace(r.place, rest), ...rest];
  } else if (tail === "") {
    const p = personAt(h.body, vi + 1, book, false, false);
    if (p && p.person.id === r.objectId) {
      const rest = h.body.slice(p.next);
      if (!rest.every((t) => TAIL.test(t.word) || MINE.test(t.word)) || cutEnd(rest, 0) === null) return null;
      filled = [...h.body.slice(0, p.next), ...(rest.length ? rest : keepPlace(r.place, rest))];
    }
  }
  if (!filled) return null;
  const askText = orderWords(filled, false, false, book, gulf);
  return askText && askText.length <= 300 && !sensitiveTopic(askText) ? askText : null;
}

/** Cheap: nothing of the home is read for a message that cannot be news. */
export const mayBeNews = (said: string): boolean =>
  /قدر|روم|لحق|عرف|يمديني|سيارتي|عربيتي|مكاني|بدالي|بدلي|انا اللي|خلاص انا|غيرت|قدمت|اخرت|اجلت|لغيت|نقلت/.test(plain(said));

/** null = no such news, or any doubt. */
export function readNews(said: string, book: Book, gulf = false): News | null {
  if (said.length > 400 || PRIVATE.test(plain(said)) || /هه|😂|🤣/u.test(said)) return null;
  const parts: string[] = [], about: News["about"] = [];
  const refusals: Refusal[] = [];
  const handovers: Array<{ to: Person; body: Token[] }> = [];
  let found = false, refusalAmbiguous = false, invalidHandover = false;

  for (const c of splitInlineHandovers(clausesOf(said), book)) {
    const trigIdx = c.findIndex((_, i) => TRIGGERS.some((re) => re.test(words(c.slice(i)))));
    let at = trigIdx;
    let sliceIds = at >= 0 ? namedIn(words(c.slice(at)), book).ids : [];
    if (at >= 0 && !sliceIds.length) at = -1;
    let isMine = false;
    if (at < 0) {
      const all = namedIn(words(c), book).ids;
      if (all.length > 1 && MINE.test(words(c))) {
        const verb = c.findIndex((_, i) => i > 0 && TAKES.test(words(c.slice(i))));
        const who = verb > 0 ? namedIn(words(c.slice(0, verb)), book).ids.at(-1) : undefined;
        // From the name on: what the speaker says of themselves before it is not this news.
        if (who !== undefined) {
          at = c.findIndex((_, i) => personAt(c, i, book, false, true)?.person.id === who);
          if (at >= 0) {
            isMine = true;
            sliceIds = namedIn(words(c.slice(at)), book).ids;
          }
        }
      }
    }
    if (at >= 0) {
      let named = at;
      while (named < c.length && namedIn(words(c.slice(at, named)), book).ids.length < sliceIds.length) named++;
      if (!isMine && !onlyTheAct(c, at, named, book)) return null;
      if (UNSURE.test(words(c.slice(0, at + 1)))) return null;
      if (sensitiveTopic(rawOf(c.slice(at)))) return null;
      const end = cutEnd(c, named);
      if (end === null) return null;
      let part = c.slice(at, end).map((t) => t.raw).join(" ");
      if (c[at].word.startsWith("و") && (!isMine || !personAt(c, at, book, false, false))) {
        part = part.replace(/^و/, "");
      }
      found = true;
      about.push(...sliceIds);
      parts.push(part);

      if (!isMine && TRIGGERS[0].test(words(c.slice(at)))) {
        if (sliceIds.length > 1) {
          refusalAmbiguous = true;
        } else if (sliceIds.length === 1) {
          const objIdx = c.findIndex((_, i) => i >= at && i < named && personAt(c, i, book, false, true));
          if (objIdx >= 0) {
            const p = personAt(c, objIdx, book, false, true)!;
            const objStart = objIdx > at && THING.test(c[objIdx - 1].word) ? objIdx - 1 : objIdx;
            refusals.push({ object: c.slice(objStart, p.next), objectId: p.person.id, place: c.slice(p.next, end) });
          }
        }
      }
      continue;
    }

    const flight = c.findIndex((_, i) => FLIGHT.test(words(c.slice(i))));
    if (flight >= 0 && MOVED.test(words(c))) {
      const own = c.findIndex((t, i) => i >= flight && /^(?:رحلتي|طيارتي)$/.test(t.word));
      const part = cut(c, flight, own + 1);
      if (part) parts.push(part);
      continue;
    }

    const h = parseHandover(c, book);
    if (h.kind === "invalid") invalidHandover = true;
    else if (h.kind === "ok") handovers.push({ to: h.to, body: h.body });
  }

  if (!found) return null;
  const text = parts.join("، ");
  if (text.length > 300 || sensitiveTopic(text)) return null;

  if (handovers.length > 0 || invalidHandover) {
    if (invalidHandover || handovers.length !== 1 || refusals.length !== 1 || refusalAmbiguous) return null;
    const h = handovers[0], r = refusals[0];
    if (h.to.id === r.objectId) return null;
    const askText = buildAskText(h, r, book, gulf);
    if (!askText) return null;
    return { text, about, ask: { to: h.to, text: askText } };
  }

  return { text, about };
}

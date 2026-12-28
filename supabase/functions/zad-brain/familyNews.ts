// «ما بروم اجيب حمودي»: somebody says they can no longer do what the home counts on. Nobody asked, so there is nothing to close
// (familyReport.ts); this reads it so that Zad can offer to tell. What is returned is what goes out: what changed, never why.

import { type Book, namedIn, plain, PRIVATE, type Token, tokens } from "./familyQuestion.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

export interface News {
  text: string;
  /** Who it is about: never the one told. */
  about: Array<string | null>;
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
  "^(?:[0-9]+|[وبلع]?(?:ال)?(?:مدرسه|حضانه|روضه|نادي|تمرين|درس|مطار|بيت|دوام|جامعه|مدرستها|مدرسته|بكره|بكرا|باجر|يوم|نهارده|ليله|صبح|ظهر|عصر|مغرب|عشا|مسا|ليل|" +
    "ساعه|احد|اثنين|اتنين|ثلاثا|تلات|اربعا|خميس|جمعه|سبت)|من|الي|لين|علي|في)$",
);
/** Where a reason starts, with or without a comma before it. */
const WHY = /^[وف]?(?:عشان|علشان|لان\S*|بسبب|اصل\S*|عندي|عندنا|ورايا|وراي|طلعلي|جالي)$/;
const UNSURE = /(?:^| )[وف]?(?:لو|اذا|ان كان|كنت|كان|يمكن|هل|ليه|ليش)(?= |$)/;

function clausesOf(said: string): Token[][] {
  const sentences = said.split(/(?<=[؟?!.\n])/).filter((s) => !/[؟?]/.test(s));
  return sentences.flatMap((s) => s.split(/[،,.؛!\n…]+/)).flatMap((c) => {
    const out: Token[][] = [[]];
    for (const t of tokens(c.replace(/[«»"]/g, " "))) WHY.test(t.word) ? out.push([]) : t.word && out.at(-1)!.push(t);
    return out.filter((x) => x.length);
  });
}

const words = (list: readonly Token[]) => list.map((t) => t.word).join(" ");

/** The clause from [from] to its last anchor, then places and times only. */
function cut(c: readonly Token[], from: number, to: number): string {
  while (to < c.length && TAIL.test(c[to].word)) to++;
  return c.slice(from, to).map((t) => t.raw).join(" ");
}

/** Cheap: nothing of the home is read for a message that cannot be news. */
export const mayBeNews = (said: string): boolean =>
  /قدر|روم|لحق|عرف|يمديني|سيارتي|عربيتي|مكاني|بدالي|بدلي|انا اللي|خلاص انا|غيرت|قدمت|اخرت|اجلت|لغيت|نقلت/.test(plain(said));

/** null = no such news, or any doubt. */
export function readNews(said: string, book: Book): News | null {
  if (said.length > 400 || PRIVATE.test(plain(said)) || /هه|😂|🤣/u.test(said)) return null;
  const parts: string[] = [], about: News["about"] = [];
  let found = false;
  for (const c of clausesOf(said)) {
    const all = namedIn(words(c), book).ids;
    /** How many words hold every name. */
    let named = 0;
    while (all.length && namedIn(words(c.slice(0, named)), book).ids.length < all.length) named++;
    let at = c.findIndex((_, i) => TRIGGERS.some((re) => re.test(words(c.slice(i)))));
    if (at >= 0 && !all.length) at = -1;
    if (at < 0 && all.length > 1 && MINE.test(words(c))) {
      const verb = c.findIndex((_, i) => i > 0 && TAKES.test(words(c.slice(i))));
      if (verb > 0 && namedIn(words(c.slice(0, verb)), book).ids.length) at = 0;
    }
    if (at >= 0) {
      if (UNSURE.test(words(c.slice(0, at + 1)))) return null;
      found = true;
      about.push(...all);
      parts.push(cut(c, at, named));
      continue;
    }
    const flight = c.findIndex((_, i) => FLIGHT.test(words(c.slice(i))));
    if (flight >= 0 && MOVED.test(words(c))) {
      const own = c.findIndex((t, i) => i >= flight && /^(?:رحلتي|طيارتي)$/.test(t.word));
      parts.push(cut(c, flight, own + 1));
    }
  }
  const text = parts.join("، ");
  return found && text.length <= 300 && !sensitiveTopic(text) ? { text, about } : null;
}

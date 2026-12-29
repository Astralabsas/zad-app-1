// «بدر رايح الصيدلية، والعيش لسه محدش خده»: one trip does both. Pure: the asker's own rows in, at most one offer out.
import type { AskRow } from "./execAgentAsk.ts";
import { about, agree, offerToAsk, plain } from "./familyQuestion.ts";
import { type Item, medical, partsOf, standing } from "./familyWork.ts";

export const TRIP_WORDS = "مشوار {going} على {name}.";
export const TRIP_ASK = "تقدر تجيب {also} في نفس المشوار؟";

// Its own endings: «تجيبي» and «تشترين» are asked of a woman.
const verb = (stems: string) => new RegExp(`^[وف]?[هحب]?[يت](${stems})(?:ي|ين|ن|و|وا|ون)?(?:لي|لنا|ه|ها|هم)?$`);
const FETCH = verb("جيب|ييب|شتري|شري"), GO = verb("روح|مر|عدي|نزل|طلع|خرج");
const SHOP = /(?:^| )[وفبل]?(?:ال|لل)?(?:صيدليه|سوبر|سوبرماركت|ماركت|محل|بقاله|مخبز|فرن|جمعيه|سوق)(?= |$)/;
/** Bringing somebody is a lift, not an errand. */
const PERSON = /^(?:ال)?(?:ماما|بابا|تيته|تيتا|جدو|امي|ابويا|ابوي|جدتي|جدي|جوزي|زوجي|مراتي|زوجتي|ابني|بنتي|اخويا|اخوي|اختي|عيال|ولاد|اولاد|بنات|فني|سباك|كهربائي|سواق)$/;
const URGENT = /(?:^| )[وف]?(?:ضروري|حالا|دلوقتي|الحين|بسرعه|مستعجل)(?= |$)/;
/** «قبل الغدا»: a trip with a time on it is not given a second stop. */
const BY_THEN = /(?:^| )قبل(?= |$)/;
const ONLINE = /(?:^| )(?:اونلاين|النت|التطبيق)(?= |$)/;

export interface Trip { name: string; going: string; also: string }
interface Read extends Item { of: AskRow; things: string[]; verb: string; object: string; who: string[] }

export function oneTrip(rows: readonly AskRow[], names: readonly string[], minor: (id: string) => boolean, over: (r: AskRow) => boolean = () => false): Trip | null {
  const now = standing(rows, names), before = new Map<string, string>();
  // When an earlier part of the same row was handed off, read its verb from the row itself.
  const verbBefore = (r: AskRow, part: string) => {
    let v = "";
    for (const x of partsOf(r.payload.question ?? "", names)) {
      if (x.text === part) return v;
      const w = x.text.split(/\s+/).find((s) => FETCH.test(plain(s)) || GO.test(plain(s)));
      if (w || x.verbs.length) v = w ? plain(w) : "";
    }
    return "";
  };
  const items: Read[] = now.items.flatMap((i) => {
    const of = rows.find((r) => r.id === i.row), p = partsOf(i.part, names)[0];
    if (!of || !p) return [];
    const said = i.part.split(/\s+/), at = said.findIndex((w) => FETCH.test(plain(w)) || GO.test(plain(w)));
    // «تجيب الدوا والعيش»: the bread has the verb said before it.
    const own = at >= 0 ? plain(said[at]) : p.verbs.length ? "" : before.get(i.row) ?? verbBefore(of, i.part);
    if (at >= 0 || p.verbs.length) before.set(i.row, own);
    const object = said.slice(at + 1).join(" ");
    return [{ ...i, of, things: about(object), verb: own, who: p.who, object }];
  });
  const isPerson = (i: Read) => {
    const first = plain(i.object).split(" ")[0] ?? "";
    return PERSON.test(first) || i.who.includes(first);
  };
  const fetches = (i: Read) => FETCH.test(i.verb) && !!i.object && !isPerson(i) && !ONLINE.test(plain(i.part));
  const same = (a: Read, b: Read) => a.things.some((w) => b.things.some((x) => agree(x, w)));
  // Whoever has been asked and has not answered is waited for, not asked around.
  const pending = (i: Read) => i.state === "wait" && !i.of.payload.answer && !i.of.payload.notes?.some((n) => !n.handed);
  for (const open of items) {
    if (open.own || (open.state !== "no" && open.state !== "wait")) continue;
    if (!fetches(open) || pending(open) || medical(open.part) || URGENT.test(plain(open.of.payload.question ?? ""))) continue;
    for (const going of items) {
      const to = going.of.to_user_id, name = going.of.payload.to_alias;
      if (going.own || going.state !== "yes" || !to || !name || to === going.of.from_user_id || minor(to) || !going.object) continue;
      // They may be back already, or in a hurry.
      const q = plain(going.of.payload.question ?? "");
      if (over(going.of) || URGENT.test(q) || BY_THEN.test(q)) continue;
      if (!fetches(going) && !(GO.test(going.verb) && SHOP.test(plain(going.part)))) continue;
      // They said no to it, or it is already with them or with somebody else.
      if (open.state === "no" && open.of.to_user_id === to) continue;
      if (items.some((o) => o !== open && same(open, o) && (pending(o) || o.state === "yes" || o.state === "done" || o.own || o.of.to_user_id === to))) continue;
      return { name, going: going.object, also: open.object };
    }
  }
  return null;
}

/** The last line of the plan, as readYesToOffer reads it back. */
export const tripLine = (t: Trip): string =>
  `${TRIP_WORDS.replace("{going}", t.going).replace("{name}", t.name)} ${offerToAsk([t.name], TRIP_ASK.replace("{also}", t.also))}`;

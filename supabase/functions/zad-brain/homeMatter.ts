// «التلاجة عطلت» is one open matter of the home (plan rows 4.1 and 4.3): kept, answered and closed by rules, because the first
// message about it got no model at all three times (evidence of 26/12). One living note in zad_memory per thing.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { parseAmountEgp } from "../_shared/arabicAmount.ts";
import { dayName, daysText, moneyIn } from "../_shared/arabicText.ts";
import { customerWords } from "../_shared/conversationLog.ts";
import type { DialectCode } from "../_shared/dialect.ts";
import { type FamilyScope, loadFamilyScope } from "../_shared/familyScope.ts";
import { inDialect } from "../_shared/gulfWording.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import { mentionsGlucose } from "../_shared/or/glucoseGuard.ts";
import { NO_PRICE_REPLY } from "./engineGuard.ts";
import { normalizeDigits } from "./fastPath.ts";
import { guaranteeUntil, statedPayDay } from "./saidToKeep.ts";
import { statedCash } from "./statedCash.ts";

const DAY = 86_400_000;
const plain = (s: string) =>
  normalizeDigits(String(s ?? "")).replace(/[\u064B-\u065F\u0670\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي")
    .replace(/ة/g, "ه").replace(/چ/g, "ج").toLowerCase().replace(/[^\S\n]+/g, " ").trim();

// ── the things ────────────────────────────────────────────────────────────────────────────────────────────────────────
export interface Thing { key: string; name: string; fem: boolean; service: boolean; words: string }
const thing = (key: string, name: string, words: string, service = false): Thing =>
  ({ key, name, words, service, fem: /ة$|^الكهربا$/.test(name) });
export const THINGS: readonly Thing[] = [
  thing("fridge", "التلاجة", "تلاجه|ثلاجه|براد"),
  thing("freezer", "الفريزر", "ديب فريزر|فريزر"),
  thing("washer", "الغسالة", "غساله"),
  thing("cooker", "البوتاجاز", "بوتاجاز|بوتجاز|فرن|طباخ"),
  thing("heater", "السخان", "سخان|قيزر"),
  thing("ac", "التكييف", "تكييف|تكيف|مكيف"),
  thing("car", "العربية", "عربيه|سياره|موتر"),
  thing("door", "الباب", "باب|قفل|كالون"),
  thing("lift", "الأسانسير", "اسانسير|مصعد"),
  thing("power", "الكهربا", "كهرباء|كهربا|نور", true),
  thing("water", "المية", "ميه|مياه|مويه|ماي|ماء", true),
  thing("gas", "الغاز", "غاز", true),
  // «سباكه» so the name in the note and in «الفني جه؟» finds it again.
  thing("plumbing", "السباكة", "سباكه|ماسوره|مواسير|انبوب|حنفيه|سيفون|خزان|بلاعه"),
  thing("net", "النت", "انترنت|نت|واي فاي|وايفاي|راوتر", true),
];

const ROOM = "(?:ال)?(?:بيت|شقه|صاله|اوضه|غرفه|مطبخ|حمام|مجلس|عماره)(?= |$)";
/** «التلاجة»، «تلاجتنا»، «تكييف الصالة». «تلاجة أمي» and «في التلاجة» are not our broken thing. */
const OURS = THINGS.map((t) => {
  const forms = t.words.split("|").flatMap((w) => {
    const stem = w.endsWith("ه") ? `${w.slice(0, -1)}ت` : w;
    if (t.service) return [`ال${w}`];
    // «ماسوره تحت الحوض»: a pipe is named by where it is.
    const at = t.key === "plumbing" ? [`${w} (?:تحت )?(?:ال)?حوض`] : [];
    return [`ال${w}`, `${stem}(?:ي|نا)`, `${w} ${ROOM}`, ...at];
  });
  return { t, re: new RegExp(`(?<=^| |^و| و)(?<!(?:^| )[وف]?(?:في|من|جوه|علي|ع|جنب|فوق|تحت|قدام) )(?:${forms.join("|")})(?= |$)`, "g") };
});
/** A thing in any form, whoever owns it: «عربية أخويا»، «غسالتهم». */
const NAMED = new RegExp(
  `(?:^|[ وفبل])(?:ال|لل)?(?:${
    THINGS.filter((t) => !t.service).flatMap((t) => t.words.split("|"))
      .map((w) => w.endsWith("ه") ? `${w}|${w.slice(0, -1)}ت(?:ها?|هم|كم?|ي|نا)` : `${w}(?:ها?|هم|كم?|ي|نا)?`).join("|")
  })(?= |$)`,
);
const ANY = THINGS.map((t) => ({ t, re: new RegExp(`(?:^|[ وفبل«])(?:ال|لل)?(?:${t.words})(?=[ »]|$)`) }));
/** The thing a title or a note names, in any form. */
export const thingIn = (text: string): Thing | null => ANY.find(({ re }) => re.test(plain(text)))?.t ?? null;

const TECH = "(?:ال)?(?:فني|صنايعي|سباك|كهربائي|كهربجي|ميكانيكي|نجار|مصلح)";
const REPAIR = new RegExp(`(?:^| )${TECH}(?= |$)|(?:^| )(?:ال)?(?:صيانه|تصليح|اصلاح)(?= |$)|technician|repair|plumber|electrician|mechanic`);
/** «فني التلاجة»، «تصليح التكييف». */
export const isRepairVisit = (title: string): boolean => REPAIR.test(plain(title));
const ABOUT = new RegExp(
  `(?:^|[ وفبل])(?:ال|لل)(?:${THINGS.map((t) => t.words).join("|")})(?=[ .،,؟?!]|$)|${TECH}|صلح|صليح|عطل|ضمان|كباس|(?:^| )عرفت البيت`,
);

// ── A. what was said ─────────────────────────────────────────────────────────────────────────────────────────────────
export type State = "broken" | "leaking" | "cut" | "due" | "fixed";
/** [thing] null = «الفني صلحها»: the one open matter of that gender. */
export interface MatterSaid { thing: Thing | null; fem: boolean; state: State; daysAgo: number }

const WORK = "(?:شتغل|برد|سخن|دور|قفل|فتح|غسل|عصر|ولع)";
interface Form { state: State; fem?: boolean; words: string; after?: true; service?: boolean; pronoun?: true; only?: string }
const FORMS: readonly Form[] = [
  { state: "broken", fem: true, words: "عطلت|اتعطلت|تعطلت|خربت|باظت|عطلانه|معطله|خربانه|بايظه|اتكسرت|انكسرت|مكسوره|اتحرقت|انحرقت|محروقه" },
  { state: "broken", fem: false, words: "عطل|اتعطل|تعطل|خرب|باظ|عطلان|معطل|خربان|بايظ|اتكسر|انكسر|مكسور|اتحرق|انحرق|محروق" },
  // «وقف التكييف» is an order and «وقفت العربية» is parking: only after the thing.
  { state: "broken", fem: true, words: "وقفت|علقت|معلقه", after: true },
  { state: "broken", fem: false, words: "وقف|علق|معلق|علقان", after: true },
  {
    state: "broken",
    words: `(?:مش|مو|موب) (?:شغاله?|ب[تي]${WORK}|(?:راضيه?|عايزه?|قادره?) [تي]${WORK})|ما ?ب[تي]${WORK}ش|مب[تي]${WORK}ش|ما [تي]${WORK}|` +
      `بطلت? [تي]${WORK}|رجعت? [تي]عطل|(?:فيها?|فيه) عطل`,
    after: true,
  },
  { state: "leaking", words: "ب?[تي](?:سرب|نقط|خر|هرب)|(?:فيها?|فيه) تسريب" },
  { state: "broken", words: "طف[اي](?= فجاه)|ب?[تي]طلع (?:ال)?هوا حار", after: true, only: "ac" },
  { state: "cut", fem: true, words: "قطعت|انقطعت|اتقطعت|مقطوعه|قاطعه|طفت|طافيه", service: true },
  { state: "cut", fem: true, words: "فصلت|فاصله", after: true, service: true },
  { state: "cut", fem: false, words: "قطع|انقطع|اتقطع|مقطوع|قاطع|طفي|طافي|فصل|فاصل|طايح|واقع", service: true },
  // «المية هتتقطع بكرة»: known before it happens.
  { state: "due", fem: true, words: "(?:[هح]|راح )ت[تن]?قطع", service: true },
  { state: "due", fem: false, words: "(?:[هح]|راح )ي[تن]?قطع", service: true },
  // «بتنقطع باجر» is said of tomorrow, «بتتقطع كل يوم» of every day.
  { state: "due", fem: true, words: "بت[تن]قطع(?=.* (?:بكره|بكرا|باجر)(?: |$))(?!.* (?:كل|دايما|علطول) )", service: true },
  { state: "due", fem: false, words: "بي[تن]قطع(?=.* (?:بكره|بكرا|باجر)(?: |$))(?!.* (?:كل|دايما|علطول) )", service: true },
  { state: "due", words: "(?:[هح]|راح )يقطعوا", service: true },
  { state: "fixed", fem: true, words: "اتصلحت|تصلحت|انصلحت|صلحها|صلحتها|صلحناها|صلحوها|رجعت تشتغل|اشتغلت تاني", pronoun: true },
  { state: "fixed", fem: false, words: "اتصلح|تصلح|انصلح|صلحه|صلحته|صلحناه|صلحوه|رجع يشتغل|اشتغل تاني", pronoun: true },
  { state: "fixed", words: "صلحت|صلحنا|صلحوا|صلح|غيرت|غيرنا|غيرناها|غيرناه|بدلنا|بدلناها|بدلناه" },
  { state: "fixed", fem: true, words: "رجعت(?! (?:[تي]عطل|عطل|وقف|خرب|باظ|قطع))|اشتغلت" },
  { state: "fixed", fem: false, words: "رجع(?! (?:[تي]عطل|عطل|وقف|خرب|باظ|قطع))|اشتغل" },
  { state: "fixed", words: "تعدل" },
  // «السباك خلص السخان» / «فني التكييف خلص وبدل القطعة»: finished with it.
  { state: "fixed", words: `(?<=${TECH}(?: \\S+)? )خلص` },
  { state: "fixed", fem: true, words: "جت", service: true },
  { state: "fixed", fem: false, words: "جه", service: true },
];
const STATES = FORMS.map((f) => ({ ...f, re: new RegExp(`(?<=^| |^و| و)(?:${f.words})(?= |$)`, "g") }));

const ADVICE =
  /(?:^| )[وف]?(?:طب |طيب )?(?:نعمل|اعمل|اسوي|نسوي|اتصرف|نتصرف|(?:ايه|وش|شو|شنو|ايش) (?:الحل|اعمل|اسوي|نسوي|نعمل|رايك)|الحل ايه|رايك|اكلم مين|مين يصلح|تنصح|مش عارف|محتار)/;
const QUESTION =
  /^(?:طب |طيب )?(?:هو|هي) |(?:^| )[وف]?(?:هل|ليه|ليش|ازاي|كيف|امتي|متي|بكام|بكم|(?:كام|كم)(?! يوم| ساعه)|ايه|ايش|وش|شو|شنو|فين|وين|مين|لو|لما|اذا|ممكن|ينفع|يا تري|ولا)(?= |$)/;
const PAST = /(?:اللي فاتت?|الماضيه?|زمان|قبل كده|ايامها|وقتها)(?= |$)/;
/** «اتصلحت من شهور» is old news; «عطلانة من شهور» is still broken. */
const LONG_AGO = /(?:^| )من (?:سنه|سنتين|سنين|شهور|\d+ (?:شهور|اشهر|سنين|سنوات))(?= |$)/;
const PEOPLE =
  "(?:ال)?(?:جيران|جار|امي|ماما|ابويا|ابوي|بابا|اخويا|اخوي|اختي|حمات|حمايا|خال|عم|تيته|جد|ست|بنت|صاحب|صديق|زميل|مدير|بيت (?!ال)|اهل|ناس)";
const NOT_OURS = new RegExp(
  `(?:^| )[وف]?(?:عند(?:ه|ها|هم|ك|كم)(?= |$)|(?:عند|بتاعت?|حقت?|تبع|مال|في بيت|في شقه) ${PEOPLE}|بتاعت?(?:ه|ها|هم)(?= |$)|(?:جار|جيران|الجيران)|` +
    "في (?:ال)?(?:شغل|مكتب|شركه|مدرسه|محل|كليه|جامعه|نادي|مستشفي|دوام|مسجد|عياده))",
);
const OTHER_THINGS =
  /موبايل|تليفون|تلفون|جوال|لابتوب|كمبيوتر|تابلت|شاشه|تلفزيون|تليفزيون|مروحه|خلاط|مكواه|عجله|موتوسيكل|نضاره|جزمه|شنطه|سنترال|شباك|دولاب|سرير|ميكرويف|مكنسه|غلايه/;
/** Before a state word: it did not happen, or it is not what is true now. */
const UNTRUE = /(?:^| )[وف]?(?:(?:ما|مش|مو|لم|ولا)|(?:بعد ما|قبل ما|يارب|يا رب|ياريت|يا ريت|عشان)(?: \S+){0,3})$/;
const WAS = /(?:^| )[وف]?كانت?(?: \S+){0,3}$/;

function daysAgo(clause: string): number {
  if (/امبارح|امس|البارح/.test(clause)) return 1;
  const m = clause.match(/(?:^| )(?:من|بقالها?|بقي ?لها?|صار ?لها?|صارله|قبل)(?: حوالي)? (?:(\d{1,2}) (?:ايام|يوم)|(يومين|اسبوعين|اسبوع))/);
  return !m ? 0 : m[1] ? Math.min(30, Number(m[1])) : { "يومين": 2, "اسبوع": 7, "اسبوعين": 14 }[m[2]]!;
}

/** What the message says about the home's own things, the last word on each. Under-matches on purpose. */
export function matterSaid(message: string): MatterSaid[] {
  const text = plain(message), out = new Map<string, MatterSaid>();
  const others = OTHER_THINGS.test(text) || (NAMED.test(text) && !OURS.some(({ re }) => text.search(re) >= 0));
  for (const [, whole, end] of text.matchAll(/([^،,؛;.!؟?\n]+)([؟?]?)/g)) {
    const cut = whole.search(ADVICE), clause = (cut < 0 ? whole : whole.slice(0, cut)).trim();
    if (!clause || (end && cut < 0) || QUESTION.test(clause) || NOT_OURS.test(clause)) continue;
    const things = OURS.flatMap(({ t, re }) =>
      [...clause.matchAll(re)].map((m) => ({ t, word: m[0], at: m.index!, end: m.index! + m[0].length }))
    );
    // «مفيش نت»، «ريحة غاز»: the thing has no «ال» there.
    const none = clause.match(/(?:^| )(?:مفيش|مافيش|ما فيش|مافي|ما في|مافيه|ما فيه|ماكو) (?:ال)?(كهرباء?|نور|نت|انترنت)(?= |$)/);
    if (none) out.set(thingIn(none[1])!.key, { thing: thingIn(none[1]), fem: true, state: "cut", daysAgo: daysAgo(clause) });
    if (/(?:تسريب|ريحه) (?:ال)?غاز/.test(clause)) {
      const gas = THINGS.find((t) => t.key === "gas")!;
      out.set("gas", { thing: gas, fem: false, state: "leaking", daysAgo: daysAgo(clause) });
    }
    const states = STATES.flatMap((f) => [...clause.matchAll(f.re)].map((m) => ({ f, at: m.index!, end: m.index! + m[0].length })))
      .filter((s) => !UNTRUE.test(clause.slice(0, s.at).trim())).sort((a, b) => a.at - b.at);
    for (const { f, at, end: stop } of states) {
      if (PAST.test(clause) || (f.state === "fixed" ? LONG_AGO : WAS).test(f.state === "fixed" ? clause : clause.slice(0, at).trim())) continue;
      const fits = things.filter(({ t, word, at: where }) => {
        const lamp = /نور/.test(word), fem = /^(?:\S*ه|الكهرباء?|المواسير|\S+ت(?:ي|نا))$/.test(word.split(" ")[0]);
        if ((f.service && !t.service) || (f.only && f.only !== t.key)) return false;
        if (lamp && f.state === "broken") return false; // a lamp, not the power
        if (f.state === "leaking" && /power|net|door|lift/.test(t.key)) return false;
        if (t.key === "car" && /وقف/.test(clause.slice(at, stop)) && f.after) return false;
        // «قطعت النت»: I cut it off. «الماي» is said both ways.
        if (f.fem !== undefined && f.fem !== fem && !/^ال(?:ماي|ماء)$/.test(word)) return false;
        return where < at
          ? f.state !== "fixed" || f.pronoun || !new RegExp(TECH).test(clause.slice(where, at))
          : !f.after && clause.slice(stop, where).trim().split(" ").length <= 2;
      });
      const before = fits.filter((x) => x.at < at).sort((a, b) => b.at - a.at)[0];
      const hit = before ?? fits.sort((a, b) => a.at - b.at)[0];
      const state = hit?.t.service && f.state === "broken" ? "cut" : f.state;
      if (hit) out.set(hit.t.key, { thing: hit.t, fem: hit.t.fem, state, daysAgo: daysAgo(clause) });
      else if (f.pronoun && !things.length && !others) out.set("", { thing: null, fem: f.fem!, state: "fixed", daysAgo: 0 });
    }
  }
  if (out.size > 1) out.delete("");
  return [...out.values()];
}

const PRIVATE =
  /(?:^| )[وف]?(?:ما ?|م)تقول(?:ي|و|وا)?ش(?: لحد| لاي| ل\S+)|(?:^| )لا تقول\S* (?:لاحد|لحد|ل\S+)|بيني وبينك|(?:^| )(?:ده |دي )?سر(?= |$)|محدش يعرف|(?:حد|احد) (?:يعرف|يدري)|(?:^| )(?:خليها|خليه) (?:ليا|لي|سر|بيننا|بينا)(?= |$)|ماتشاركهاش/;
/** «ماتقولش لحد»، «بيني وبينك»، «خليها ليا». */
export const keepPrivate = (message: string): boolean => PRIVATE.test(plain(message).replace(/[.،,!؟?]/g, " ").replace(/ +/g, " "));

// ── D. what is asked ─────────────────────────────────────────────────────────────────────────────────────────────────
export interface MatterAsk { kind: "home_matter"; thing: string | null; about: "news" | "who" | "guarantee"; said: string }
const NEWS =
  /(?:^| )(?:اخبار|اخر|وضع|حاله|حكايه|موضوع|وصلت?|وصلنا|حصل|صار|عملتوا|عامله?|الجديد)(?= |$)/;
const DONE_ASKED = /(?:^| )(?:ات|ت|ان)صلحت?(?= |$)|(?:^| )(?:رجعت?|اشتغلت?|شغاله?|جت|جه|لسه (?:عطلانه?|خربانه?|مقطوعه?))(?= |$)/;
const TECH_ASKED = new RegExp(
  `(?:امتي|متي) (?:هييجي |هيجي |ييجي |يجي |جاي |ميعاد |موعد )?${TECH}|${TECH}(?: ال\\S+)? (?:جاي|هييجي|هيجي|ييجي|يجي|جه|جا|وصل|ميعاده|موعده)|(?:ميعاد|موعد) ${TECH}`,
);
const WHO_ASKED = new RegExp(`مين (?:\\S+ ){0,6}?[هبح]?(?:يستني|يقابل|ينتظر) ${TECH}|من (?:ب|راح )?ينتظر ${TECH}`);
const GUARANTEE_ASKED = /ضمان.*(?:امتي|متي|لسه|فاضل|باقي|ساري|خلص|كام|كم)|(?:امتي|متي|كام|كم|لسه|فاضل|باقي) .*ضمان/;

const asked = (raw: string) => {
  const m = plain(raw);
  return { m: m.replace(/[؟?!.\s]+$/, ""), marked: /[؟?]\s*$/.test(m) };
};

/** One short question about a matter; anything else stays null and goes where it went before. */
export function matterQuestion(raw: string): MatterAsk | null {
  const { m, marked } = asked(raw);
  if (!m || m.length > 70 || /[؟?\n]/.test(m)) return null;
  const named = OURS.find(({ re }) => new RegExp(re.source).test(m))?.t ?? null;
  const key = (named ?? (REPAIR.test(m) ? thingIn(m) : null))?.key ?? null;
  if (GUARANTEE_ASKED.test(m)) return { kind: "home_matter", thing: thingIn(m)?.key ?? null, about: "guarantee", said: raw };
  if (WHO_ASKED.test(m)) return { kind: "home_matter", thing: key, about: "who", said: raw };
  if (TECH_ASKED.test(m) && (marked || /امتي|متي|ولا لسه/.test(m))) return { kind: "home_matter", thing: key, about: "news", said: raw };
  if (/(?:^| )(?:فيها|فيه|جواها|بكام|بكم|كام|كم)(?= |$)|صرف|دفع|اكل|اطبخ/.test(m)) return null;
  const done = DONE_ASKED.test(m) && (marked || /ولا لسه/.test(m));
  if (named) return NEWS.test(m) || done ? { kind: "home_matter", thing: key, about: "news", said: raw } : null;
  const bare = /^(?:ها |طب |هي |هو )?(?:ات|ت|ان)صلحت?(?: ولا لسه| خلاص)?$/.test(m) && (marked || /ولا لسه/.test(m));
  return bare ? { kind: "home_matter", thing: null, about: "news", said: raw } : null;
}

// ── B. the note ──────────────────────────────────────────────────────────────────────────────────────────────────────
// One scope per thing: the memory functions merge look-alike notes of one scope, and «الغسالة عطلانة» looks like «التلاجة عطلانة».
const SCOPE = "home_matter:";
const WORDS: Record<Exclude<State, "fixed">, readonly [string, string]> = {
  broken: ["عطلان", "عطلانة"], leaking: ["بيسرّب", "بتسرّب"], cut: ["مقطوع", "مقطوعة"], due: ["هيتقطع", "هتتقطع"],
};
const fixedWord = (t: Thing) => t.service ? (t.fem ? "رجعت" : "رجع") : t.fem ? "اتصلحت" : "اتصلح";
const wordOf = (t: Thing, state: Exclude<State, "fixed">) => WORDS[state][t.fem ? 1 : 0];

const localDay = (iso: string | number, tz: string) => new Date(iso).toLocaleDateString("en-CA", { timeZone: tz });
export function visitText(iso: string, tz: string): string {
  const at = new Date(iso);
  return `${at.toLocaleDateString("ar-EG", { timeZone: tz, weekday: "long" })} ${dayName(localDay(iso, tz))} الساعة ${
    at.toLocaleTimeString("ar-EG-u-nu-latn", { timeZone: tz, hour: "numeric", minute: "2-digit" })
  }`;
}
/** Fixed words only: never the customer's sentence, money, medicines, or who broke it. */
export const openNote = (t: Thing, word: string, since: string, visit: string | null, tz: string): string =>
  `${t.name} ${word} من ${dayName(localDay(since, tz))}.${visit ? ` ميعاد الفني ${visitText(visit, tz)}.` : ""}`;
const untilText = (iso: string) => `${dayName(iso)} ${iso.slice(0, 4)}`;
export const closedNote = (t: Thing, day: string, guarantee: string | null): string =>
  `${t.name} ${fixedWord(t)} يوم ${dayName(day)}.${guarantee ? ` الضمان لحد ${untilText(guarantee)}.` : ""}`;

const DAYS = ["الاحد|الحد", "الاتنين|الاثنين", "التلات|الثلاثاء", "الاربع|الاربعاء", "الخميس", "الجمعه", "السبت"];
const PART = "(الصبح|صباحا|الضهر|الظهر|العصر|المغرب|العشا|بالليل|بليل|مساء)";
const HOURS = new RegExp(
  `من (?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})? ?(?:لحد|لغايه|الي|ل) ?(?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$|[.،,!])`,
);
const hour24 = (h: number, part: string) =>
  /^صباحا|^الصبح/.test(part) ? h % 12 : /الضهر|الظهر/.test(part) ? (h >= 10 ? h : h + 12) : h % 12 + (h % 12 < 5 && /ليل/.test(part) ? 24 : 12);
/** «بكرة من ٩ الصبح لـ٩ بالليل»: when it starts and ends. No hours = the whole day. null = that time has passed. */
export function cutWindow(message: string, tz: string, nowMs: number): { from: number; to: number; hours: boolean } | null {
  const text = plain(message), today = localDay(nowMs, tz), noon = Date.parse(`${today}T12:00:00Z`);
  const named = DAYS.findIndex((d) => new RegExp(`(?:^| )(?:يوم )?(?:${d})(?= |$|[.،,!])`).test(text));
  const ahead = /بعد (?:بكره|بكرا|غد)/.test(text) ? 2 : /(?:^| )(?:بكره|بكرا|باجر|غدا)/.test(text) ? 1
    : named >= 0 ? (named - new Date(noon).getUTCDay() + 7) % 7 : 0;
  const midnight = Date.parse(`${new Date(noon + ahead * DAY).toISOString().slice(0, 10)}T00:00:00Z`);
  const at = (min: number) => midnight + min * 60_000 - tzOffsetMin(new Date(midnight + min * 60_000), tz) * 60_000;
  const m = HOURS.exec(text);
  let from = 0, to = 24 * 60;
  if (m) {
    const [h1, h2] = [Number(m[1]), Number(m[4])], last = m[6] ?? "";
    if (h1 > 24 || h2 > 24) return null;
    // «من ٩ ل ٩ بالليل»: the first is the hour before the second that makes sense.
    const end = last ? hour24(h2, last) : null;
    const start = m[3] ? hour24(h1, m[3]) : h1 > 12 ? h1 : end !== null && h1 % 12 + 12 < end ? h1 % 12 + 12 : last || h1 % 12 >= 7 ? h1 % 12 || 12 : h1 % 12 + 12;
    from = start * 60 + Number(m[2] ?? 0);
    to = (end ?? h2) * 60 + Number(m[5] ?? 0);
    while (to <= from) to += 12 * 60;
  }
  return at(to) > nowMs ? { from: at(from), to: at(to), hours: !!m } : null;
}
export function dueNote(t: Thing, w: { from: number; to: number; hours: boolean }, tz: string): string {
  const time = (ms: number) => new Date(ms).toLocaleTimeString("ar-EG-u-nu-latn", { timeZone: tz, hour: "numeric", minute: "2-digit" });
  const day = `${new Date(w.from).toLocaleDateString("ar-EG", { timeZone: tz, weekday: "long" })} ${dayName(localDay(w.from, tz))}`;
  return `${t.name} ${wordOf(t, "due")} يوم ${day}${w.hours ? ` من ${time(w.from)} لـ${time(w.to)}` : ""}.`;
}

interface Row { id: string; user_id: string; family_id: string | null; scope: string; note: string; valid_from: string; valid_until?: string; frozen?: boolean }
export interface Matter { row: Row; thing: Thing; open: boolean; word: string; visit: string | null }
const isDue = (m: Matter) => WORDS.due.includes(m.word);
interface Home { scope: FamilyScope; adults: string[]; matters: Matter[]; tz: string }

/** The matters this adult may see. null for a child, or when it is not known who is one. No [tz] = the notes are only read. */
async function loadHome(sb: SupabaseClient, userId: string, tz: string | null, nowMs: number): Promise<Home | null> {
  const scope = await loadFamilyScope(sb, userId);
  if (scope.degraded || scope.members.find((m) => m.id === userId)?.minor) return null;
  const { data, error } = await sb.from("zad_memory").select("id,user_id,family_id,scope,note,valid_from,valid_until,frozen")
    .or(`user_id.eq.${userId}${scope.familyId ? `,family_id.eq.${scope.familyId}` : ""}`)
    .like("scope", `${SCOPE}%`).is("superseded_by", null).gt("valid_until", new Date(nowMs).toISOString())
    .order("last_seen", { ascending: false }).limit(40);
  if (error) return null;
  const adults = scope.members.filter((m) => m.id !== userId && !m.minor).map((m) => m.id);
  const matters = ((data ?? []) as Row[]).flatMap((row): Matter[] => {
    const t = THINGS.find((x) => row.scope === SCOPE + x.key);
    if (!t || (row.user_id !== userId && !(row.family_id && scope.can(row.user_id, "memory")))) return [];
    const word = Object.values(WORDS).flat().toReversed().find((w) => row.note.includes(w));
    return [{ row, thing: t, open: !!word, word: word ?? "", visit: null }];
  });
  const home: Home = { scope, adults, matters, tz: tz ?? "UTC" };
  if (tz) await readVisits(sb, userId, home);
  return home;
}

/** The technician's time straight from the appointments, so a move in the app is never told late; the note follows it. */
async function readVisits(sb: SupabaseClient, userId: string, home: Home): Promise<void> {
  const open = home.matters.filter((m) => m.open && !isDue(m));
  if (!open.length) return;
  const since = open.map((m) => m.row.valid_from).sort()[0];
  const { data, error } = await sb.from("zad_appointments").select("user_id,title,starts_at")
    .in("user_id", [userId, ...home.adults]).neq("status", "cancelled").gte("starts_at", since).order("starts_at").limit(100);
  if (error) return;
  const visits = ((data ?? []) as Array<{ user_id: string; title: string; starts_at: string }>).filter((a) => isRepairVisit(a.title));
  for (const m of open) {
    m.visit = visits.filter((a) => {
      const named = thingIn(a.title);
      if (named) return named.key === m.thing.key && (a.user_id === m.row.user_id || !!m.row.family_id);
      // «الفني» alone: only from the calendar of who opened it, and only when nothing else is open.
      return a.user_id === m.row.user_id && open.length === 1;
    }).at(-1)?.starts_at ?? null;
    const note = openNote(m.thing, m.word, m.row.valid_from, m.visit, home.tz);
    if (note !== m.row.note && await write(sb, m.row, { note })) m.row.note = note;
  }
}

/** In place, by id: zad_memory_resolve_conflict would drop family_id and valid_until. A note its owner froze stays as it is. */
async function write(sb: SupabaseClient, row: Row, patch: Record<string, unknown>): Promise<boolean> {
  if (row.frozen) return false;
  const { error } = await sb.from("zad_memory").update({ ...patch, embedding: null, last_seen: new Date().toISOString() }).eq("id", row.id);
  if (error) console.warn("[home-matter] note not updated:", error.message);
  return !error;
}

const REPAIR_WINDOW = 180;
const repairLabel = (t: Thing) => `تصليح ${t.name}`;
const MONTHS = new Map(
  Array.from({ length: 12 }, (_, i) => [dayName(`2026-${String(i + 1).padStart(2, "0")}-01`).split(" ")[1], i + 1]),
);
const PAID =
  /(?<=^|[ ،,]|(?:^|[ ،,])و)(?<!(?:^| )(?:ما|مش|مو|لم) )(?:(?:دفعت(?:ل[ه]|ها|لهم)?|دفعنا|دفع|اتدفع|اندفع|صرفت|صرفنا|كلفت(?:ني|نا)?|اتكلفت|تكلفت|كلف(?:ني|نا)?|اتكلف|تكلف|اخد(?:ت)?|خد(?:ت)?|حساب(?:ه|ها)?|الحساب|التكلفه|التصليح)(?: (?:فيها?|فيه|عليه|عليها|علي|مني|منا|للفني|للصنايعي|للسباك|للكهربائي|للميكانيكي|للراجل|له|لها|حوالي|تقريبا|بس|كاش|مبلغ))* ?|(?:اتصلحت?|تصلحت?|انصلحت?|صلح(?:ها|ه|تها|ته|ناها|ناه|وها|وه|ت|نا|وا)?|غيرت|غيرنا|بدلنا)(?: \S+){0,2} ب ?)(ب?\d[\d.,٬]*(?: (?:الاف|الف))?(?: ونص)?|الفين|الف(?: ونص)?)(?= |$|[.،,؟?!])(?! (?:شهور|اشهر|شهر|سنين|سنوات|سنه|ايام|يوم|ساعات|ساعه))/;

function paidAmount(message: string): number {
  const hit = plain(message).match(PAID)?.[1];
  const n = !hit ? 0 : hit === "الفين" ? 2000 : hit === "الف ونص" ? 1500 : parseAmountEgp(hit) ?? 0;
  return Number.isFinite(n) && n > 0 ? n : 0;
}

function closedInfo(row: Row, t: Thing, tz: string): { fixedMs: number; fixedDay: string; guarantee: string | null } | null {
  if (!row.note.includes(`${fixedWord(t)} يوم `) || !row.valid_until) return null;
  const fixedMs = Date.parse(row.valid_until) - 365 * DAY;
  if (!Number.isFinite(fixedMs)) return null;
  const g = /الضمان لحد (\d{1,2}) (\S+) (\d{4})/.exec(row.note);
  const m = g ? MONTHS.get(g[2]) : undefined;
  const guarantee = g && m ? `${g[3]}-${String(m).padStart(2, "0")}-${g[1].padStart(2, "0")}` : null;
  return { fixedMs, fixedDay: localDay(fixedMs, tz), guarantee };
}

function spanText(days: number): string {
  if (days < 30) return daysText(Math.max(1, days));
  const months = Math.round(days / 30);
  return months === 1 ? "شهر" : months === 2 ? "شهرين" : `${months} شهور`;
}

async function logRepair(sb: SupabaseClient, userId: string, t: Thing, openedAt: string, cost: number): Promise<void> {
  if (t.service) return;
  try {
    // reviews: 2 keeps it out of the 30/90-day money review in staff.ts; no kind keeps it out of the crowd's decision results.
    const { error } = await sb.from("zad_decision_log").insert({
      user_id: userId, label: repairLabel(t), decided_at: openedAt, one_time_cost: cost,
      kind: null, reviews: 2, result: null,
    });
    if (error) console.warn("[home-matter] repair log not kept:", error.message);
  } catch (e) {
    console.warn("[home-matter] repair log failed:", (e as Error)?.message ?? e);
  }
}

async function userCurrency(sb: SupabaseClient, userId: string, known?: string | null): Promise<string | null> {
  if (known !== undefined) return known;
  try {
    const { data } = await sb.from("zad_users").select("currency").eq("id", userId).limit(1);
    return (data as Array<{ currency?: string | null }> | null)?.[0]?.currency ?? null;
  } catch {
    return null;
  }
}

async function repeatRepairAdvice(
  sb: SupabaseClient, userId: string, t: Thing, prev: Row, tz: string, nowMs: number, currency?: string | null,
): Promise<string | null> {
  const info = closedInfo(prev, t, tz);
  if (!info) return null;
  const today = localDay(nowMs, tz);
  const inGuarantee = !!info.guarantee && info.guarantee >= today;
  const elapsed = nowMs - info.fixedMs;
  const inWindow = elapsed >= 0 && elapsed <= REPAIR_WINDOW * DAY;
  let paid = 0;
  if (inWindow) {
    try {
      const { data, error } = await sb.from("zad_decision_log")
        .select("id,one_time_cost,decided_at,result").eq("user_id", userId).eq("label", repairLabel(t))
        .order("decided_at", { ascending: false }).limit(5);
      if (error) console.warn("[home-matter] repair log not read:", error.message);
      const openedMs = Date.parse(prev.valid_from);
      const own = ((data ?? []) as Array<{ id: string; one_time_cost?: number | null; decided_at: string; result?: string | null }>)
        .filter((r) => !Number.isFinite(openedMs) || Math.abs(Date.parse(r.decided_at) - openedMs) <= 30 * DAY)
        .sort((a, b) => Date.parse(b.decided_at) - Date.parse(a.decided_at))[0];
      if (own) {
        paid = Number(own.one_time_cost) > 0 ? Number(own.one_time_cost) : 0;
        if (!own.result) {
          const { error: upErr } = await sb.from("zad_decision_log")
            .update({ result: "lost", result_at: new Date(nowMs).toISOString() }).eq("id", own.id).eq("user_id", userId);
          if (upErr) console.warn("[home-matter] repair result not kept:", upErr.message);
        }
      }
    } catch (e) {
      console.warn("[home-matter] repair log failed:", (e as Error)?.message ?? e);
    }
  }
  if (inGuarantee) {
    return `${fixedWord(t)} يوم ${dayName(info.fixedDay)} ولسه في الضمان لحد ${untilText(info.guarantee!)}: كلّم اللي صلّح${t.fem ? "ها" : "ه"} قبل ما تدفع.`;
  }
  if (!inWindow) return null;
  const cost = paid > 0 ? `، وآخر تصليح كان بـ${moneyIn(await userCurrency(sb, userId, currency))(paid)}` : "";
  const head = t.fem ? "دي تاني مرة" : "ده تاني عطل";
  return `${head} في ${spanText(Math.round(elapsed / DAY))}${cost}: اسأل عن تمن الجديد قبل ما تدفع تصليح تاني.`;
}

/** The sentence for the customer when something was opened or closed; null = nothing new. */
async function keep(
  sb: SupabaseClient, userId: string, home: Home, said: MatterSaid, message: string, alone: boolean, guarantee: string | null, nowMs: number,
  currency?: string | null,
): Promise<string | null> {
  const today = localDay(nowMs, home.tz), open = home.matters.filter((m) => m.open);
  if (said.state === "fixed") {
    const hits = open.filter((m) => (said.thing ? m.thing.key === said.thing.key : m.thing.fem === said.fem) && (!alone || m.row.user_id === userId));
    if (!hits.length || new Set(hits.map((m) => m.thing.key)).size > 1) return null;
    const t = hits[0].thing, note = closedNote(t, today, guarantee);
    for (const m of hits) {
      const closed = { note, valid_until: new Date(nowMs + 365 * DAY).toISOString(), confidence: 0.6, ...(alone ? { family_id: null } : {}) };
      if (!await write(sb, m.row, closed)) return null;
      Object.assign(m.row, closed), m.open = false;
    }
    await logRepair(sb, userId, t, hits[0].row.valid_from, paidAmount(message));
    return `قفلت موضوع ${t.name}: ${fixedWord(t)}${guarantee ? `، والضمان لحد ${untilText(guarantee)}` : ""}${alone ? "، والموضوع بيني وبينك" : ""}.`;
  }
  const t = said.thing!, word = wordOf(t, said.state), window = said.state === "due" ? cutWindow(message, home.tz, nowMs) : null;
  if (said.state === "due" && !window) return null;
  const known = home.matters.filter((m) => m.thing.key === t.key && (!alone || m.row.user_id === userId));
  const already = known.find((m) => m.open);
  // Snapshot the closed repair before overwriting its note.
  const prev = !already && !t.service && !open.some((m) => m.thing.key === t.key)
    ? home.matters.find((m) => m.thing.key === t.key && !m.open)?.row : null;
  const prevSnap = prev ? { ...prev } : null;
  const since = already?.row.valid_from ?? new Date(nowMs - said.daysAgo * DAY).toISOString();
  const family_id = alone || !home.adults.length ? null : home.scope.familyId;
  const row = {
    note: window ? dueNote(t, window, home.tz) : openNote(t, word, since, already?.visit ?? null, home.tz), valid_from: since, confidence: 0.9,
    valid_until: new Date(window?.to ?? nowMs + 30 * DAY).toISOString(),
  };
  const m = already ?? known[0];
  if (m) {
    const mine = m.row.user_id === userId, changed = !!window && m.row.note !== row.note;
    // Said twice: the same note. It is shared again only when it is a new breakdown.
    const share = !mine ? {} : alone ? { family_id: null } : already ? {} : { family_id };
    if (!await write(sb, m.row, { ...row, ...share })) return null;
    Object.assign(m.row, row, share), m.open = true, m.word = word;
    if (already && !alone && !changed) return null;
  } else {
    const { data, error } = await sb.from("zad_memory")
      .insert({ user_id: userId, family_id, scope: SCOPE + t.key, ...row }).select("id,user_id,family_id,scope,note,valid_from,valid_until");
    if (error || !data?.[0]) {
      console.warn("[home-matter] note not kept:", error?.message);
      return null;
    }
    home.matters.push({ row: data[0] as Row, thing: t, open: true, word, visit: null });
  }
  const advice = prevSnap ? await repeatRepairAdvice(sb, userId, t, prevSnap, home.tz, nowMs, currency) : null;
  const base = `سجّلت إن ${window ? row.note.slice(0, -1) : `${t.name} ${word}`}` +
    (alone ? "، والموضوع بيني وبينك." : family_id ? ` وعرّفت البيت. لو تفضّلها خاصة قولّي «خليها ليا».` : ".");
  return advice ? `${base} ${advice}` : base;
}

async function keepAll(
  sb: SupabaseClient, userId: string, home: Home, said: readonly MatterSaid[], message: string, nowMs: number, currency?: string | null,
): Promise<string[]> {
  const alone = keepPrivate(message), guarantee = guaranteeUntil(message, localDay(nowMs, home.tz)), lines: string[] = [];
  for (const s of said) {
    const line = await keep(sb, userId, home, s, message, alone, guarantee, nowMs, currency);
    if (line) lines.push(line);
  }
  if (lines.length) await readVisits(sb, userId, home);
  return lines;
}

/**
 * For the answers sent before homeMatterTurn (a relative's question, the fast path, the free quota): the sentence to add, or null.
 * [answered] = the questions waiting for this person: they say which thing «اتصلحت» is.
 */
export async function matterAside(
  sb: SupabaseClient, userId: string, message: string, answered: readonly string[], tz: () => Promise<string>, nowMs = Date.now(),
): Promise<string | null> {
  const [it, ...others] = new Set(answered.map(thingIn));
  const said = matterSaid(message).flatMap((s) => s.thing || !it ? [s] : others.length || it.fem !== s.fem ? [] : [{ ...s, thing: it }]);
  const home = said.length ? await loadHome(sb, userId, await tz(), nowMs) : null;
  return home && ((await keepAll(sb, userId, home, said, message, nowMs)).join(" ") || null);
}

// ── what relatives answered ──────────────────────────────────────────────────────────────────────────────────────────
/** [known] = a yes this reader may be told of. */
interface Answer { name: string; words: string; yes: boolean; known: boolean; toMe: boolean; to: string }
const YES = /(?:^| )(?:اه|ايوه|ايوا|نعم|اقدر|هقدر|بقدر|ماشي|تمام|حاضر|موجوده?|هستني|هستناه|اوكي|اكيد)(?= |$)/;
const NO = /(?:^| )(?:مش|مو|ما|لا|مقدرش|ماقدرش|معلش|للاسف|مشغوله?)(?= |$)/;
async function answersAbout(sb: SupabaseClient, userId: string, home: Home, m: Matter): Promise<Answer[]> {
  if (!home.scope.familyId || !m.row.family_id) return [];
  const { data, error } = await sb.from("zad_agent_handoffs").select("from_user_id,to_user_id,payload")
    .eq("family_id", home.scope.familyId).eq("handoff_kind", "agent_ask").eq("status", "done").gte("created_at", m.row.valid_from)
    .order("created_at", { ascending: false }).limit(20);
  if (error) return [];
  const names = new Map(home.scope.members.map((x) => [x.id, x.alias])), seen = new Set<string>();
  return ((data ?? []) as Array<{ from_user_id: string; to_user_id: string; payload?: { question?: string; answer?: string } }>).flatMap((r) => {
    const q = plain(r.payload?.question ?? ""), words = String(r.payload?.answer ?? "").trim(), a = plain(words);
    if (!words || seen.has(r.to_user_id) || !(new RegExp(TECH).test(q) || thingIn(q)?.key === m.thing.key)) return [];
    seen.add(r.to_user_id);
    const toMe = r.from_user_id === userId, yes = /ستن|نتظر/.test(q) && YES.test(a.replace(/[.،,!]/g, " ")) && !NO.test(a);
    // «أيوه» is all that is stored of a yes said in private (shareable in familyQuestion.ts): it is for the asker only.
    const known = yes && (toMe || r.to_user_id === userId || !/^أيوه(?:،|$)/.test(words));
    return [{ name: names.get(r.to_user_id) ?? "فرد من البيت", words: words.slice(0, 160), yes, known, toMe, to: r.to_user_id }];
  });
}

/** Somebody already said yes, so «مين هيستنى الفني؟» is answered here and nobody is asked again (familyQuestionTurn.ts). */
export async function waiterKnown(sb: SupabaseClient, userId: string, message: string, nowMs = Date.now()): Promise<boolean> {
  const ask = matterQuestion(message);
  if (ask?.about !== "who") return false;
  const home = await loadHome(sb, userId, null, nowMs);
  if (!home) return false;
  const open = home.matters.filter((m) => m.open && (!ask.thing || m.thing.key === ask.thing));
  return (await Promise.all(open.map((m) => answersAbout(sb, userId, home, m)))).flat().some((a) => a.known);
}

// ── D. the answer ────────────────────────────────────────────────────────────────────────────────────────────────────
const WARRANTY = (t: string, iso: string, today: string) =>
  iso >= today ? `ضمان ${t} لحد ${untilText(iso)}.` : `ضمان ${t} خلص يوم ${untilText(iso)}.`;
async function guaranteeAnswer(sb: SupabaseClient, userId: string, key: string | null, message: string, today: string): Promise<string | null> {
  const { data } = await sb.from("zad_maintenance_items").select("name,warranty_expiry_date").eq("user_id", userId)
    .not("warranty_expiry_date", "is", null).order("warranty_expiry_date", { ascending: false }).limit(50);
  const items = ((data ?? []) as Array<{ name: string; warranty_expiry_date: string }>)
    .map((i) => ({ thing: thingIn(i.name), name: i.name, until: i.warranty_expiry_date.slice(0, 10) }));
  const m = plain(message);
  const hits = key ? items.filter((i) => i.thing?.key === key) : items.filter((i) => m.includes(plain(i.name)));
  // «ضمان الموبايل لحد امتى؟» with no such item is not answered with the fridge's.
  const bare = !key && !hits.length && !/ضمان(?:ه|ها)? (?!لحد|لغايه|بيخلص|هيخلص|خلص|لسه|فاضل|باقي|ساري|امتي|متي|كام|كم)\S/.test(m);
  const list = hits.length ? hits.slice(0, 1) : bare ? items.slice(0, 3) : [];
  return list.length ? list.map((i) => WARRANTY(i.thing?.name ?? i.name, i.until, today)).join("\n") : null;
}
const noteGuarantee = (home: Home | null, key: string | null): string | null =>
  home?.matters.find((m) => !m.open && (!key || m.thing.key === key) && m.row.note.includes("الضمان"))?.row.note ?? null;

/** Any adult at home, on any channel, without the model. null = nothing kept about it. */
export async function matterAnswer(
  sb: SupabaseClient, userId: string, ask: MatterAsk, tz: string, nowMs = Date.now(),
): Promise<string | null> {
  const home = await loadHome(sb, userId, tz, nowMs), today = localDay(nowMs, tz);
  if (ask.about === "guarantee") return await guaranteeAnswer(sb, userId, ask.thing, ask.said, today) ?? noteGuarantee(home, ask.thing);
  const seen = (home?.matters ?? []).filter((m) => !ask.thing || m.thing.key === ask.thing);
  const open = seen.filter((m) => m.open);
  if (!open.length) return ask.about === "who" ? null : seen.find((m) => ask.thing || m.row.note.includes(dayName(today)))?.row.note ?? null;
  return (await Promise.all(open.slice(0, 3).map(async (m) => {
    if (isDue(m)) return m.row.note;
    const lines = [`${m.thing.name} لسه ${m.word} من ${dayName(localDay(m.row.valid_from, tz))}.`];
    if (m.visit) {
      lines.push(Date.parse(m.visit) >= nowMs - 2 * 3_600_000
        ? `ميعاد الفني ${visitText(m.visit, tz)}.`
        : `ميعاد الفني كان ${visitText(m.visit, tz)}، ولسه ماعرفتش النتيجة.`);
    } else if (!m.thing.service) lines.push("ومفيش ميعاد للفني متسجل عندي.");
    const answers = await answersAbout(sb, userId, home!, m), known = answers.filter((a) => a.known);
    // Whoever asked them reads their words; the others read only who said yes.
    const mine = answers.filter((a) => a.toMe);
    if (mine.length) lines.push(...mine.map((a) => `رد ${a.name}: «${a.words}».`));
    else if (known.length) lines.push(`اللي هيستناه: ${known.map((a) => a.to === userId ? "إنت" : a.name).join(" و")}.`);
    else if (ask.about === "who" && !answers.some((a) => a.yes)) lines.push("ولسه محدش أكّد إنه هيستناه.");
    return lines.join(" ");
  }))).join("\n");
}

// ── C. the facts behind the advice ───────────────────────────────────────────────────────────────────────────────────
const COST =
  /(?:التصليح|تصليحها?|تصليحه|الصيانه|التكلفه|هيتكلف|هتتكلف|بيتكلف|طالب|عايز|طلب|يبي|قطعه الغيار)(?: (?:هيتكلف|هيكلف|بيتكلف|بيكلف|يكلف|مني|حوالي|تقريبا|ب))* ?(ب?\d[\d.,٬]*(?: (?:الاف|الف))?(?: ونص)?|الفين|الف)(?= |$|[.،,؟?!])/;
/** Newest words first. */
export function repairMoney(words: readonly string[]): { cost: number | null; have: number | null; short: number | null } {
  const first = <T>(read: (s: string) => T | null) => words.map(read).find((v) => v !== null) ?? null;
  const cost = first((s) => {
    const hit = plain(s).match(COST)?.[1];
    return !hit ? null : hit === "الفين" ? 2000 : parseAmountEgp(hit);
  });
  const have = first((s) => statedCash(s)?.amount ?? null);
  return { cost, have, short: cost !== null && have !== null && cost > have ? cost - have : null };
}

function payText(payDay: number, today: string, visit: string | null, tz: string): string {
  const [y, mo, d] = today.split("-").map(Number);
  const at = (add: number) => Date.UTC(y, mo - 1 + add, Math.min(payDay, new Date(Date.UTC(y, mo + add, 0)).getUTCDate()));
  const next = d < payDay && at(0) > Date.parse(today) ? at(0) : at(1), left = Math.round((next - Date.parse(today)) / DAY);
  const before = visit ? Math.round((next - Date.parse(localDay(visit, tz))) / DAY) : 0;
  return `القبض يوم ${payDay}، بعد ${daysText(left)}${before > 0 ? `، وميعاد الفني قبله بـ${daysText(before)}` : ""}.`;
}

export interface MatterTurn {
  /** For both prompts, the backup model's too. */
  block: string;
  /** The whole reply: no model needed. */
  reply: string | null;
  kept: boolean;
  /** Drops what the system says itself: the model's «سجلت إن التلاجة عطلانة», and its guess about the guarantee. */
  clean(reply: string): string;
  /** Adds what the system kept. "" (no model answered) or a heading with nothing under it becomes the facts, when the message is about them. */
  finish(reply: string, tools: readonly string[]): Promise<string>;
}

const REPAIR_ASK = "الفني جه؟";
export const repairQuestion = (t: Thing): string => `${REPAIR_ASK} ${t.name} ${t.fem ? "اشتغلت" : "اشتغل"}؟`;
const ANSWERED_YES = /^(?:اه|ايوه|ايوا|نعم|تمام|الحمد لله|خلاص|جه|اشتغلت?)(?= |$)/;

export async function homeMatterTurn(sb: SupabaseClient, userId: string, turn: {
  message: string;
  /** The previous reply. */
  asked: string;
  mayWrite: boolean;
  payDay: number | null;
  tz: string;
  currency?: string | null;
  morning?: { question?: string } | null;
  dialect: () => Promise<DialectCode>;
  nowMs?: number;
}): Promise<MatterTurn | null> {
  const { message, tz, nowMs = Date.now() } = turn;
  const morning = turn.morning?.question?.startsWith(REPAIR_ASK) ? turn.morning.question : "", said = matterSaid(message);
  if (!said.length && !ABOUT.test(plain(`${message} ${turn.asked} ${morning}`))) return null;
  const home = await loadHome(sb, userId, tz, nowMs), today = localDay(nowMs, tz);
  const wantsGuarantee = GUARANTEE_ASKED.test(plain(message));
  const guarantee = wantsGuarantee
    ? await guaranteeAnswer(sb, userId, thingIn(message)?.key ?? null, message, today) ?? noteGuarantee(home, thingIn(message)?.key ?? null)
    : null;
  if (!home && !guarantee) return null;
  const own = (home?.matters ?? []).filter((m) => m.row.user_id === userId && m.row.family_id);
  const alone = keepPrivate(message), dialect = await turn.dialect();
  const speak = (s: string) => inDialect(s, dialect, home?.scope.members.map((m) => m.alias) ?? []);

  // «خليها ليا» right after «وعرّفت البيت»: a note the system shared by itself is taken back without a model.
  const told = own.find((m) => plain(turn.asked).includes(`سجلت ان ${plain(m.thing.name)}`) || plain(turn.asked).includes(`سجلت ان ${plain(speak(m.thing.name))}`));
  if (turn.mayWrite && alone && !said.length && told) {
    const { data } = await sb.rpc("zad_memory_share_with_family", { p_user: userId, p_memory: told.row.id, p_share: false });
    if ((data as { ok?: boolean } | null)?.ok) {
      return {
        block: "", kept: true, clean: (s) => s, finish: (s) => Promise.resolve(s),
        reply: speak(`تمام، موضوع ${told.thing.name} بقى بيني وبينك.`),
      };
    }
  }

  const notes: string[] = [], bare = plain(message).replace(/[.،,!]/g, " ").replace(/ +/g, " ");
  if (!said.length && morning && ANSWERED_YES.test(bare) && !/لسه|(?:^| )(?:مش|ما|لا|بس)(?= |$)/.test(bare)) {
    const t = thingIn(morning.slice(REPAIR_ASK.length));
    if (t) said.push({ thing: t, fem: t.fem, state: "fixed", daysAgo: 0 });
  }
  const closing = said.some((s) => s.state === "fixed");
  if (home && turn.mayWrite) notes.push(...await keepAll(sb, userId, home, said, message, nowMs, turn.currency));
  if (guarantee) notes.push(guarantee);
  const kept = !!home && turn.mayWrite && said.some((s) => home.matters.some((m) => !s.thing || m.thing.key === s.thing.key));

  const open = (home?.matters ?? []).filter((m) => m.open).slice(0, 3), named = thingIn(message);
  const main = open.find((m) => m.thing.key === named?.key) ?? open[0], known: string[] = [];
  let payDay: number | null = null;
  if (home && main) {
    const { cost, have, short } = repairMoney([message, await customerWords(sb, userId, new Date(nowMs - DAY).toISOString())]);
    known.push(...(await answersAbout(sb, userId, home, main)).filter((a) => a.toMe && !mentionsGlucose(a.words)).map((a) => `رد ${a.name}: «${a.words}».`));
    if (cost !== null) known.push(`التصليح ${cost}${have === null ? "" : ` ومعاك ${have}`}${short === null ? "" : `، يعني ناقص ${short}`}.`);
    if (cost !== null || have !== null) payDay = statedPayDay(message) ?? turn.payDay;
  }
  /** Read again at the end: this very turn may write or move the visit. */
  const facts = (): string[] =>
    main ? [...open.map((m) => m.row.note), ...known, ...(payDay ? [payText(payDay, today, main.visit, tz)] : [])] : closing ? notes.slice(0, 1) : [];
  const before = facts();
  if (!before.length && !notes.length) return null;

  const finish = async (reply: string, tools: readonly string[]): Promise<string> => {
    if (home && tools.some((t) => /_appointment$/.test(t))) await readVisits(sb, userId, home);
    const body = reply.trim(), noPrice = body.startsWith(speak(NO_PRICE_REPLY.ar).split(".")[0]), now = facts(), asks = plain(message);
    if ((noPrice || /^(?:[^\n]*:)?$/.test(body)) && (said.length || ABOUT.test(asks) || ADVICE.test(asks))) {
      const rest = noPrice ? body : speak("الباقي مقدرتش أجاوبه دلوقتي، ابعتلي تاني كمان شوية.");
      return `${speak([...now, ...notes.filter((n) => !now.includes(n))].join(" "))}\n\n${rest}`;
    }
    return notes.length ? `${body}\n\n${speak(notes.join(" "))}`.trim() : reply;
  };

  return {
    kept, reply: null,
    block: !before.length ? "" : "\n=== موضوع البيت (حقايق محفوظة، والأرقام محسوبة) ===\n" + before.map((f) => `- ${f}\n`).join("") +
      (open.length
        ? "لو رسالته عن الموضوع ده: ردّ من الحقايق دي وبس. لو حاجة فيها اتغيّرت قول الخطة اتغيّر فيها إيه، بالناقص والميعاد والقبض واللي رد. ماتقولش نصايح عامة. "
        : "الموضوع اتقفل: ماتقترحش حل ولا ميعاد. ") +
      "السيستم بيبلّغه إن الموضوع اتسجّل: ماتقولهاش إنت، وماتناديش remember عليه.\n=== نهاية الموضوع ===\n",
    clean: (reply) => {
      const out = reply.split(/(?<=[.!؟?\n])/).filter((line) => {
        const l = plain(line);
        if (guarantee && /ضمان/.test(l)) return false;
        return !(kept && /(?:^| )(?:سجلت|حفظت|دونت|هسجل|قفلت|فتحت)(?= |$)/.test(l) && !/\d/.test(l) && (thingIn(l) || /موضوع|عطل/.test(l)));
      }).join("").trim();
      return out || (reply.trim() ? "تمام." : reply);
    },
    // The model's answer is never lost to a failed read here.
    finish: (reply, tools) => finish(reply, tools).catch((e) => (console.error("home matter failed:", (e as Error)?.message), reply)),
  };
}

/** After a move that skips the chat turn (the fast path), so the note never keeps the old time. */
export async function refreshMatters(sb: SupabaseClient, userId: string, tz: string): Promise<void> {
  await loadHome(sb, userId, tz, Date.now());
}

/** The open things this person may be asked about in the morning. */
export async function openThings(sb: SupabaseClient, userId: string, nowMs: number): Promise<Thing[]> {
  return (await loadHome(sb, userId, null, nowMs))?.matters.filter((m) => m.open && !isDue(m)).map((m) => m.thing) ?? [];
}

/** The notes of what is open at home, as this adult may read them. */
export async function openNotes(sb: SupabaseClient, userId: string, tz: string, nowMs: number): Promise<string[]> {
  return (await loadHome(sb, userId, tz, nowMs))?.matters.filter((m) => m.open).map((m) => m.row.note) ?? [];
}

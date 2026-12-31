// Shared outing change (p7 step 5): «خلونا نأخر الطلعة للساعة ١٠ الصبح ونروح شعيب الطوقي بدالها».
// Respects who may change whose appointment:
//   - Owner or adult with explicit `schedule` grant: updates the appointment directly and notifies the owner.
//   - Otherwise: does NOT touch the appointment; creates an open `agent_ask` offer row with `move` for the owner
//     without leaking unshared appointment details to the proposer.
//   - Children (minor), private appointments, surprises, and medical visits are never touched or offered here.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { FamilyScope } from "../_shared/familyScope.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { commitIntent } from "./commitIntent.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { normalizeDigits, parseFastPath } from "./fastPath.ts";
import { standing } from "./familyWork.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import { mayOrder, VERB } from "./familyOrders.ts";
import { about, agree, type Book, FILLER, medical, peopleAt, personAt, plain, PRIVATE, rawOf, SMALL, SPENT, tokens, type Token, WHEN } from "./familyQuestion.ts";
import { type LocalNow, saidTime, statedStart } from "./saidTime.ts";
import { samePerson } from "./scheduleGuard.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

export interface OutingChangeParsed {
  kind: "outing" | "appointment";
  timePhrase: string | null;
  newPlace: string | null;
  oldPlace: string | null;
  outingWord: string;
}

export interface StatedOuting {
  title: string;
  starts_at: string;
  place_label: string | null;
  kind: "personal" | "medical";
  for_person?: string;
}

export interface OutingAppt {
  id: string;
  user_id: string;
  title: string;
  kind: string | null;
  starts_at: string;
  place_label: string | null;
  for_person: string | null;
  status: string;
}

export interface OutingMove {
  appointment_id: string;
  starts_at: string;
  title?: string;
  place_label?: string | null;
}

export interface AskMoveUpdate {
  appt: OutingAppt;
  oldClockHour: number;
  newTimeLabel: string;
  newPlace: string | null;
  oldPlace: string | null;
}

export interface OutingChangePort {
  sender(userId: string): Promise<{ memberId: string; familyId: string; alias: string | null } | null>;
  scope(userId: string, familyId: string): Promise<FamilyScope>;
  appointments(ownerIds: readonly string[], nowMs: number): Promise<OutingAppt[]>;
  updateAppointment(ownerId: string, id: string, patch: { starts_at?: string; title?: string; place_label?: string | null }): Promise<boolean>;
  insertOffer(row: Record<string, unknown>): Promise<string | null>;
  notify(userId: string, title: string, body: string, typed?: readonly string[]): Promise<void>;
  /** Rewrites the asks that hold the visit and gives back those it rewrote. */
  refreshAsks?(familyId: string, update: AskMoveUpdate): Promise<AskRow[] | void>;
}

export interface OutingChangeResult {
  kind: "updated" | "offered";
  reply: string;
  executed: Array<{ tool: string; ok: boolean; summary: string }>;
  names: string[];
}

const MOVE_VERB = /(?:^|\s)[وف]?(?:ناخر|نؤخر|ناجل|نقدم|نغير|نبدل|ننقل|نخلي|خلي|خلونا|خلو|اتنقل|اتنقلت|انتقل|انتقلت|تغير|تغيرت|اتغير|اتغيرت|تاجل|تاجلت|اتاجل|اتاجلت|تاخر|تاخرت|اتاخر|اتاخرت|تقدم|تقدمت|اتقدم|اتقدمت|نقلوه|نقلوها|اجلوه|اجلوها|غيروه|غيروها|اخروه|اخروها)(?=\s|$)/;
const OUTING_NOUN = /(?:^|\s)[وف]?(?:ال|ل|ب)?(طلعه|كشته|رحله|خروجه|عزومه|نزهه)(?=\s|$)/;
const APPT_NOUN = /(?:^|\s)[وف]?(?:ال|ل|ب)?(ميعاد|موعد|كشف|متابعه|مراجعه|جلسه|زياره)(?=\s|$)/;
/** Words any appointment may hold: sharing only one of these does not make it the same appointment. */
const ANY_APPT = /^[وف]?(?:ال|لل|ل|ب)?(?:ميعاد|موعد|كشف|متابعه|مراجعه|جلسه|زياره|دكتور|دكتوره|طبيب|عياده|مستشفي|مستوصف|مركز|فرع)$/;
const CLOCK_PART = "(?:الصبح|الصباح|صباحا|الضهر|الظهر|ضهرا|ظهرا|العصر|المغرب|العشا|العشاء|مساءا|مساء|المسا|بالليل|بليل|ليلا|الفجر|ص|م)";
const TIME_MOVE = new RegExp(
  `(?<!\\p{L})(?:للساع[ةه]|لساع[ةه]|الساع[ةه]|ساع[ةه]|لـ|إلى|الى|ل)\\s*([0-9٠-٩]{1,2}(?::[0-9٠-٩]{2})?(?:\\s*(?:ونص|ونصف|وربع|وتلت))?(?:\\s*${CLOCK_PART})?)`,
  "gu",
);
const GO_PLACE = /(?:^|\s)[وف]?نروح\s+(?:ل|على\s+|إلى\s+|الى\s+)?([\p{L}]+(?:\s+[\p{L}]+){0,2}?)(?=\s+(?:بدالها|بدلها|بداله|بدله|بدال|بدل|مش|مو|الساع[ةه]|الساعه|بكر[ةه]|اليوم|عشان|علشان)|[،,.!]|$)/u;
const IN_INSTEAD_PLACE = /(?:^|\s)[وف]?(?:في|بـ?)\s*([\p{L}]+(?:\s+[\p{L}]+){0,2}?)\s+(?:بدل|بدال|مش|مو)\s+(?:في\s+|بـ?)?([\p{L}]+(?:\s+[\p{L}]+){0,2}?)(?=\s|$|[،,.!])/u;
const PLACE_NOUN = "(?:روض[ةه]|شعيب|حديق[ةه]|منتزه|مزرع[ةه]|استراح[ةه]|شاليه|فرع|عياد[ةه]|مستشف[ىي]|مستوصف|مركز|مول|مطعم|كافيه|وادي)";
const AT_PLACE = new RegExp(`(?:^|\\s)[وف]?(?:في|بـ?)\\s*(${PLACE_NOUN}\\s+[\\p{L}]+(?:\\s+[\\p{L}]+)?)(?=\\s+(?:بدل|بدال|مش|مو|الساع[ةه]|الساعه|بكر[ةه]|اليوم|عشان|علشان)|[،,.!]|$)`, "u");
const PLACE_PREFIX = new RegExp(`(?:^|\\s)(?:بـ?|لـ?|في\\s+)(${PLACE_NOUN}\\s+[\\p{L}]+)`, "u");
const JOKE = /ههه|بهزر|امزح|أمزح|اتغشمر|أتغشمر|😂|🤣/u;
const COND_OR_PAST = /(?:^|\s)[وف]?(?:لو|اذا|ليه|ليش|امس|امبارح|البارح|البارحه)(?=\s|$)/;

const cleanPlace = (s: string) => s.trim().replace(/^[،,.:\s]+|[،,.:\s]+$/g, "").replace(/\s+/g, " ");

const INSTEAD_WORD = /(?:^|\s)(?:بدل|بدال|بدله|بدلها|بداله|بدالها|مش|مو)(?=\s|$)/;
const BECAME_MOVE = /(?:^|\s)[وف]?(?:ال)?(?:ميعاد|موعد|كشف|متابعه|مراجعه|جلسه|زياره|طلعه|كشته|رحله|خروجه|عزومه|نزهه)\s+(?:صار|صارت|بقي|بقت)(?=\s|$)/;
const BECAME_WORD = /(?:^|\s)[وف]?(?:صار|صارت|بقي|بقت)(?=\s|$)/;

const IN_HAND_NUM = "(?:\\d[\\d,.]*|الف|الفين|ميه|ميتين)";
/** «معنا ١٢٠٠ ريال» / «عندنا ٥٠٠ ريال كاش»: stripped before statedStart so cash digits do not break oneClock. */
const IN_HAND = new RegExp(
  `(?:^|\\s)[وف]?(?:معايا|معاي|معي|وياي|معانا|معنا|ويانا|عندي|عندنا|فاضل|فاضلي|فاضلنا|باقي|باقيلي)(?:\\s(?:معايا|معانا|معنا|بس|حوالي|كاش|مبلغ|(?:في|ف)\\s\\S+))*\\s${IN_HAND_NUM}` +
    "(?:\\s(?:الف|الاف|و\\S*ميه|جنيه|ريال|درهم|دينار|كاش|بس|(?:في|ف) (?:الدرج|المحفظه|البوك|الجيب|جيبي|ايدي)|بال(?:درج|محفظه|بوك|جيب)))*(?=\\s|$)",
  "g",
);

/** «الموعد صار …» with no word of which one: only the old hour says it. */
const BARE_MOVE = /(?:^|\s)[وف]?(?:ال)?(?:ميعاد|موعد)(?:ي)?\s+(?:صار|بقي|اتغير|تغير|اتنقل|انتقل|تاجل|اتاجل|تاخر|اتاخر|تقدم|اتقدم)(?=\s|$)/;
const OLD_HOUR = /(?:^|\s)(?:بدل|بدال|مش|مو|من) (?:الساعه )?(\d{1,2})(?=\s|$)/;
const SAYS_TOMORROW = /(?:^|\s)[وف]?(?:بكره|بكرا|باجر|باكر|غدا)(?=\s|$)/;

const OUTING_BLOCK =
  /(?:^|\s)[وف]?(?:كان|كانت|كانوا|فات|فاتت|رحت|رحنا|روحت|خلص|خلصت|اتلغي|اتلغت|ملغي|ملغيه|مفيش|مافيش|مافي|مافيه|ماكو|مش|مو|معندناش|ماعندناش)(?=\s|$)|(?:^|\s)[وف]?كل\s+(?:يوم|اسبوع|سبت|احد|حد|اتنين|اثنين|تلات|اربع|خميس|جمعه)(?=\s|$)/;
const OUTING_TRIGGER =
  /(?:^|\s)[وف]?(?:عندنا|عندي|ورانا|ورايا|معادنا|ميعادنا|موعدنا|طالعين|رايحين|نازلين|عاملين|مسوين|فيه)(?=\s|$)/;
const OUTING_NOUN_WORD = /^[وف]?(?:ال|لل|ل|ب)?(?:طلعه|كشته|رحله|خروجه|عزومه|نزهه)$/;
const APPT_NOUN_WORD = /^[وف]?(?:ال|لل|ل|ب)?(?:ميعاد|موعد|كشف|متابعه|مراجعه|جلسه|زياره)$/;
const BARE_APPT_WORD = /^[وف]?(?:ال|لل|ل|ب)?(?:ميعاد|موعد)$/;
const MED_DOSE_PHRASE =
  /(?:^|\s)[وف]?(?:تعطي|يعطي|اعطي|تدي|يدي|ياخد|تاخد|يشرب|تشرب)(?:ها|ه|هم)?\s.{0,20}(?:دوا|دواء|علاج|جرعه|حبوب|برشام|مضاد|كبسول|انسولين|شراب|بخاخ|قطره|مرهم)/;
const OUTING_PLACE_PLAIN =
  /^(?:ال)?(?:روضه|شعيب|حديقه|منتزه|مزرعه|استراحه|شاليه|فرع|عياده|مستشفي|مستوصف|مركز|مول|مطعم|كافيه|وادي|نادي|بر|شاطي|شاطئ|بحر|بيت)$/;
const ATTACHED_PLACE = /^([^\p{L}]*)(لل|بـ?|لـ?)(.+)$/u;
const PLACE_STOP_WORD =
  /^(?:و\p{L}+|ف\p{L}+|الساعه|ساعه|بكره|بكرا|باجر|باكر|غدا|اليوم|النهارده|الليله|يوم|السبت|الاحد|الحد|الاتنين|الاثنين|التلات|الثلاثاء|الثلاثا|الاربع|الاربعاء|الاربعا|الخميس|الجمعه|معنا|معانا|معايا|معاي|معي|عندنا|عندي|ورانا|ورايا|بدل|بدال|مش|مو|عشان|علشان|لان|الصبح|الصباح|صباحا|الظهر|الضهر|ضهرا|ظهرا|العصر|المغرب|العشاء|العشا|مساءا|مساء|المسا|بالليل|بليل|ليلا|الفجر|ونص|ونصف|وربع|وتلت|من|الي|علي|في|ب|ل)$/u;
const TOPIC_STOP_WORD =
  /^(?:و\p{L}*|ف\p{L}*|الساعه|ساعه|بكره|بكرا|باجر|باكر|غدا|اليوم|النهارده|الليله|يوم|السبت|الاحد|الحد|الاتنين|الاثنين|التلات|الثلاثاء|الثلاثا|الاربع|الاربعاء|الاربعا|الخميس|الجمعه|معنا|معانا|معايا|معاي|معي|عندنا|عندي|ورانا|ورايا|بدل|بدال|مش|مو|عشان|علشان|لان|الصبح|الصباح|صباحا|الظهر|الضهر|العصر|المغرب|العشاء|العشا|مساءا|مساء|بالليل|بليل|ليلا|الفجر|من|الي|علي|في|ب|ل)$/u;
const DEPART_OR_SMALL =
  /^[وف]?(?:نمشي|نطلع|ننزل|نروح|نتحرك|هنمشي|هننزل|هنطلع|بنطلع|بنمشي|رايحين|طالعين|نازلين|عاملين|مسوين|عندنا|عندي|ورانا|ورايا|معادنا|ميعادنا|موعدنا|فيه|في|ب|ل|معنا|معانا|و)$/;

const trimPunct = (s: string) => s.replace(/^[^\p{L}\p{M}]+|[^\p{L}\p{M}\p{N}]+$/gu, "");

function stripInHand(text: string): string {
  const raw = tokens(text);
  const nonEmpty = raw.filter((t) => t.word);
  if (!nonEmpty.length) return text;
  const p = nonEmpty.map((t) => t.word).join(" ");
  const starts: number[] = [];
  let pos = 0;
  for (const t of nonEmpty) {
    starts.push(pos);
    pos += t.word.length + 1;
  }
  const drop = new Set<Token>();
  for (const m of p.matchAll(IN_HAND)) {
    const start = (m.index ?? 0) + (m[0].startsWith(" ") ? 1 : 0);
    const end = (m.index ?? 0) + m[0].length;
    for (let i = 0; i < nonEmpty.length; i++) {
      const tEnd = starts[i] + nonEmpty[i].word.length;
      if (starts[i] < end && tEnd > start) drop.add(nonEmpty[i]);
    }
  }
  if (!drop.size) return text;
  return rawOf(raw.filter((t) => !drop.has(t))).trim();
}

function matchPlaceAt(list: readonly Token[], idx: number): { titlePart: string; placeLabel: string; endIdx: number } | null {
  const tok = list[idx];
  if (!tok?.word) return null;
  let headTitle = "";
  let headRaw = "";
  let headIdx = idx;
  if (tok.word === "في" && list[idx + 1]?.word) {
    const nextRaw = trimPunct(list[idx + 1].raw);
    if (!OUTING_PLACE_PLAIN.test(plain(nextRaw))) return null;
    headTitle = `في ${nextRaw}`;
    headRaw = nextRaw;
    headIdx = idx + 1;
  } else {
    const m = ATTACHED_PLACE.exec(trimPunct(tok.raw));
    if (!m) return null;
    const rawPrep = m[2];
    const rest = m[3];
    if (!OUTING_PLACE_PLAIN.test(plain(rest))) return null;
    headTitle = `${rawPrep}${rest}`;
    headRaw = rawPrep === "لل" && !rest.startsWith("ال") ? `ال${rest}` : rest;
  }
  const tail: string[] = [];
  let endIdx = headIdx + 1;
  while (endIdx < list.length && tail.length < 2) {
    if (/[،,.!؟?;:]$/.test(list[endIdx - 1].raw)) break;
    const next = list[endIdx];
    if (!next.word || /\d/.test(next.word) || PLACE_STOP_WORD.test(next.word)) break;
    tail.push(trimPunct(next.raw));
    endIdx++;
  }
  const suffix = tail.length ? ` ${tail.join(" ")}` : "";
  return { titlePart: `${headTitle}${suffix}`, placeLabel: `${headRaw}${suffix}`, endIdx };
}

/**
 * Reads a clearly stated outing or non-medical appointment and returns the outing plus leftover words.
 * null = ambiguous, past/cancelled/negated/recurring, move request, medical, private, or missing day/hour.
 */
export function outingRemainder(
  text: string,
  now: LocalNow & { time_zone?: string },
): { outing: StatedOuting; leftWords: string[] } | null {
  if (!text || text.length > 350 || /[؟?]/.test(text) || JOKE.test(text)) return null;
  const p = plain(text);
  if (PRIVATE.test(p) || sensitiveTopic(text) || COND_OR_PAST.test(p) || OUTING_BLOCK.test(p)) return null;
  if (readOutingChange(text) !== null) return null;

  const cleaned = stripInHand(text);
  const cp = plain(cleaned);
  if (!OUTING_TRIGGER.test(cp) && !OUTING_NOUN.test(cp)) return null;
  if (MED_DOSE_PHRASE.test(cp)) return null;

  const list = tokens(cleaned);
  let nounIdx = list.findIndex((t) => OUTING_NOUN_WORD.test(t.word));
  const isOuting = nounIdx >= 0;
  if (!isOuting) {
    nounIdx = list.findIndex((t) => APPT_NOUN_WORD.test(t.word));
    if (nounIdx < 0 || medical(cleaned)) return null;
  }

  const startsAt = statedStart(cleaned, now);
  if (!startsAt) return null;

  const nounRaw = trimPunct(list[nounIdx].raw).replace(/^[وف]?(?:ال|لل|بـ?|لـ?)?/, "");
  if (!nounRaw) return null;

  const bareAppt = !isOuting && BARE_APPT_WORD.test(list[nounIdx].word);
  const consumed = new Set<number>([nounIdx]);
  let place: { titlePart: string; placeLabel: string; endIdx: number } | null = null;
  let placeStart = -1;
  const topicWords: string[] = [];

  for (let i = nounIdx + 1; i < list.length; i++) {
    if (/[،,.!؟?;:]$/.test(list[i - 1].raw)) break;
    const found = matchPlaceAt(list, i);
    if (found) {
      place = found;
      placeStart = i;
      break;
    }
    const tok = list[i];
    if (!tok.word || /\d/.test(tok.word) || TOPIC_STOP_WORD.test(tok.word)) break;
    if (bareAppt && topicWords.length < 2) {
      topicWords.push(trimPunct(tok.raw));
      consumed.add(i);
      continue;
    }
    if (i > nounIdx + 1) break;
  }

  if (place && placeStart >= 0) {
    for (let i = placeStart; i < place.endIdx; i++) consumed.add(i);
  }

  let title = [nounRaw, ...topicWords].join(" ");
  if (place) {
    const withPlace = `${title} ${place.titlePart}`;
    if (withPlace.length <= 60) title = withPlace;
  }
  if (title.length > 60) title = nounRaw.slice(0, 60);

  const leftWords = list
    .filter((_, i) => !consumed.has(i))
    .map((t) => t.word)
    .filter((w) => w && !FILLER.test(w) && !SMALL.test(w) && !WHEN.test(w) && !DEPART_OR_SMALL.test(w));

  return {
    outing: { title, starts_at: startsAt, place_label: place?.placeLabel ?? null, kind: "personal" },
    leftWords,
  };
}

const TAKE_STEM = /^(?:ودي|وصل|اخد|اخذ)$/;
const TAKE_IMP = /^[وف]?(?:ودي|وصلي|خد|خدي|خذ|خذي)$/;
const VISIT_NOUN = /^[وف]?(?:ال|لل|ل|ب)?(?:دكتور|دكتوره|طبيب|كشف|متابعه|مراجعه|ميعاد|موعد|جلسه|عياده|مستشفي|مستوصف)$/;
const NOT_PLANNED = /^[وف]?(?:مش|مو|ما|لا|بلاش|كان|كانت|كانوا)$/;

/**
 * Medical visits inside an order to take somebody: «… وتودي تيتة دكتور العيون بكرة ١١ الصبح في عيادة النور». One per person named
 * after the verb, saved as the sender's appointment for them. A dose, a condition, the past or an unclear hour gives nothing.
 */
export function statedVisits(said: string, book: Book, now: LocalNow & { time_zone?: string }): StatedOuting[] {
  if (said.length > 600 || /[؟?]/.test(said) || JOKE.test(said) || PRIVATE.test(plain(said)) || sensitiveTopic(said)) return [];
  const t = tokens(said), out: StatedOuting[] = [];
  const ends = (x: Token) => /[.!\n]$/.test(x.raw);
  for (let i = 0; i < t.length; i++) {
    const verb = VERB.exec(t[i].word);
    if (!(verb ? TAKE_STEM.test(verb[4]) : TAKE_IMP.test(t[i].word)) || NOT_PLANNED.test(t[i - 1]?.word ?? "")) continue;
    const who = peopleAt(t, i + 1, book, false);
    if (who?.people.length !== 1) continue;
    let noun = who.next;
    if (/^(?:عند|الي|ل)$/.test(t[noun]?.word ?? "")) noun++;
    if (!VISIT_NOUN.test(t[noun]?.word ?? "")) continue;
    let end = noun + 1;
    while (end < t.length && !ends(t[end - 1]) && !(t[end].word.startsWith("و") && (VERB.test(t[end].word) || personAt(t, end, book, false, true)))) end++;
    let start = i;
    while (start > 0 && !ends(t[start - 1])) start--;
    const clause = rawOf(t.slice(i, end)), cp = plain(clause);
    if (COND_OR_PAST.test(plain(rawOf(t.slice(start, end)))) || OUTING_BLOCK.test(cp) || MED_DOSE_PHRASE.test(cp) || !medical(clause)) continue;
    const startsAt = statedStart(clause, now);
    if (!startsAt) continue;
    const title = [trimPunct(t[noun].raw).replace(/^[وف]?(?:ال|لل|ل|ب)/, "")];
    let place: string | null = null;
    for (let j = noun + 1; j < end; j++) {
      place = matchPlaceAt(t.slice(0, end), j)?.placeLabel ?? null;
      if (place) break;
      if (j === noun + title.length && title.length < 3 && !/\d/.test(t[j].word) && !TOPIC_STOP_WORD.test(t[j].word)) title.push(trimPunct(t[j].raw));
    }
    out.push({ title: title.join(" "), starts_at: startsAt, place_label: place, kind: "medical", for_person: who.people[0].name });
  }
  return out;
}

/** Pure parser for a clearly stated personal outing or non-medical appointment. null = do not save. */
export function readStatedOuting(text: string, now: LocalNow & { time_zone?: string }): StatedOuting | null {
  return outingRemainder(text, now)?.outing ?? null;
}

/** Pure parser for a shared outing or appointment time/place change statement. null = not such a message. */
export function readOutingChange(said: string): OutingChangeParsed | null {
  if (!said || said.length > 400 || /[؟?]/.test(said) || JOKE.test(said)) return null;
  const p = plain(said);
  if (PRIVATE.test(p) || sensitiveTopic(said) || COND_OR_PAST.test(p)) return null;
  if (!MOVE_VERB.test(p) && !BECAME_MOVE.test(p) && !(BECAME_WORD.test(p) && INSTEAD_WORD.test(p))) return null;
  const outing = OUTING_NOUN.exec(p);
  const appt = outing ? null : APPT_NOUN.exec(p);
  const noun = outing ?? appt;
  if (!noun) return null;

  const times = [...said.matchAll(TIME_MOVE)].map((m) => `الساعة ${m[1].trim()}`);
  const timePhrase = times.length ? times.at(-1)! : null;

  let newPlace: string | null = null;
  let oldPlace: string | null = null;
  const go = GO_PLACE.exec(said);
  const instead = IN_INSTEAD_PLACE.exec(said);
  const atPlace = !go && !instead ? AT_PLACE.exec(said) : null;
  if (go) {
    newPlace = cleanPlace(go[1]);
  } else if (instead) {
    newPlace = cleanPlace(instead[1]);
    oldPlace = cleanPlace(instead[2]);
  } else if (atPlace) {
    newPlace = cleanPlace(atPlace[1]);
  }
  const mentioned = PLACE_PREFIX.exec(said);
  if (mentioned) {
    const candidate = cleanPlace(mentioned[1]);
    if (!oldPlace && (!newPlace || plain(candidate) !== plain(newPlace))) oldPlace = candidate;
  }

  if (!timePhrase && !newPlace) return null;
  return { kind: outing ? "outing" : "appointment", timePhrase, newPlace, oldPlace, outingWord: noun[1] };
}

/** Replaces the old place inside the title (keeping its preposition) so no stale place remains. */
export function updatedOutingTitle(oldTitle: string, newPlace: string | null, oldPlace: string | null, hadPlaceLabel = false): string {
  if (!newPlace) return oldTitle;
  const useFi = /^فرع\s|^عياد|^مستشف|^مستوصف|^مركز/.test(newPlace);
  if (oldPlace) {
    const esc = oldPlace.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const re = new RegExp(`(في\\s+|[بل]?)\\s*(?:${PLACE_NOUN}\\s+)?${esc}`, "u");
    if (re.test(oldTitle)) {
      return oldTitle.replace(re, (_, prep: string) => `${prep.trim() === "في" || (!prep && useFi) ? "في " : (prep || "ب")}${newPlace}`);
    }
  }
  const generic = new RegExp(`(في\\s+|[بل])(${PLACE_NOUN}\\s+[\\p{L}]+)`, "u");
  if (generic.test(oldTitle)) {
    return oldTitle.replace(generic, (_, prep: string) => `${prep.trim() === "في" || useFi ? "في " : prep}${newPlace}`);
  }
  if (hadPlaceLabel) return oldTitle;
  const pOld = plain(oldTitle), pNew = plain(newPlace);
  return pOld.includes(pNew) ? oldTitle : `${oldTitle} — ${newPlace}`;
}

/** True when [appt.for_person] names the speaker (handles kinship prefixes like «تيتة نادية» / «نادية»). */
function isSubjectOf(appt: OutingAppt, aliases: readonly string[]): boolean {
  if (!appt.for_person) return false;
  const stripKin = (s: string) => plain(s).replace(/^(?:تيته|تيتا|ماما|بابا|جدتي|جدي|يدتي|يدي|عمو|خالو|خالتي|عمتي|خالي|عمي|ام|ابو)\s+/, "").trim();
  return aliases.some((a) => {
    if (!a) return false;
    if (samePerson(appt.for_person, a)) return true;
    const fp = stripKin(appt.for_person!), al = stripKin(a);
    return fp.length >= 3 && al.length >= 3 && fp === al;
  });
}

/** Rewrites only the matching appointment's old hour and place inside a free open ask question. */
export function rewriteAskForMove(question: string, info: AskMoveUpdate): string | null {
  if (!question || PRIVATE.test(plain(question))) return null;
  const apptWords = about(`${info.appt.title} ${info.appt.place_label ?? ""} ${info.appt.for_person ?? ""}`);
  const qWords = about(question);
  const hits = apptWords.filter((w) => qWords.some((q) => agree(w, q))).length;
  if (hits < 2) return null;

  let next = question;
  const hourAscii = String(info.oldClockHour);
  const hourAr = hourAscii.replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);
  const hourPat = `(?:${hourAscii}|${hourAr})`;
  const timeRe = new RegExp(`(?<![\\d٠-٩:])(?:الساع[ةه]\\s+)?${hourPat}(?::[0٠]{2})?(?:\\s*${CLOCK_PART})?(?![\\d٠-٩:])`, "gu");
  next = next.replace(timeRe, info.newTimeLabel);

  if (info.newPlace && info.oldPlace) {
    const esc = info.oldPlace.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const placeRe = new RegExp(`(?:${PLACE_NOUN}\\s+)?${esc}`, "u");
    next = next.replace(placeRe, info.newPlace);
  }
  return next !== question ? next : null;
}

/** Moves [existingStartsAt] to [timePhrase] keeping the appointment's own local date. */
export function computeMovedStart(existingStartsAt: string, timePhrase: string, now: LocalNow & { time_zone?: string }): string | null {
  const existingMs = Date.parse(existingStartsAt);
  if (!Number.isFinite(existingMs)) return null;
  const tz = now.time_zone || "UTC";
  const dateStr = new Date(existingMs).toLocaleDateString("en-CA", { timeZone: tz });
  const offset = now.utc_offset || "+00:00";
  const parsed = saidTime(timePhrase, { date: dateStr, time: "00:00", utc_offset: offset });
  if (!parsed) return null;
  const movedMs = Date.parse(parsed.iso);
  if (!Number.isFinite(movedMs) || Math.abs(movedMs - existingMs) < 60_000) return null;
  return parsed.iso;
}

const OUTING_SYNONYMS = /طلعه|كشته|رحله|خروجه|عزومه|نزهه/;
const formatClock = (iso: string, tz: string) =>
  new Date(iso).toLocaleTimeString("ar-EG-u-nu-latn", { timeZone: tz, hour: "numeric", minute: "2-digit" });

function matchesOuting(appt: OutingAppt, parsed: OutingChangeParsed): boolean {
  const hay = plain(`${appt.title} ${appt.place_label ?? ""}`);
  if (parsed.oldPlace && hay.includes(plain(parsed.oldPlace))) return true;
  if (hay.includes(parsed.outingWord)) return true;
  return OUTING_SYNONYMS.test(hay);
}

/** Applies a shared outing change when allowed, or sends an offer row to its owner when not. */
export async function handleOutingChange(
  userId: string,
  said: string,
  port: OutingChangePort,
  now: LocalNow & { time_zone?: string },
  nowMs = Date.now(),
): Promise<OutingChangeResult | null> {
  const parsed = readOutingChange(said);
  if (!parsed) return null;
  // Money or a job for somebody in the same message would be lost here: the model reads it all.
  if (SPENT.test(plain(said)) || parseFastPath(said) || mayOrder(said)) return null;

  const me = await port.sender(userId);
  if (!me) return null;
  const scope = await port.scope(userId, me.familyId);
  const self = scope.members.find((m) => m.id === userId);
  if (!self || scope.degraded || self.minor) return null;

  const adults = scope.members.filter((m) => !m.minor);
  const allAppts = await port.appointments(adults.map((m) => m.id), nowMs);
  const speakerAliases = [me.alias ?? "", self.alias].filter(Boolean);
  const saidWords = about(said).filter((w) => !ANY_APPT.test(w));
  const open = allAppts.filter((a) => a.status === "upcoming" && Date.parse(a.starts_at) > nowMs && a.kind !== "private" && !isSurprise(a.title));
  const tz = now.time_zone || "UTC";
  const clockHour = (iso: string) => Number(new Date(iso).toLocaleTimeString("en-GB", { timeZone: tz, hour: "2-digit", hour12: false }).slice(0, 2)) % 12 || 12;
  let candidates = open.filter((a) => {
    if (parsed.kind === "outing") return a.kind !== "medical" && !medical(a.title) && matchesOuting(a, parsed);
    // Medical visits may only be moved by their owner or the family member the visit is for.
    const isMed = a.kind === "medical" || medical(a.title);
    if (isMed && a.user_id !== userId && !isSubjectOf(a, speakerAliases)) return false;
    const hay = `${a.title} ${a.place_label ?? ""}`;
    if (parsed.oldPlace && plain(hay).includes(plain(parsed.oldPlace))) return true;
    const apptWords = about(hay);
    return saidWords.some((w) => apptWords.some((aw) => agree(w, aw)));
  });
  // The patient's «الموعد صار ١٠ بدل ٩» is their own visit at that hour. shortcut: another visit of theirs that Zad never saved,
  // at the same hour, would be taken for this one; ask which when the message names a doctor.
  const p = plain(normalizeDigits(said)), oldHour = Number(OLD_HOUR.exec(p)?.[1] ?? 0);
  if (!candidates.length && parsed.kind === "appointment" && oldHour && BARE_MOVE.test(p)) {
    const tomorrow = new Date(nowMs + 86_400_000).toLocaleDateString("en-CA", { timeZone: tz });
    candidates = open.filter((a) =>
      (isSubjectOf(a, speakerAliases) || (a.user_id === userId && !a.for_person)) && clockHour(a.starts_at) === oldHour % 12 + (oldHour % 12 ? 0 : 12) &&
      (!SAYS_TOMORROW.test(p) || new Date(a.starts_at).toLocaleDateString("en-CA", { timeZone: tz }) === tomorrow)
    );
  }
  if (candidates.length !== 1) return null;

  const appt = candidates[0];
  const nextTitle = updatedOutingTitle(appt.title, parsed.newPlace, parsed.oldPlace, !!appt.place_label);
  const nextStart = parsed.timePhrase ? computeMovedStart(appt.starts_at, parsed.timePhrase, now) : null;
  if (!nextStart && nextTitle === appt.title && (!parsed.newPlace || parsed.newPlace === appt.place_label)) return null;

  const patch: { starts_at?: string; title?: string; place_label?: string | null } = {};
  if (nextStart) patch.starts_at = nextStart;
  if (nextTitle !== appt.title) patch.title = nextTitle;
  if (parsed.newPlace) patch.place_label = parsed.newPlace;

  const oldClockHour = clockHour(appt.starts_at);
  const whenLabel = formatClock(nextStart ?? appt.starts_at, tz);
  const placePart = parsed.newPlace ? ` في ${parsed.newPlace}` : "";
  const timePart = nextStart ? ` للساعة ${whenLabel}` : "";
  const canWriteDirectly = appt.user_id === userId ||
    (parsed.kind === "appointment" && isSubjectOf(appt, speakerAliases)) ||
    scope.grants(appt.user_id, "schedule");
  const ownerAlias = scope.members.find((m) => m.id === appt.user_id)?.alias ?? "صاحب الميعاد";
  const myAlias = me.alias ?? self.alias;
  const names = [...new Set([myAlias, ownerAlias, ...(parsed.newPlace ? [parsed.newPlace] : [])])];

  if (canWriteDirectly) {
    const ok = await port.updateAppointment(appt.user_id, appt.id, patch);
    if (!ok) return null;
    let asks: AskRow[] = [];
    if (port.refreshAsks) {
      asks = await port.refreshAsks(me.familyId, {
        appt,
        oldClockHour,
        newTimeLabel: whenLabel,
        newPlace: parsed.newPlace,
        oldPlace: parsed.oldPlace ?? appt.place_label,
      }) ?? [];
    }
    const summary = `عدّلت ميعاد «${nextTitle}»${timePart}${placePart}.`;
    const toldOwner = appt.user_id !== userId;
    if (toldOwner) {
      await port.notify(
        appt.user_id,
        parsed.kind === "outing" ? `تعديل على الطلعة من ${myAlias}` : `تعديل ميعاد من ${myAlias}`,
        `اتعدّل «${nextTitle}»${timePart}${placePart}.`,
        [myAlias, nextTitle, ...(parsed.newPlace ? [parsed.newPlace] : [])],
      );
    }
    // Whoever has the job of taking them, or was asked and has not answered. The owner and the speaker already know.
    const aliases = scope.members.map((m) => m.alias), visit = about(`${appt.title} ${appt.for_person ?? ""}`), told = new Set([userId, appt.user_id]);
    for (const row of asks) {
      const to = row.to_user_id ?? "";
      const part = standing(row, aliases).left.find((l) => l.state !== "no" && !l.own && visit.filter((w) => about(l.part).some((x) => agree(w, x))).length >= 2);
      if (!to || told.has(to) || !part) continue;
      told.add(to);
      await port.notify(to, `تعديل ميعاد من ${myAlias}`, `اتعدّل اللي عليك: «${part.part}».`, [myAlias, part.part]);
    }
    return {
      kind: "updated",
      reply: `تمام، ${summary}${toldOwner ? ` وبلّغت ${ownerAlias}.` : ""}`,
      executed: [{ tool: "update_appointment", ok: true, summary: summary.slice(0, -1) }],
      names,
    };
  }

  // Not granted: never mutate directly, never leak unshared appt.title to the proposer.
  const proposal = `ننقل ال${parsed.outingWord.replace(/ه$/, "ة")}${timePart}${placePart}؟`;
  const move: OutingMove = { appointment_id: appt.id, starts_at: nextStart ?? appt.starts_at, title: nextTitle, place_label: parsed.newPlace };
  const err = await port.insertOffer({
    family_id: me.familyId,
    from_user_id: userId,
    to_user_id: appt.user_id,
    handoff_kind: "agent_ask",
    status: "delivered",
    delivered_at: new Date(nowMs).toISOString(),
    payload: {
      free: true,
      question: proposal,
      message: proposal,
      domain: "schedule",
      from_alias: myAlias,
      to_alias: ownerAlias,
      move,
    },
  });
  if (err) return null;
  await port.notify(
    appt.user_id,
    `اقتراح من ${myAlias}`,
    `${myAlias} بيقترح تعديل «${appt.title}»${timePart}${placePart}. نعدّله؟`,
    [myAlias, appt.title, ...(parsed.newPlace ? [parsed.newPlace] : [])],
  );
  const reply = `مقدرش أعدّل ميعاد ${ownerAlias} من غير موافقة ${ownerAlias}، فبعت اقتراح التعديل${timePart}${placePart} وأول ما يوصل رد هقولك.`;
  return {
    kind: "offered",
    reply,
    executed: [{ tool: "relay_to_partner", ok: true, summary: `اتبعت اقتراح التعديل لـ${ownerAlias}` }],
    names,
  };
}

export function supabaseOutingChangePort(sb: SupabaseClient, userId: string): OutingChangePort {
  return {
    async sender(uid) {
      const { data } = await sb.from("family_members").select("id,family_id,alias").eq("user_id", uid).eq("is_home", true).limit(1).maybeSingle();
      const m = data as { id?: string; family_id?: string; alias?: string | null } | null;
      return m?.id && m.family_id ? { memberId: m.id, familyId: m.family_id, alias: m.alias ?? null } : null;
    },
    scope: (uid, familyId) => loadFamilyScope(sb, uid, familyId),
    async appointments(ownerIds, nowMs) {
      if (!ownerIds.length) return [];
      const { data, error } = await sb.from("zad_appointments")
        .select("id,user_id,title,kind,starts_at,place_label,for_person,status")
        .in("user_id", [...ownerIds])
        .eq("status", "upcoming")
        .gte("starts_at", new Date(nowMs).toISOString())
        .order("starts_at")
        .limit(100);
      if (error) return [];
      return (data ?? []) as OutingAppt[];
    },
    async updateAppointment(ownerId, id, patch) {
      const w = await commitIntent(sb, ownerId, { source: "app_chat", runId: null }, "update_appointment", { appointment_id: id, ...patch, by: userId }, "appointment.updated", {
        item_id: id,
        patch,
      });
      return w.ok;
    },
    async insertOffer(row) {
      const { error } = await sb.from("zad_agent_handoffs").insert(row);
      return error ? error.message : null;
    },
    async notify(uid, title, body, typed) {
      const { tellMember } = await import("./push.ts");
      await tellMember(sb, uid, title, body, typed);
    },
    async refreshAsks(familyId, update) {
      const since = new Date(Date.now() - 2 * 86_400_000).toISOString();
      const { data } = await sb.from("zad_agent_handoffs")
        .select("id,status,to_user_id,from_user_id,payload")
        .eq("family_id", familyId)
        .eq("handoff_kind", "agent_ask")
        .in("status", ["delivered", "done"])
        .gte("created_at", since)
        .limit(40);
      const rewritten: AskRow[] = [];
      for (const r of (data ?? []) as unknown as AskRow[]) {
        if (r.payload?.free !== true || typeof r.payload.question !== "string") continue;
        const nextQ = rewriteAskForMove(r.payload.question, update);
        if (!nextQ) continue;
        const payload = { ...r.payload, question: nextQ, message: nextQ };
        await sb.from("zad_agent_handoffs").update({ payload }).eq("id", r.id);
        rewritten.push({ ...r, payload });
      }
      return rewritten;
    },
  };
}

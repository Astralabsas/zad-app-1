// Somebody agreed to a part, its time passed and nobody said how it went: Zad asks the one who took it «حصل؟», once.
// The answer is read with no model against that line only. «آه» closes the part; «لأ» leaves it open and offers to tell the asker.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { proactiveTurn } from "../_shared/conversationLog.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { inDialect } from "../_shared/gulfWording.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";
import type { AgreedTask, Appt, DayPart } from "./dayChange.ts";
import { familyMeshEnabled } from "../_shared/familyAgentMesh.ts";
import { type AskRow, FREE_ASK_TTL_MS } from "./execAgentAsk.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import { allowedNow, type FamPush } from "./familyAwareWiring.ts";
import { plain, PRIVATE } from "./familyQuestion.ts";
import { partsOf, standing } from "./familyWork.ts";
import { quietFor } from "./openPlan.ts";
import { type Answer, lastAnswers, taskState } from "./taskState.ts";

const MIN = 60_000, HOUR = 60 * MIN;
/** Asked within the first; an answer still counts within the second. */
const ASK_FOR = 12 * HOUR, ANSWER_FOR = 36 * HOUR;

/** The hour it really had: the record's, unless the plan agreed on another one than the record held. */
function atItsHour(task: AgreedTask, appt: Appt): AgreedTask {
  const live = Date.parse(appt.starts_at), agreed = Date.parse(task.start);
  if (!Number.isFinite(live) || (task.was && Math.abs(live - Date.parse(task.was)) < 10 * MIN)) return task;
  return { ...task, start: appt.starts_at, end: new Date(live + Date.parse(task.end) - agreed).toISOString() };
}

export type AskedPart = DayPart & { payload: (DayPart["payload"] & { plan_key?: string }) | null };
export interface Overdue { part: AskedPart; task: AgreedTask; appts: Appt[] }

/**
 * Parts whose time passed 45 min to 12 h ago with no word. Closing is per part, so a part is asked about once, when its last
 * live task has ended. A task that is done, cancelled or deleted is not asked about.
 * Chat-agreed asks are not here: openPlan.ts judges them «quiet» by age, not by an hour that passed.
 */
export function overdue(parts: readonly AskedPart[], appointments: readonly Appt[], nowMs: number, within = ASK_FOR): Overdue[] {
  return parts.flatMap((part): Overdue[] => {
    // Only a day-plan part has «agreed but not done» (status done, done_at null).
    if (!(part.status === "accepted" || part.status === "done") || taskState(part) !== "open" || !part.payload?.plan_key) return [];
    const live = (part.payload.tasks ?? []).flatMap((agreed) => {
      const appt = appointments.find((a) => a.id === agreed.id);
      if (appt?.status !== "upcoming" || isSurprise(agreed.title) || isSurprise(appt.title)) return [];
      const task = atItsHour(agreed, appt);
      return [{ task, appt, end: Date.parse(task.end) }];
    }).sort((a, b) => a.end - b.end);
    const last = live.at(-1);
    if (!last || taskState(part, undefined, last.end, nowMs) !== "waiting" || !(nowMs - last.end >= 45 * MIN && nowMs - last.end <= within)) return [];
    return [{ part, task: last.task, appts: live.map((l) => l.appt) }];
  });
}

/** A part somebody said yes to in the chat: [index] is its place in partsOf(question). */
export interface ChatPart { row: AskRow; index: number; part: string }

/**
 * Yes-parts that went quiet at most [within] ago. Only something to do: a question for information has no verb.
 * [rows] carry the other asks of the same asker too, so what somebody else did is not asked about.
 */
export function chatDue(rows: readonly AskRow[], names: readonly string[], nowMs: number, within = 24 * HOUR): ChatPart[] {
  return [...new Set(rows.map((r) => r.from_user_id))].flatMap((asker) => {
    const theirs = rows.filter((r) => r.from_user_id === asker);
    return standing(theirs, names).left.flatMap((item): ChatPart[] => {
      const row = theirs.find((r) => r.id === item.row)!, text = row.payload.question ?? "", quiet = quietFor(row, nowMs);
      if (item.state !== "yes" || item.own || !(quiet > 0 && quiet <= within) || PRIVATE.test(plain(text)) || isSurprise(text)) return [];
      const parts = partsOf(text, names), index = parts.findIndex((p) => p.text === item.part);
      return parts[index]?.verbs.length ? [{ row, index, part: item.part }] : [];
    });
  });
}

/** The same rows supabaseAgentAskPort.freeRows reads, for one person who was asked or for every home. */
async function loadChat(sb: SupabaseClient, nowMs: number, to?: string): Promise<AskRow[]> {
  if (!familyMeshEnabled()) return [];
  let q = sb.from("zad_agent_handoffs").select("id,status,from_user_id,to_user_id,family_id,created_at,done_at,payload")
    .eq("handoff_kind", "agent_ask").in("status", ["delivered", "done"]).gte("created_at", new Date(nowMs - 2 * FREE_ASK_TTL_MS).toISOString());
  if (to) q = q.eq("to_user_id", to);
  // shortcut: the newest 500 of every home in one read; page it when the homes outgrow that.
  return rows<AskRow>(await q.order("created_at", { ascending: false }).limit(500)).filter((r) => r.payload?.free === true);
}

export const HAPPENED_PART_WORDS = "«{part}»: حصل؟";
export const happenedPartText = (part: string): string => fill(HAPPENED_PART_WORDS, { part: part.trim().replace(/[\s.؟?]+$/, "").slice(0, 160) });

export const HAPPENED_WORDS = "{what} كان الساعة {old}. حصل؟";
export const STILL_OPEN_WORDS = "تمام، لسه مفتوح.";
export const CANT_WORDS = "تمام، مفيش مشكلة.";
export const PARTIAL_WORDS = "تمام، سجلت إنك عملت جزء منها.";
export const TELL_ASKER_WORDS = " تحب أبلّغ {asker}: «{bare} لسه ماتمش»؟";
export const CLOSED_WORDS = "تمام، حسبتها خلصت.";
export const CLOSED_TOLD_WORDS = "تمام، بلّغت {asker}.";
export const NEWS_TITLE = "خبر من {who}";
export const NEWS_BODY = "{what}: خلصت.";

const fill = (words: string, with_: Record<string, string>) => words.replace(/\{(\w+)\}/g, (_, k) => with_[k]);

function named(o: Overdue) {
  if (o.appts.some((a) => a.kind === "private")) return { what: "الميعاد", bare: "الميعاد" };
  const titles = o.appts.map((a) => `«${a.title.replace(/[«»]/g, "").trim()}»`).join(" و");
  return { what: `ميعاد ${titles}`, bare: `ميعاد ${titles.replace(/[«»]/g, "")}` };
}

export function happenedText(o: Overdue, timeZone: string): string {
  const d = new Date(o.task.start);
  return fill(HAPPENED_WORDS, { what: named(o).what, old: clock(Math.floor(d.getTime() / MIN) + tzOffsetMin(d, timeZone)) });
}

const COLS = "id,title,kind,starts_at,status,user_id,for_person";
const rows = <T>(r: { data: unknown; error: unknown }): T[] => {
  if (r.error) throw new Error((r.error as { message?: string }).message ?? "read failed");
  return (r.data ?? []) as T[];
};

/** Agreed day parts that may be overdue, with their appointment rows. One read; with no part, nothing else is read. */
async function load(sb: SupabaseClient, nowMs: number, to?: string): Promise<{ parts: AskedPart[]; appts: Appt[] }> {
  let q = sb.from("zad_agent_handoffs").select("id,from_user_id,to_user_id,status,done_at,payload").eq("handoff_kind", "errand")
    .in("status", ["accepted", "done"]).is("done_at", null).gte("payload->>day", new Date(nowMs - 48 * HOUR).toISOString().slice(0, 10));
  if (to) q = q.eq("to_user_id", to);
  // shortcut: 500 open parts of the last two days in one read; page it when the homes outgrow that.
  const parts = rows<AskedPart>(await q.limit(500)).filter((p) => p.payload?.tasks?.length);
  if (!parts.length) return { parts, appts: [] };
  const said = await lastAnswers(sb, parts.map((p) => p.id));
  for (const p of parts) p.said = said.get(p.id);
  const ids = [...new Set(parts.flatMap((p) => p.payload!.tasks!.map((t) => t.id)))];
  return { parts, appts: rows<Appt>(await sb.from("zad_appointments").select(COLS).in("id", ids)) };
}

const zoneOf = async (sb: SupabaseClient, userId: string) =>
  // shortcut: an account with no timezone is read as Cairo, as runFamilyAware does.
  rows<{ timezone: string | null }>(await sb.from("zad_users").select("timezone").eq("id", userId))[0]?.timezone || "Africa/Cairo";

export interface AskHappenedDeps {
  push: FamPush;
  /** The line in the account's own dialect. */
  word: (userId: string, text: string) => Promise<string>;
}

/** On the wake-suggestions cron, so a home where nobody writes is asked too. One question per person per run. */
export async function runAskHappened(sb: SupabaseClient, deps: AskHappenedDeps, now: Date = new Date(), run: RunPart = {}): Promise<number> {
  let sent = 0;
  const { parts, appts } = await load(sb, now.getTime());
  const due = overdue(parts, appts, now.getTime()), asks = await loadChat(sb, now.getTime());
  const people = [...due.map((o) => o.part.to_user_id), ...chatDue(asks, [], now.getTime()).map((c) => c.row.to_user_id!)];
  for (const who of accountsOfPart([...new Set(people)], run.part, run.parts)) {
    try {
      const scope = await loadFamilyScope(sb, who);
      const self = scope.members.find((m) => m.id === who);
      if (scope.degraded || !self || self.minor) continue;
      const chat = chatDue(asks, scope.members.map((m) => m.alias), now.getTime())
        .filter((c) => c.row.to_user_id === who && !scope.members.find((m) => m.id === c.row.from_user_id)?.minor);
      const keyed = [
        ...due.filter((o) => o.part.to_user_id === who)
          .map((o) => ({ line: async () => happenedText(o, await zoneOf(sb, who)), key: `aware:happened:${o.part.id}:${o.task.id}` })),
        ...chat.map((c) => ({ line: () => Promise.resolve(happenedPartText(c.part)), key: `aware:happened:${c.row.id}:${c.index}` })),
      ];
      if (!keyed.length) continue;
      const told = new Set(
        rows<{ channel: string }>(await sb.from("zad_attention_sends").select("channel").eq("user_id", who).in("channel", keyed.map((k) => k.key))).map((r) => r.channel),
      );
      const next = keyed.find((k) => !told.has(k.key));
      if (!next || !(await allowedNow(sb, who, now))) continue;
      const text = await deps.word(who, await next.line());
      // Over today's cap: said on a later run.
      if ((await deps.push(who, "زاد", text)) === "capped") continue;
      await sb.from("zad_chat_turns").insert({ user_id: who, role: "assistant", text: proactiveTurn("", text) });
      await sb.from("zad_attention_sends").insert({ user_id: who, channel: next.key, critical: true });
      sent++;
    } catch (e) {
      console.error("[ask_happened] person failed:", (e as Error).message);
    }
  }
  return sent;
}

export interface HappenedPort {
  /** This person's agreed parts and the asker's name on each. */
  mine(nowMs: number): Promise<{ parts: AskedPart[]; appts: Appt[]; asks?: AskRow[]; timeZone: string; names: Record<string, string> }>;
  /** Writes the answer through zad_day_plan_answer_service (done sets done_at, like the confirm button). */
  answer(handoffId: string, answer: Answer): Promise<boolean>;
  /** This person's agreed, not yet done day-plan parts of today, with or without an appointment. */
  today?(nowMs: number): Promise<{ parts: TodayPart[]; names: Record<string, string> }>;
}

/** [label] tells them apart; [what] is what the asker hears. */
export interface TodayPart { id: string; from_user_id: string; to_user_id: string; label: string; what: string }

export function todayParts(parts: readonly AskedPart[], appts: readonly Appt[]): TodayPart[] {
  return parts.flatMap((p): TodayPart[] => {
    const own = (p.payload?.tasks ?? []).flatMap((t) => appts.filter((a) => a.id === t.id).map((a) => ({ ...a, agreed: t.title })));
    const message = String((p.payload as { message?: string } | null)?.message ?? "");
    if (own.some((a) => isSurprise(a.title) || isSurprise(a.agreed)) || isSurprise(message)) return [];
    const base = { id: p.id, from_user_id: p.from_user_id, to_user_id: p.to_user_id };
    if (own.length) {
      const { what, bare } = named({ appts: own } as unknown as Overdue);
      return [{ ...base, what, label: bare.replace(/^ميعاد /, "") }];
    }
    // The message is «خطة يوم …:» then one «- » line per thing.
    const label = message.split("\n").map((l) => l.replace(/^- /, "").trim()).filter((l) => l && !l.startsWith("خطة يوم")).join("، ").replace(/[«»]/g, "").slice(0, 80) || "جزء الخطة";
    return [{ ...base, what: `«${label}»`, label }];
  });
}

export function supabaseHappenedPort(sb: SupabaseClient, userId: string): HappenedPort {
  return {
    async mine(nowMs) {
      const found = { ...await load(sb, nowMs, userId), asks: await loadChat(sb, nowMs, userId) };
      if (!found.parts.length && !found.asks.length) return { ...found, timeZone: "", names: {} };
      const scope = await loadFamilyScope(sb, userId);
      return { ...found, timeZone: await zoneOf(sb, userId), names: Object.fromEntries(scope.members.map((m) => [m.id, m.alias])) };
    },
    async answer(handoffId, answer) {
      const { data, error } = await sb.rpc("zad_day_plan_answer_service", { p_user: userId, p_handoff: handoffId, p_answer: answer });
      return !error && (data as { ok?: boolean } | null)?.ok === true;
    },
    async today(nowMs) {
      const timeZone = await zoneOf(sb, userId), day = new Date(nowMs).toLocaleDateString("en-CA", { timeZone });
      const parts = rows<AskedPart>(
        await sb.from("zad_agent_handoffs").select("id,from_user_id,to_user_id,status,done_at,payload").eq("handoff_kind", "errand")
          .eq("to_user_id", userId).in("status", ["accepted", "done"]).is("done_at", null).eq("payload->>day", day).limit(50),
      ).filter((p) => p.payload?.plan_key);
      if (!parts.length) return { parts: [], names: {} };
      const ids = parts.flatMap((p) => p.payload!.tasks?.map((t) => t.id) ?? []);
      const appts = ids.length ? rows<Appt>(await sb.from("zad_appointments").select(COLS).in("id", ids)) : [];
      const scope = await loadFamilyScope(sb, userId);
      return { parts: todayParts(parts, appts), names: Object.fromEntries(scope.members.map((m) => [m.id, m.alias])) };
    },
  };
}

// Matched on plain(): the whole message, so «آه بس الخياط مقفل» is left to the rest of the chat.
const DID = /^(?:(?:اه|ايوه|ايوا|اي|نعم|اكيد|yes)(?: (?:حصل|صار|تم|خلصته?|خلصتها|خلصنا))?|حصل|صار|تم|خلصته|خلصتها|خلصت|خلاص خلصته?)(?: (?:يا زاد|الحمد لله|الحمدلله))?$/;
const NOT_YET = /^(?:(?:لا|لاء|لأ|no)(?: (?:لسه|لسا|ليسا|بعدني))?|لسه|لسا|لسه لا|ما ?حصلش|ما حصل|ما صار|ما ?خلصتش|ما خلصت|لسه ما ?خلصتش)(?: (?:يا زاد|والله))?$/;

const SUFFIX = "(?: (?:يا زاد|والله|للاسف))?$";
// Could not: the part was not done and will not be, with no reason said. «ما قدرتش»/«مقدرتش», «ما لحقت», «ما عرفت», «ما قدرنا».
const CANT = new RegExp(`^(?:لا )?(?:ما ?|م)(?:قدرت|قدرنا|لحقت|لحقنا|عرفت|عرفنا|لقيت|لقينا)ش?${SUFFIX}`);
// Part of it: «عملت جزء», «جبت نصها», «اشتريت كذا بس». A bare «بس» with a short thing; anything longer is left to the chat.
const PARTIAL = new RegExp(`^(?:(?:عملت|خلصت|جبت|اشتريت|شريت|سويت|خلصنا|جبنا|اشترينا) (?:جز|جزء|شويه|شوية|بعض|نص|نصف|شي|حاجه)(?: منها| منه)?|(?:عملت|خلصت|جبت|اشتريت|شريت|سويت) (?:نصها|نصه|نصفها|نصفه|بعضها|بعضه|جز منها|جز منه)|(?:عملت|خلصت|جبت|اشتريت|شريت|سويت) \\S+(?: \\S+)? بس)${SUFFIX}`);

/** What the person answered to «حصل؟». null = not an answer to it, the turn goes on. */
export function answerOf(said: string): Answer | null {
  const t = plain(said);
  if (DID.test(t)) return "done";
  if (CANT.test(t)) return "cant";
  if (PARTIAL.test(t)) return "partial";
  return NOT_YET.test(t) ? "not_yet" : null;
}
export const mayAnswerHappened = (said: string): boolean => answerOf(said) !== null;

// «خلصت، جبت العيش»: what they got may follow, and nothing that takes it back.
const GOT = /^(?:و ?)?(?:جبت|اشتريت|شريت) (?!(?:.* )?(?:بس|لكن|لا|ما|مش|مو)(?: |$))/;

/**
 * An answer clear enough without «حصل؟» before it: «خلصت…» or «ما قدرت / ما لحقت». A bare «آه», «تم» or «حصل»
 * answers whatever Zad said last, so it is not one. A question is not one.
 */
export function clearAnswerOf(said: string): "done" | "cant" | null {
  if (/[؟?]/.test(said)) return null;
  const [head = "", ...rest] = said.split(/[،,.!؛\n]+/).map(plain).filter(Boolean);
  const a = answerOf(head);
  if (a === "done" && head.includes("خلص") && rest.every((r) => GOT.test(r))) return "done";
  return a === "cant" && /قدر|لحق/.test(head) && !rest.length ? "cant" : null;
}

type Notify = (userId: string, title: string, body: string, typed: string[]) => Promise<void>;

export const WHICH_DONE_WORDS = "أي واحدة خلصت؟";
export const WHICH_CANT_WORDS = "أي واحدة ما قدرت عليها؟";

/**
 * «خلصت» with no «حصل؟» before it: the one part of today, or asked which. The reply to «أي واحدة» names one.
 * null = no open part, or not about one; the turn goes on.
 */
export async function partSaidAnswer(
  said: string, port: HappenedPort, lastSaid: () => Promise<{ text: string } | null>, notify: Notify, me: () => Promise<string>, nowMs: number,
): Promise<{ reply: string; closed: boolean; names: string[]; chat?: ChatPart } | null> {
  const clear = clearAnswerOf(said), name = plain(said);
  // Anything longer than a name is not an answer to «أي واحدة», so most turns read nothing here.
  if (!port.today || (!clear && (name.length < 3 || name.length > 80))) return null;
  const last = (await lastSaid())?.text.trim() ?? "";
  // A «حصل؟» that happenedAnswer did not match is about something else.
  if (/(?:حصل|صار)[؟?]$/.test(last)) return null;
  const asked = (line: string) => last.includes(line) || last.includes(inDialect(line, "SA"));
  const which = asked(WHICH_DONE_WORDS) ? "done" : asked(WHICH_CANT_WORDS) ? "cant" : null;
  if (!clear && !which) return null;
  const { parts, names } = await port.today(nowMs);
  const named_ = !clear ? parts.filter((p) => plain(p.label).includes(name) || name.includes(plain(p.label))) : parts;
  const answer = clear ?? which!;
  if (named_.length !== 1) {
    if (!clear || !parts.length) return null;
    const list = parts.map((p) => `«${p.label}»`).join(" أو ");
    return { reply: `${answer === "done" ? WHICH_DONE_WORDS : WHICH_CANT_WORDS} ${list}`, closed: false, names: [] };
  }
  const [p] = named_, other = p.from_user_id === p.to_user_id ? "" : names[p.from_user_id] ?? "";
  if (!await port.answer(p.id, answer)) return null;
  return answered(answer, p.from_user_id, other, p.what, notify, me);
}

/** The answer to «حصل؟», only when that line is Zad's last one. null = not about it, the turn goes on. */
export async function happenedAnswer(
  said: string, port: HappenedPort, lastSaid: () => Promise<{ text: string } | null>,
  notify: (userId: string, title: string, body: string, typed: string[]) => Promise<void>, me: () => Promise<string>, nowMs: number,
): Promise<{ reply: string; closed: boolean; names: string[]; chat?: ChatPart } | null> {
  if (!mayAnswerHappened(said)) return null;
  const last = (await lastSaid())?.text.trim() ?? "";
  if (!/(?:حصل|صار)[؟?]$/.test(last)) return null;
  const { parts, appts, asks = [], timeZone, names } = await port.mine(nowMs);
  const ends = (line: string) => last.endsWith(line) || last.endsWith(inDialect(line, "SA"));
  const o = overdue(parts, appts, nowMs, ANSWER_FOR).find((o) => ends(happenedText(o, timeZone)));
  const said_ = answerOf(said)!;
  const stillOpen = (asker: string, bare: string) => {
    const other = names[asker] ?? "";
    return { reply: STILL_OPEN_WORDS + (other ? fill(TELL_ASKER_WORDS, { asker: other, bare }) : ""), closed: false, names: [other] };
  };
  if (!o) {
    const chat = chatDue(asks, Object.values(names), nowMs, 48 * HOUR).find((c) => ends(happenedPartText(c.part)));
    if (!chat) return null;
    // «آه»: familyReport closes it, as if they had said it was done.
    // Nothing is stored for a chat part: only a «آه» closes it, and the other answers are met kindly.
    if (said_ === "done") return { reply: "", closed: true, names: [], chat };
    return said_ === "not_yet" ? stillOpen(chat.row.from_user_id, chat.part) : { reply: said_ === "cant" ? CANT_WORDS : PARTIAL_WORDS, closed: false, names: [] };
  }
  const asker = o.part.from_user_id, other = asker === o.part.to_user_id ? "" : names[asker] ?? "";
  if (!await port.answer(o.part.id, said_)) return null;
  if (said_ === "not_yet") return stillOpen(other ? asker : "", named(o).bare);
  return answered(said_, asker, other, named(o).what, notify, me);
}

/** After the write of done, cant or partial: the reply, and the asker hears a done. */
async function answered(said_: Answer, asker: string, other: string, what: string, notify: Notify, me: () => Promise<string>) {
  const words = { what, asker: other };
  if (said_ !== "done") return { reply: said_ === "cant" ? CANT_WORDS : PARTIAL_WORDS, closed: false, names: [] };
  if (other) {
    const who = await me();
    await notify(asker, fill(NEWS_TITLE, { who }), fill(NEWS_BODY, words), [who, words.what]);
  }
  return { reply: other ? fill(CLOSED_TOLD_WORDS, words) : CLOSED_WORDS, closed: true, names: [other] };
}

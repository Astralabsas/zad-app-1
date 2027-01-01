// The day changed after a family plan was agreed: Zad tells the one who asked, once, with one suggestion.
// Nothing goes to anybody else before their yes: the line is written as a chat turn, so «آه» and «اسأل نورة» are read against it.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { moneyIn } from "../_shared/arabicText.ts";
import { proactiveTurn } from "../_shared/conversationLog.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import { allowedNow, type FamPush } from "./familyAwareWiring.ts";
import { loadWeeklyLoad, sortByFairness } from "./familyDayFairness.ts";
import { freeFirst, loadOutcomes, type Topic } from "./familyDayOutcome.ts";
import type { Home } from "./familyDayNeeds.ts";
import { type AskRow, titleWords } from "./execAgentAsk.ts";
import { about, agree } from "./familyQuestion.ts";
import { medical, standing } from "./familyWork.ts";
import { type Answer, lastAnswers, taskState } from "./taskState.ts";

export interface AgreedTask { id: string; title: string; start: string; end: string; was?: string }
export interface Appt { id: string; title: string; kind: string | null; starts_at: string; status: string; user_id: string; for_person: string | null; expected_cost?: number | null }
export interface DayPart {
  id: string; from_user_id: string; to_user_id: string; status: string; done_at: string | null;
  payload: { day?: string; tasks?: AgreedTask[]; to_alias?: string } | null;
  /** What they said last to «حصل؟» (zad_errand_log). */
  said?: Answer | null;
  /** The name of the one who takes it. */
  alias?: string;
}
export interface Change { part: DayPart; task: AgreedTask; appt: Appt | null; kind: "moved" | "cancelled" | "clash" | "cant"; busy: boolean }

const HOUR = 3_600_000, SAME = 10 * 60_000;

/** Agreed, and nobody has said it was really done. */
const open = (p: DayPart) => (p.status === "accepted" || p.status === "done") && taskState(p) === "open";

const cantPart = (p: DayPart) => taskState(p) === "cant";

/** Has [who] something of their own over that hour? Only the fact: what it is never leaves. */
export const busyAt = (who: string, alias: string, sender: string, at: number, appts: readonly Appt[], not: readonly string[]) =>
  appts.some((a) => {
    const from = Date.parse(a.starts_at);
    return a.status === "upcoming" && !not.includes(a.id) && (a.user_id === who || (a.user_id === sender && !!alias && a.for_person?.trim() === alias)) &&
      from < at + HOUR && at < from + HOUR; // zad_appointments has no end: an hour, as protectedTimes counts it.
  });

/** [appointments] = the live rows of the agreed tasks and of who may be busy. A task with no row was deleted. */
export function changedParts(parts: readonly DayPart[], appointments: readonly Appt[], nowMs: number): Change[] {
  return parts.filter((p) => open(p) || cantPart(p)).flatMap((part) =>
    (part.payload?.tasks ?? []).flatMap((task): Change[] => {
      const agreed = Date.parse(task.start);
      if (!(agreed > nowMs) || isSurprise(task.title)) return [];
      const appt = appointments.find((a) => a.id === task.id) ?? null;
      // They could not take it: only that part is looked at again, as if its time were busy. The reason is never read.
      if (cantPart(part)) return appt?.status === "upcoming" && !isSurprise(appt.title) ? [{ part, task, appt, kind: "cant", busy: true }] : [];
      if (!appt || appt.status === "cancelled") return [{ part, task, appt, kind: "cancelled", busy: false }];
      if (appt.status !== "upcoming" || isSurprise(appt.title)) return [];
      const live = Date.parse(appt.starts_at);
      // The plan may have asked for another hour than the record still holds: that is not a change.
      const moved = Math.abs(live - agreed) >= SAME && !(task.was && Math.abs(live - Date.parse(task.was)) < SAME);
      const at = moved ? live : agreed;
      if (!(at > nowMs)) return [];
      const busy = busyAt(part.to_user_id, part.alias ?? "", part.from_user_id, at, appointments, part.payload!.tasks!.map((t) => t.id));
      return moved ? [{ part, task, appt, kind: "moved", busy }] : busy ? [{ part, task, appt, kind: "clash", busy }] : [];
    })
  );
}

// The offers are worded as readYesToTell and readYesToOffer read them, so «آه» sends without a model. Nobody is called free: some do not share their times.
export const CANCELLED_WORDS = "{what} اتلغى. تحب أبلّغ {name}: «{bare} اتلغى، فالمشوار مابقاش مطلوب»؟";
export const MOVED_WORDS = "{what} بقى {new} بدل {old}. تحب أبلّغ {name}: «{bare} بقى {new} بدل {old}»؟";
export const MOVED_BUSY_WORDS = "{what} بقى {new}، والوقت ده مش مناسب لـ{name}.";
export const CLASH_WORDS = "{what} {new}، والوقت ده مابقاش مناسب لـ{name}.";
export const CANT_WORDS = "{name} مش هيقدر ياخد {bare}.";
export const CANT_NOBODY_WORDS = " ومالقيتش حد تاني فاضي. تحب نشيله من الخطة؟";
export const ASK_OTHER_WORDS = " أسأل {other}: «تقدر تتولى {bare} {new}؟»؟";
export const NOBODY_WORDS = " ومالقيتش حد تاني فاضي. تحب نعمل إيه؟";
export const NOBODY_MEDICAL_WORDS = " ومالقيتش حد تاني فاضي، والميعاد ده مايتأجلش. مين تحب يروح؟";

export const MONEY_WORDS = "الخطة اللي اتفقنا عليها محتاجة {need}، والمتاح ليها {have}، يعني ناقص {gap}.";
export const MONEY_DEFER_WORDS = " نأجل {what} ولا نشوف حل تاني؟";
export const MONEY_MEDICAL_WORDS = " الميعاد ده مايتأجلش. تحب نوفّر المبلغ منين؟";

const medicalOf = (c: Change) => c.appt?.kind === "medical" || medical(c.task.title);

export function changeText(c: Change, other: string | null, timeZone: string): string {
  const title = (c.appt?.title ?? c.task.title).replace(/[«»]/g, "").trim(), secret = c.appt?.kind === "private";
  const day = (ms: number) => new Date(ms).toLocaleDateString("en-CA", { timeZone });
  const hour = (ms: number) => {
    const d = new Date(ms), local = Math.floor(ms / 60_000) + tzOffsetMin(d, timeZone);
    const named = day(ms) === day(Date.parse(c.task.start)) ? "" : `يوم ${d.toLocaleDateString("ar-EG", { timeZone, weekday: "long" })} `;
    return `${named}الساعة ${clock(local)}`;
  };
  const old = Date.parse(c.task.start), at = c.kind === "moved" ? Date.parse(c.appt!.starts_at) : old;
  const words = c.kind === "cant" ? CANT_WORDS : c.kind === "cancelled" ? CANCELLED_WORDS : c.kind === "clash" ? CLASH_WORDS : c.busy ? MOVED_BUSY_WORDS : MOVED_WORDS;
  const tail = !c.busy ? "" : other ? ASK_OTHER_WORDS : c.kind === "cant" && !medicalOf(c) ? CANT_NOBODY_WORDS : medicalOf(c) ? NOBODY_MEDICAL_WORDS : NOBODY_WORDS;
  const fill: Record<string, string> = {
    what: secret ? "الميعاد" : `ميعاد «${title}»`,
    bare: secret ? "الميعاد" : `ميعاد ${title}`,
    name: c.part.alias || "فرد من البيت", other: other ?? "", new: hour(at), old: hour(old),
  };
  return (words + tail).replace(/\{(\w+)\}/g, (_, k) => fill[k]);
}

export interface DayChangeDeps {
  push: FamPush;
  /** The line in the account's own dialect. */
  word: (userId: string, text: string, names: string[]) => Promise<string>;
  nowMs?: number;
}

/**
 * A question about an appointment that they said yes to in the chat is agreed too: it stands as a day part until they take the yes
 * back or say it is done. One of each person and appointment, and the plan's own part goes first.
 */
export function agreedParts(rows: ReadonlyArray<DayPart & { handoff_kind?: string }>): DayPart[] {
  const plan = rows.filter((r) => r.handoff_kind !== "agent_ask"), asks = rows.filter((r) => r.handoff_kind === "agent_ask");
  const seen = new Set<string>();
  const out: DayPart[] = [];
  for (const r of [...plan, ...asks]) {
    const tasks = Array.isArray(r.payload?.tasks) ? r.payload.tasks : [];
    if (!tasks.length) continue;
    const isAsk = r.handoff_kind === "agent_ask";
    if (isAsk ? !(r.status === "done" && (r.payload as AskRow["payload"]).free === true) : !(r.status === "accepted" || r.status === "done")) continue;
    const fresh = tasks.filter((t) => !seen.has(`${r.from_user_id}:${r.to_user_id}:${t.id}`));
    fresh.forEach((t) => seen.add(`${r.from_user_id}:${r.to_user_id}:${t.id}`));
    if (!fresh.length) continue;
    if (!isAsk) {
      if (open(r)) out.push({ ...r, payload: { ...r.payload, tasks: fresh } });
      continue;
    }
    const { items } = standing(r as unknown as AskRow);
    const yes = fresh.filter((t) => {
      const ws = titleWords(t.title ?? "");
      const hit = items.filter((i) => ws.length > 0 && ws.every((w) => about(i.part).some((x) => agree(w, x))));
      return hit.length > 0 && hit.every((i) => i.state === "yes" && !i.own);
    });
    if (yes.length) out.push({ ...r, status: "accepted", done_at: null, payload: { ...r.payload, tasks: yes } });
  }
  return out;
}

const COLS = "id,title,kind,starts_at,status,user_id,for_person,expected_cost";
const rows = <T>(r: { data: unknown; error: unknown }): T[] => {
  if (r.error) throw new Error((r.error as { message?: string }).message ?? "read failed");
  return (r.data ?? []) as T[];
};

/** After a refresh of the home's state. One read of the day parts of these homes; with none, nothing else is read. */
export async function runDayChange(sb: SupabaseClient, userIds: readonly string[], deps: DayChangeDeps): Promise<number> {
  const nowMs = deps.nowMs ?? Date.now();
  let sent = 0;
  if (!userIds.length) return sent;
  try {
    const ids = userIds.join(",");
    const all = rows<DayPart & { handoff_kind?: string }>(
      await sb.from("zad_agent_handoffs").select("id,from_user_id,to_user_id,status,done_at,payload,handoff_kind").in("handoff_kind", ["errand", "agent_ask"])
        .in("status", ["accepted", "done", "declined"]).or(`from_user_id.in.(${ids}),to_user_id.in.(${ids})`)
        .gte("payload->>day", new Date(nowMs - 24 * HOUR).toISOString().slice(0, 10)).order("created_at", { ascending: false }).limit(100),
    );
    const parts = agreedParts(all);
    if (parts.length) {
      const said = await lastAnswers(sb, parts.map((p) => p.id));
      for (const p of parts) p.said = said.get(p.id);
    }
    parts.push(...await cantParts(sb, all, parts));
    if (!parts.length) return sent;
    const agreed = rows<Appt>(await sb.from("zad_appointments").select(COLS).in("id", [...new Set(parts.flatMap((p) => p.payload!.tasks!.map((t) => t.id)))]));
    for (const sender of new Set(parts.map((p) => p.from_user_id))) {
      try {
        sent += await tellSender(sb, sender, parts.filter((p) => p.from_user_id === sender), agreed, deps, nowMs);
      } catch (e) {
        console.error("[day_change] family failed:", (e as Error).message);
      }
    }
  } catch (e) {
    console.error("[day_change] failed:", (e as Error).message);
  }
  return sent;
}

async function tellSender(
  sb: SupabaseClient, sender: string, parts: DayPart[], agreed: Appt[], deps: DayChangeDeps, nowMs: number,
): Promise<number> {
  const scope = await loadFamilyScope(sb, sender);
  if (scope.degraded || scope.members.find((m) => m.id === sender)?.minor) return 0;
  const adults = scope.members.filter((m) => !m.minor);
  const named = parts.map((p) => ({ ...p, alias: adults.find((m) => m.id === p.to_user_id)?.alias ?? "" })).filter((p) => p.alias);
  const theirs = rows<Appt>(
    await sb.from("zad_appointments").select(COLS).in("user_id", adults.filter((m) => m.id === sender || scope.can(m.id, "schedule")).map((m) => m.id))
      .eq("status", "upcoming").gte("starts_at", new Date(nowMs - HOUR).toISOString()).limit(200),
  );
  // What somebody already agreed to take keeps them busy too.
  const taken = named.flatMap((p) => agreed.filter((a) => p.payload!.tasks!.some((t) => t.id === a.id)).map((a) => ({ ...a, user_id: p.to_user_id, for_person: null })));
  // The agreed rows go first: changedParts finds a task by its id.
  const appts = [...agreed, ...theirs, ...taken];
  const changes = changedParts(named, appts, nowMs);
  const keyed = changes.map((c) => ({
    c, key: `aware:day:${c.part.to_user_id}:${c.task.id}:${c.kind === "cancelled" || c.kind === "cant" ? c.kind : `${Date.parse(c.appt!.starts_at)}${c.busy ? ":busy" : ""}`}`,
  }));
  const told = keyed.length ? await toldOf(sb, sender, keyed.map((k) => k.key)) : new Set<string>();
  const next = keyed.find((k) => !told.has(k.key));
  if (!next) return tellShort(sb, sender, named, agreed, adults.map((m) => m.alias), deps, nowMs);
  if (!(await allowedNow(sb, sender, new Date(nowMs)))) return 0;
  const { c, key } = next;
  let other: string | null = null;
  if (c.busy) {
    const topic: Topic = medicalOf(c) ? "medicine" : "errand", at = Date.parse(c.kind === "moved" ? c.appt!.starts_at : c.task.start);
    const home = { members: adults.map((m) => ({ userId: m.id })) } as Home;
    const [outcomes, load] = await Promise.all([loadOutcomes(sb, home, scope.familyId ?? "", nowMs), loadWeeklyLoad(sb, home, scope.familyId ?? "", nowMs)]);
    const asked = sortByFairness(adults.filter((m) => m.id !== c.part.to_user_id && m.alias).map((m) => ({ userId: m.id, alias: m.alias, minor: false })), load, outcomes, topic);
    // freeAdult only needs numbers that compare: here they are moments, so another day works too.
    const busy = Object.fromEntries(asked.map((a) => [a.userId, busyAt(a.userId, a.alias, sender, at, appts, [c.task.id]) ? [{ startMin: at, endMin: at + HOUR }] : []]));
    other = freeFirst({ startMin: at, endMin: at + HOUR }, sender, asked, busy, outcomes, topic)?.alias ?? null;
  }
  return say(sb, sender, key, changeText(c, other, await zoneOf(sb, sender)), adults.map((m) => m.alias), deps);
}

const toldOf = async (sb: SupabaseClient, sender: string, keys: string[]) =>
  new Set(rows<{ channel: string }>(await sb.from("zad_attention_sends").select("channel").eq("user_id", sender).in("channel", keys)).map((r) => r.channel));

// shortcut: an account with no timezone is read as Cairo, as runFamilyAware does.
const zoneOf = async (sb: SupabaseClient, sender: string) =>
  rows<{ timezone: string | null }>(await sb.from("zad_users").select("timezone").eq("id", sender))[0]?.timezone || "Africa/Cairo";

async function say(sb: SupabaseClient, sender: string, key: string, line: string, names: string[], deps: DayChangeDeps): Promise<number> {
  const text = await deps.word(sender, line, names);
  // Over today's cap: said on a later run. A phone that cannot be reached still finds it in the chat.
  if ((await deps.push(sender, "زاد", text)) === "capped") return 0;
  await sb.from("zad_chat_turns").insert({ user_id: sender, role: "assistant", text: proactiveTurn("", text) });
  await sb.from("zad_attention_sends").insert({ user_id: sender, channel: key, critical: true });
  return 1;
}

/** Nothing else changed: does the money still cover the fees of what was agreed? */
async function tellShort(
  sb: SupabaseClient, sender: string, parts: DayPart[], agreed: Appt[], names: string[], deps: DayChangeDeps, nowMs: number,
): Promise<number> {
  const due = new Map(parts.filter(open).flatMap((p) =>
    p.payload!.tasks!.flatMap((task) => {
      const appt = agreed.find((a) => a.id === task.id);
      return appt?.status === "upcoming" && Number(appt.expected_cost) > 0 && Date.parse(task.start) > nowMs
        ? [[task.id, { task, appt, day: task.start.slice(0, 10) }] as const]
        : [];
    })
  ));
  if (!due.size) return 0;
  const days = [...new Set([...due.values()].map((d) => d.day))].sort();
  const key = `aware:money:${sender}:${days.join(",")}:${[...due.keys()].sort().join(",")}`;
  if ((await toldOf(sb, sender, [key])).has(key) || !(await allowedNow(sb, sender, new Date(nowMs)))) return 0;
  const state = await sb.rpc("zad_budget_state", { p_user: sender, p_tz: await zoneOf(sb, sender) });
  const budget = state.error ? null : state.data as {
    available?: number | null; currency?: string | null; committed_items?: Array<{ appointment_id?: string; amount?: number }>;
  } | null;
  if (budget?.available == null || !(budget.available < 0)) return 0;
  // `available` already has these fees taken out, so what is there for the plan is them given back (as familyDayTool does).
  const items = (budget.committed_items ?? []).flatMap((i) => {
    const d = due.get(i.appointment_id ?? "");
    return d && Number(i.amount) > 0 ? [{ ...d, amount: Number(i.amount) }] : [];
  });
  const need = items.reduce((n, i) => n + i.amount, 0);
  if (!need) return 0;
  const have = Math.max(0, budget.available + need), money = moneyIn(budget.currency);
  const late = items.filter((i) => i.appt.kind !== "medical" && !medical(i.task.title) && !medical(i.appt.title)).sort((a, b) => b.amount - a.amount)[0];
  const secret = late && (late.appt.kind === "private" || isSurprise(late.task.title) || isSurprise(late.appt.title));
  const fill: Record<string, string> = {
    need: money(need), have: money(have), gap: money(need - have),
    what: !late || secret ? "الميعاد" : `«${late.appt.title.replace(/[«»]/g, "").trim()}»`,
  };
  const line = (MONEY_WORDS + (late ? MONEY_DEFER_WORDS : MONEY_MEDICAL_WORDS)).replace(/\{(\w+)\}/g, (_, k) => fill[k]);
  return say(sb, sender, key, line, names, deps);
}

/** Plan parts that were agreed and then could not be taken (agreed -> declined in the log), unless the task is already with somebody else. */
async function cantParts(sb: SupabaseClient, all: readonly (DayPart & { handoff_kind?: string })[], agreed: readonly DayPart[]): Promise<DayPart[]> {
  const mine = all.filter((p) => p.status === "declined" && p.handoff_kind === "errand" && Array.isArray(p.payload?.tasks) && p.payload.tasks.length);
  if (!mine.length) return [];
  const was = new Set(rows<{ handoff_id: string }>(
    await sb.from("zad_errand_log").select("handoff_id").in("handoff_id", mine.map((p) => p.id)).eq("to_status", "declined").in("from_status", ["done", "accepted"]),
  ).map((r) => r.handoff_id));
  const taken = new Set(agreed.flatMap((p) => p.payload?.tasks?.map((t) => t.id) ?? []));
  return mine.filter((p) => was.has(p.id)).map((p) => ({ ...p, payload: { ...p.payload, tasks: p.payload!.tasks!.filter((t) => !taken.has(t.id)) } })).filter((p) => p.payload.tasks.length);
}

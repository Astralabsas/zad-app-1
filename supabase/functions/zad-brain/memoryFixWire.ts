// memoryFixWire.ts — wires the pure cores (memoryCorrection, agentAskPick, askPendingLine, shareSuggest)
// into the chat turn using the existing tools only. No new tables.
import { approvalNudge } from "../_shared/approvalNudge.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { parseMemoryCorrection } from "../_shared/memoryCorrection.ts";
import { type OpenAsk, pickAgentAsk } from "../_shared/agentAskPick.ts";
import { askAnsweredLines, askPendingLines } from "../_shared/askPendingLine.ts";
import { type PersonalFact, shareOfferLine, shareSuggestions } from "../_shared/shareSuggest.ts";
import { askTtlMs } from "./execAgentAsk.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

const norm = (s: string) => s.replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").toLowerCase();

type OwnNote = { id?: string; note?: string; shared_by?: string };

/** Reply text if the message was a memory fix we ran; null = fall through to the model untouched. */
export async function applyMemoryFix(
  text: string,
  memory: readonly OwnNote[],
  run: (tool: string, input: Record<string, unknown>) => Promise<{ wrote: boolean; result: string }>,
): Promise<string | null> {
  const fix = parseMemoryCorrection(text);
  if (!fix) return null;
  const about = norm(fix.about);
  if (about.length < 3) return null;
  // shared_by = another member's note: never ours to touch.
  const hits = memory.filter((m) => m.id && !m.shared_by && norm(m.note ?? "").includes(about));
  if (hits.length !== 1) return null; // none or ambiguous: the model asks
  const id = hits[0].id!;
  const r = fix.action === "forget" ? await run("delete_memory", { memory_id: id })
    : fix.action === "share" ? await run("share_memory_with_family", { memory_id: id, share: true })
    : fix.action === "private" ? await run("share_memory_with_family", { memory_id: id, share: false })
    : await run("remember", { note: fix.now, replaces_note_id: id, confidence: 0.9 });
  return r.wrote ? r.result : null;
}

/** answer_member_agent without handoff_id: pick among this user's delivered asks. */
export async function fillAskId(
  sb: SupabaseClient, userId: string, input: Record<string, unknown>, text: string,
): Promise<{ input: Record<string, unknown> } | { ask: string }> {
  if (typeof input?.handoff_id === "string" && input.handoff_id.trim()) return { input };
  const { data } = await sb.from("zad_agent_handoffs").select("id,from_user_id,created_at,payload")
    .eq("to_user_id", userId).eq("handoff_kind", "agent_ask").eq("status", "delivered").order("created_at", { ascending: false }).limit(10);
  const rows = (data ?? []) as Array<{ id: string; from_user_id: string; created_at: string; payload: { question?: string; from_alias?: string } }>;
  const ids = [...new Set(rows.map((r) => r.from_user_id))];
  const { data: mem } = ids.length ? await sb.from("family_members").select("user_id,alias").in("user_id", ids) : { data: [] };
  const alias = new Map(((mem ?? []) as Array<{ user_id: string; alias: string | null }>).map((m) => [m.user_id, m.alias ?? ""]));
  const open: OpenAsk[] = rows.map((r) => ({ id: r.id, fromAlias: alias.get(r.from_user_id) ?? "", question: r.payload?.question ?? "", created_at: r.created_at }));
  const id = pickAgentAsk(open, text);
  return id ? { input: { ...input, handoff_id: id } } : { ask: "مرفوض: مش عارف تقصد سؤال مين — اسأل العميل يقصد سؤال أنهي فرد." };
}

/** A bare «أيوه» names no tool: while something waits for this person, its answer tool is offered on any message. */
export function openAskTools(snap: unknown): string[] {
  const family = (snap as { family?: { agent_asks?: unknown[]; requests?: unknown[] } | null } | null)?.family;
  return [
    ...(family?.agent_asks?.length ? ["answer_member_agent"] : []),
    ...(family?.requests?.length ? ["answer_member_request"] : []),
  ];
}

const ANSWERS_THEM = /(?:^|\s)[وف]?(?:رد|قول|بلغ|عرف|هقدر|اقدر|مقدرش)|ارد عل|بيسال|بتسال|سال عن|سالت|طلب منك/;

/**
 * A short «أيوه» answers what Zad asked last. When that was something else (another loaf?), it is no yes to what a relative asked,
 * and a relative is never told anything on it.
 */
export function yesToSomethingElse(said: string | undefined, asked: string | undefined, snap: unknown): boolean {
  const reply = norm(said ?? "").trim(), last = norm(asked ?? "");
  if (reply.split(/\s+/).length > 4 || !/[؟?]/.test(last) || ANSWERS_THEM.test(reply) || ANSWERS_THEM.test(last)) return false;
  const family = (snap as { family?: Record<"agent_asks" | "requests", Array<{ from?: string; question?: string; text?: string }> | undefined> } | null)?.family;
  return ![...(family?.agent_asks ?? []), ...(family?.requests ?? [])]
    .some((w) => [w.from, w.question, w.text].some((t) => t && last.includes(norm(t).slice(0, 60))));
}

/** An ask still open (askTtlMs) or a family request is waiting for this person, so «تمام» is an answer, not a sign-off. */
export async function waitsOnMe(sb: SupabaseClient, userId: string, nowMs = Date.now()): Promise<boolean> {
  const { data } = await sb.from("zad_agent_handoffs").select("handoff_kind,created_at,payload")
    .eq("to_user_id", userId).eq("status", "delivered").in("handoff_kind", ["agent_ask", "errand"]).order("created_at", { ascending: false }).limit(10);
  return ((data ?? []) as Array<{ handoff_kind: string; created_at: string; payload?: { free?: boolean } }>)
    .some((r) => r.handoff_kind === "errand" || nowMs - Date.parse(r.created_at) <= askTtlMs(r.payload));
}

/** One line per day plan this user sent whose day has not passed: who accepted, who refused, who has not answered. */
async function planAnswerLines(sb: SupabaseClient, userId: string, names: Map<string, string>, nowMs: number): Promise<string[]> {
  const { data } = await sb.from("zad_agent_handoffs").select("to_user_id,status,done_at,payload")
    .eq("from_user_id", userId).eq("handoff_kind", "errand").order("created_at", { ascending: false }).limit(40);
  const parts = ((data ?? []) as Array<{ to_user_id: string; status: string; done_at?: string | null; payload?: { plan_key?: string; day?: string } }>)
    .filter((r) => r.payload?.plan_key && r.payload.day);
  if (!parts.length) return [];
  const { data: user } = await sb.from("zad_users").select("timezone").eq("id", userId).maybeSingle();
  const zone = (user as { timezone?: string | null } | null)?.timezone || "Africa/Cairo";
  const today = new Intl.DateTimeFormat("en-CA", { timeZone: zone }).format(nowMs);
  const days = new Map<string, Map<string, string>>(); // day -> person -> newest status
  for (const r of parts) {
    const day = r.payload!.day!;
    if (day < today) continue;
    const people = days.get(day) ?? new Map<string, string>();
    if (!people.has(r.to_user_id)) people.set(r.to_user_id, r.status === "done" && !r.done_at ? "accepted" : r.status);
    days.set(day, people);
  }
  return [...days].sort(([a], [b]) => a < b ? -1 : 1).map(([day, people]) => {
    const who = (...statuses: string[]) =>
      [...people].filter(([, s]) => statuses.includes(s)).map(([id]) => names.get(id) ?? "فرد من العيلة").join("، ");
    const groups = [["خلّص وأكّد", who("done")], ["وافق ومستنيين تأكيده", who("accepted")], ["اعتذر", who("declined")], ["لسه ماردّش", who("pending", "delivered", "expired")]];
    return `خطة يوم ${day}: ${groups.filter(([, n]) => n).map(([label, n]) => `${label}: ${n}`).join(" | ")}`;
  });
}

/** Snapshot lines for the family block: asks the user sent and still waits on, plus at most one share offer. */
export async function familyHintLines(
  sb: SupabaseClient, userId: string, names: Map<string, string>, canShare: boolean, nowMs = Date.now(),
): Promise<{ asks_waiting?: string[]; asks_answered?: string[]; plan_answers?: string[]; share_offer?: string; approvals_waiting?: string }> {
  const out: { asks_waiting?: string[]; asks_answered?: string[]; plan_answers?: string[]; share_offer?: string; approvals_waiting?: string } = {};
  const { data: sent } = await sb.from("zad_agent_handoffs").select("to_user_id,created_at,status,payload")
    .eq("from_user_id", userId).eq("handoff_kind", "agent_ask").in("status", ["pending", "delivered"]).order("created_at", { ascending: false }).limit(10);
  const asks = ((sent ?? []) as Array<{ to_user_id: string; created_at: string; status: string; payload: { question?: string; free?: boolean } }>)
    .map((r) => ({ free: r.payload?.free, toAlias: names.get(r.to_user_id) ?? "فرد من العيلة", question: r.payload?.question ?? "", created_at: r.created_at, status: r.status }));
  const lines = askPendingLines(asks, nowMs);
  if (lines.length) out.asks_waiting = lines;
  // shortcut: the newest 10 by created_at hold every answer of the last 24 h unless one person sends 10+ asks a day.
  const { data: back } = await sb.from("zad_agent_handoffs").select("to_user_id,created_at,done_at,status,payload")
    .eq("from_user_id", userId).eq("handoff_kind", "agent_ask").in("status", ["done", "declined"])
    .order("created_at", { ascending: false }).limit(10);
  const answered = askAnsweredLines(
    ((back ?? []) as Array<{ to_user_id: string; created_at: string; done_at: string | null; status: string; payload: { question?: string; answer?: string; free?: boolean } }>)
      .map((r) => ({ free: r.payload?.free, toAlias: names.get(r.to_user_id) ?? "فرد من العيلة", question: r.payload?.question ?? "", answer: r.payload?.answer, created_at: r.created_at, done_at: r.done_at, status: r.status })),
    nowMs,
  );
  if (answered.length) out.asks_answered = answered;
  const plans = await planAnswerLines(sb, userId, names, nowMs);
  if (plans.length) out.plan_answers = plans;
  try { // errands awaiting the house-money holder's OK; any error means no line
    const { data: resp } = await sb.from("zad_family_responsibilities").select("family_id,ends_at")
      .eq("user_id", userId).eq("domain", "house_money").is("revoked_at", null).limit(5);
    const fam = ((resp ?? []) as Array<{ family_id: string; ends_at: string | null }>).find((r) => !r.ends_at || Date.parse(r.ends_at) > nowMs)?.family_id;
    if (fam) {
      const { data: aw } = await sb.from("zad_agent_handoffs").select("id,from_user_id,created_at,payload")
        .eq("family_id", fam).eq("status", "awaiting_approval").order("created_at").limit(10);
      const line = approvalNudge(((aw ?? []) as Array<{ id: string; from_user_id: string; created_at: string; payload: { message?: string } }>)
        .map((r) => ({ id: r.id, what: r.payload?.message ?? "مشوار", fromAlias: names.get(r.from_user_id) ?? "فرد من العيلة", created_at: r.created_at })), nowMs, 0);
      if (line) out.approvals_waiting = line;
    }
  } catch { /* no line */ }
  if (canShare) {
    const { data: mem } = await sb.from("zad_memory").select("id,note,evidence_count,last_seen,family_id")
      .eq("user_id", userId).is("superseded_by", null).limit(60);
    const facts: PersonalFact[] = ((mem ?? []) as Array<{ id: string; note: string | null; evidence_count: number | null; last_seen: string | null; family_id: string | null }>)
      .map((m) => ({ id: m.id, note: m.note ?? "", evidence_count: m.evidence_count ?? 0, last_seen: m.last_seen ?? "", shared: !!m.family_id }));
    const [pick] = shareSuggestions(facts, (n) => sensitiveTopic(n) != null, nowMs, 1);
    if (pick) out.share_offer = shareOfferLine(pick);
  }
  return out;
}

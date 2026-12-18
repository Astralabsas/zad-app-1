// 4.23: «يسأل لما يشك» (ZAD_ASK_UNSURE === "1", مقفول افتراضياً).
// يكتشف الفروقات غير المفسّرة (فرق رصيد مش متسجّل، قفزة مفاجئة في فئة صرف، أو روتين معتاد اتأخر)
// ويصيغ **سؤال توضيحي واحد فقط**، مع منع تكرار نفس الموضوع لمدة ٧ أيام، وحفظ الإجابة المؤكَّدة في الذاكرة
// عشان مايتسألش عنه تاني أبداً.
import type { Candidate } from "../_shared/awarePick.ts";
import { doubtAsk, type Oddity } from "../_shared/doubtAsk.ts";
import { unexplainedGap } from "../_shared/unexplainedGap.ts";
import { guardGlucose } from "../_shared/or/glucoseGuard.ts";
import { guardHealthInference } from "../_shared/or/healthInferenceGuard.ts";
import { itemKey } from "./shared.ts";

export const ASK_UNSURE_FLAG = "ZAD_ASK_UNSURE";
export const ASK_UNSURE_DEDUPE_DAYS = 7;
export const ASK_UNSURE_MEMORY_SCOPE = "unsure_resolved";

const DAY_MS = 86_400_000;
const nf = (n: number) => String(Math.round(n)).replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);

export const askUnsureEnabled = (
  get: (k: string) => string | undefined = (k) => Deno.env.get(k),
): boolean => get(ASK_UNSURE_FLAG) === "1";

export type UnsureKind = "balance_drift" | "spending_spike" | "missing_routine" | "low_confidence";

export interface BalanceDriftInput {
  balanceBefore: number;
  balanceNow: number;
  txns: ReadonlyArray<{ amount: number; at: string }>;
  since: string;
  tolerance?: number;
}

export interface SpendTxnInput {
  amount: number | null;
  is_expense: boolean | null;
  created_at: string;
  category: string | null;
  counts_toward_budget?: boolean | null;
  transfer_to?: string | null;
}

export interface RoutineSignalInput {
  key: string;
  label: string;
  kind: "medicine" | "bill" | "routine";
  expectedEveryDays: number;
  daysSinceLast: number;
  avgAmount?: number;
}

export interface LowConfidenceDelegation {
  topicKey: string;
  kind?: UnsureKind;
  label: string;
  confidence: number;
  questionHint?: string;
  priority?: number;
  reasons?: string[];
  options?: string[];
}

export interface UnsureCandidate {
  topicKey: string;
  kind: UnsureKind;
  label: string;
  question: string;
  options: string[];
  score: number;
  confidence: number;
  reasons: string[];
}

export interface UnsureQuestion {
  topicKey: string;
  channelKey: string;
  kind: UnsureKind;
  question: string;
  options: string[];
  confidence: number;
  reasons: string[];
}

export interface RecentAskRow {
  channel: string;
  sent_at: string;
}

export interface MemoryNoteRow {
  scope?: string | null;
  note?: string | null;
}

export function normalizeTopicSlug(raw: string): string {
  const clean = itemKey(String(raw ?? ""))
    .replace(/[^a-z0-9\u0600-\u06ff]+/giu, "_")
    .replace(/^_+|_+$/g, "");
  return (clean || "topic").slice(0, 36);
}

export function topicMemoryTag(topicKey: string): string {
  return `[topic:${topicKey.trim()}]`;
}

export function formatUnsureMemoryNote(topicKey: string, answer: string): string {
  const tag = topicMemoryTag(topicKey);
  const cleanAnswer = String(answer ?? "").replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim();
  const maxBody = Math.max(10, 200 - tag.length - 1);
  return `${tag} ${cleanAnswer.slice(0, maxBody)}`.trim();
}

const TOPIC_TAG_RE = /\[topic:([^\]]+)\]/g;

/** المواضيع اللي العميل أكّد إجابتها واتحفظت في الذاكرة — مابتتسألش تاني. */
export function extractResolvedTopics(memories: readonly MemoryNoteRow[] | null | undefined): Set<string> {
  const resolved = new Set<string>();
  for (const m of memories ?? []) {
    const note = String(m?.note ?? "");
    for (const hit of note.matchAll(TOPIC_TAG_RE)) {
      const k = hit[1].trim();
      if (k) resolved.add(k);
    }
  }
  return resolved;
}

/** المواضيع اللي اتسألت في آخر [dedupeDays] أيام من zad_attention_sends. */
export function extractRecentlyAskedTopics(
  sends: readonly RecentAskRow[] | null | undefined,
  nowMs: number,
  dedupeDays = ASK_UNSURE_DEDUPE_DAYS,
): Set<string> {
  const asked = new Set<string>();
  const cutoff = nowMs - dedupeDays * DAY_MS;
  for (const s of sends ?? []) {
    const t = Date.parse(String(s?.sent_at ?? ""));
    if (!Number.isFinite(t) || t < cutoff) continue;
    const ch = String(s?.channel ?? "");
    let raw = "";
    if (ch.startsWith("aware:unsure:")) raw = ch.slice("aware:unsure:".length);
    else if (ch.startsWith("unsure:")) raw = ch.slice("unsure:".length);
    if (!raw) continue;
    // دعم صيغ قديمة أو مؤرّخة لو فيه لاحقة تاريخ YYYY-MM-DD
    const stripped = raw.replace(/:\d{4}-\d{2}-\d{2}$/, "");
    asked.add(stripped);
  }
  return asked;
}

/** كشف فرق رصيد غير مفسّر عبر unexplainedGap. */
export function detectBalanceDrift(input: BalanceDriftInput | null | undefined): UnsureCandidate | null {
  if (!input) return null;
  if (!Number.isFinite(input.balanceBefore) || !Number.isFinite(input.balanceNow)) return null;
  const gap = unexplainedGap(
    input.balanceBefore,
    input.balanceNow,
    [...input.txns],
    input.since,
    input.tolerance ?? 5,
  );
  if (gap.direction === "none" || !gap.question) return null;
  const base = Math.max(100, Math.abs(input.balanceBefore), Math.abs(input.balanceNow));
  const ratio = Math.abs(gap.gap) / base;
  const score = Math.min(1, 0.55 + Math.min(0.4, ratio));
  return {
    topicKey: `balance_drift:${gap.direction}`,
    kind: "balance_drift",
    label: "الرصيد",
    question: gap.question,
    options: ["سجّل الفرق", "ده تحويل/مبلغ قديم", "متسألنيش تاني"],
    score,
    confidence: 0.72,
    reasons: ["فرق غير مفسّر في الرصيد مقارنة بالمعاملات"],
  };
}

/** كشف قفزة صرف مفاجئة مقارنة بمتوسط آخر ٤ أسابيع (الصعود بس، النزول لأ). */
export function detectSpendingSpikes(
  txns: readonly SpendTxnInput[] | null | undefined,
  now: Date,
): UnsureCandidate[] {
  const list = txns ?? [];
  const t = now.getTime();
  const w = 7 * DAY_MS;
  const cur: Record<string, number> = {};
  const prev: Record<string, number> = {};
  for (const x of list) {
    const c = (x.category ?? "").trim();
    const age = t - Date.parse(x.created_at);
    const a = Number(x.amount);
    if (!x.is_expense || x.counts_toward_budget === false || x.transfer_to || !c || !(a > 0) || age < 0 || age >= 5 * w) {
      continue;
    }
    const m = age < w ? cur : prev;
    m[c] = (m[c] ?? 0) + a;
  }

  const odds: Oddity[] = [];
  for (const c of Object.keys(cur)) {
    const expected = (prev[c] ?? 0) / 4;
    const actual = cur[c] ?? 0;
    if (expected > 0 && actual > expected && actual - expected >= 20) {
      odds.push({
        key: `spending_spike:${normalizeTopicSlug(c)}`,
        kind: "money",
        label: c,
        expected,
        actual,
      });
    }
  }

  const out: UnsureCandidate[] = [];
  for (const o of odds) {
    const ask = doubtAsk([o], []);
    if (!ask) continue;
    const gapRatio = (o.actual - o.expected) / o.expected;
    out.push({
      topicKey: o.key,
      kind: "spending_spike",
      label: o.label,
      question: ask.question,
      options: ask.options,
      score: Math.min(1, 0.5 + Math.min(0.45, gapRatio * 0.3)),
      confidence: 0.7,
      reasons: [`صرف «${o.label}» أعلى من المعتاد`],
    });
  }
  return out;
}

/** كشف روتين معتاد متأخر عن ميعاده من غير صيغة اتهام. */
export function detectMissingRoutines(
  routines: readonly RoutineSignalInput[] | null | undefined,
): UnsureCandidate[] {
  const out: UnsureCandidate[] = [];
  for (const r of routines ?? []) {
    const label = String(r.label ?? "").trim();
    if (!label || !(r.expectedEveryDays >= 1) || !(r.daysSinceLast > 0)) continue;
    const threshold = Math.max(r.expectedEveryDays * 1.5, r.expectedEveryDays + 2);
    if (r.daysSinceLast < threshold) continue;
    const overdueRatio = (r.daysSinceLast - r.expectedEveryDays) / r.expectedEveryDays;
    const topicKey = `missing_routine:${normalizeTopicSlug(r.key || label)}`;
    const question = r.kind === "bill"
      ? `فاتورة «${label}» مااتسجلتش بقالها ${nf(r.daysSinceLast)} يوم — اتدفعت بطريقة تانية ولا لسه؟`
      : `لاحظت إن «${label}» مااتسجلش بقاله ${nf(r.daysSinceLast)} يوم — اتوقف ولا لسه ماشي؟`;
    out.push({
      topicKey,
      kind: "missing_routine",
      label,
      question,
      options: ["لسه ماشي", "اتوقف / اتغيّر", "متسألنيش تاني"],
      score: Math.min(1, 0.48 + Math.min(0.42, overdueRatio * 0.25)),
      confidence: 0.65,
      reasons: [`تأخر عن المعتاد (${nf(r.expectedEveryDays)} يوم)`],
    });
  }
  return out;
}

/** تحويل نتائج ضعيفة الثقة من المتنبئ الأسبوعي (4.28) إلى مرشحي سؤال توضيحي. */
export function fromLowConfidenceFindings(
  findings: readonly LowConfidenceDelegation[] | null | undefined,
): UnsureCandidate[] {
  const out: UnsureCandidate[] = [];
  for (const f of findings ?? []) {
    const label = String(f.label ?? "").trim();
    const topicKey = String(f.topicKey ?? "").trim();
    if (!label || !topicKey) continue;
    const question = (f.questionHint ?? "").trim() ||
      `لاحظت تغيير في «${label}» ومش متأكد إذا كان ده وضع جديد ولا مرة واحدة؟`;
    const basePriority = typeof f.priority === "number" && Number.isFinite(f.priority) ? f.priority : 0.52;
    out.push({
      topicKey,
      kind: f.kind ?? "low_confidence",
      label,
      question: /[؟?]$/.test(question) ? question : `${question}؟`,
      options: f.options?.length ? f.options : ["وضع جديد", "مرة واحدة", "متسألنيش تاني"],
      score: Math.min(1, Math.max(0.1, basePriority)),
      confidence: Number.isFinite(f.confidence) ? f.confidence : 0.5,
      reasons: f.reasons?.length ? f.reasons : ["ثقة التوقع مش كفاية — نسأل بدل ما نخمّن"],
    });
  }
  return out;
}

function safeQuestionText(raw: string): string {
  const h = guardHealthInference(raw).text;
  return guardGlucose(h, raw).text;
}

/**
 * صياغة سؤال توضيحي واحد فقط من أعلى فرق غير مفسّر، مع احترام:
 * - منع التكرار ٧ أيام لكل موضوع
 * - عدم إعادة سؤال أي موضوع إجابته متسجّلة في الذاكرة
 * - تخطّي المواضيع المكتومة
 */
export function formulateSingleClarifyingQuestion(input: {
  balanceDrift?: BalanceDriftInput | null;
  txns?: readonly SpendTxnInput[];
  routines?: readonly RoutineSignalInput[];
  delegated?: readonly LowConfidenceDelegation[];
  recentAsks?: readonly RecentAskRow[];
  memories?: readonly MemoryNoteRow[];
  mutedTopics?: readonly string[];
  now?: Date;
}): UnsureQuestion | null {
  const nowMs = (input.now ?? new Date()).getTime();
  const asked7d = extractRecentlyAskedTopics(input.recentAsks, nowMs, ASK_UNSURE_DEDUPE_DAYS);
  const resolved = extractResolvedTopics(input.memories);
  const muted = new Set((input.mutedTopics ?? []).map((t) => t.trim()).filter(Boolean));

  const candidates: UnsureCandidate[] = [];
  const drift = detectBalanceDrift(input.balanceDrift);
  if (drift) candidates.push(drift);
  candidates.push(...detectSpendingSpikes(input.txns, input.now ?? new Date()));
  candidates.push(...detectMissingRoutines(input.routines));
  candidates.push(...fromLowConfidenceFindings(input.delegated));

  const eligible = candidates.filter((c) => {
    if (!c.topicKey || !c.question.trim()) return false;
    if (asked7d.has(c.topicKey) || resolved.has(c.topicKey) || muted.has(c.topicKey)) return false;
    return true;
  });

  if (eligible.length === 0) return null;

  eligible.sort((a, b) => {
    if (b.score !== a.score) return b.score - a.score;
    return a.topicKey.localeCompare(b.topicKey);
  });

  const best = eligible[0];
  return {
    topicKey: best.topicKey,
    channelKey: `unsure:${best.topicKey}`.slice(0, 55),
    kind: best.kind,
    question: safeQuestionText(best.question),
    options: best.options,
    confidence: best.confidence,
    reasons: best.reasons,
  };
}

/** تحويل سؤال التوضيح لمرشح awarePick (سطر واحد هادي). */
export function unsureToAwareCandidate(q: UnsureQuestion): Candidate {
  return {
    key: q.channelKey,
    kind: q.kind === "missing_routine" ? "schedule" : "money",
    text: q.question,
    value: 0.62,
    urgency: 0.45,
    confidence: q.confidence,
    reasons: q.reasons,
    alternatives: q.options,
  };
}

/** حفظ إجابة العميل المؤكّدة في الذاكرة عبر zad_memory_upsert_sourced عشان الموضوع مايتسألش تاني. */
export async function recordUnsureAnswer(
  sb: { rpc(fn: string, args: Record<string, unknown>): PromiseLike<{ data?: unknown; error: { message: string } | null }> },
  userId: string,
  input: { topicKey: string; answer: string },
): Promise<{ ok: true; topicKey: string; note: string } | { ok: false; reason: string }> {
  const topicKey = String(input.topicKey ?? "").trim();
  const rawAnswer = String(input.answer ?? "").trim();
  if (!topicKey) return { ok: false, reason: "topic_key_required" };
  if (!rawAnswer) return { ok: false, reason: "answer_required" };

  const safeAnswer = safeQuestionText(rawAnswer);
  const note = formatUnsureMemoryNote(topicKey, safeAnswer);
  const { error } = await sb.rpc("zad_memory_upsert_sourced", {
    p_user: userId,
    p_scope: ASK_UNSURE_MEMORY_SCOPE,
    p_note: note,
    p_source: "model",
    p_conf: 0.95,
    p_family_id: null,
    p_valid_until: null,
  });
  if (error) return { ok: false, reason: error.message };
  return { ok: true, topicKey, note };
}

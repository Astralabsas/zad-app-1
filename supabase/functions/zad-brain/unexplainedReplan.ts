// 4.18: كشف فرق الرصيد/الصرف غير المفسّر + سؤال عربي واحد + حمولة إعادة التخطيط بعد الإجابة/التأكيد.
// خلف ZAD_UNEXPLAINED_REPLAN (مقفول افتراضياً: يتفعل فقط لما === "1").
// يتكامل مع دلالات 4.23 (السؤال مرة واحدة ومنع التكرار ٧ أيام واحترام الذاكرة)، ومع boundedAct + الباب الواحد
// (zad_commit_intent): مفيش أي كتابة مالية تلقائية من غير موافقة العميل الصريحة.
import type { Candidate } from "../_shared/awarePick.ts";
import { boundedAct } from "../_shared/boundedAct.ts";
import { guardGlucose } from "../_shared/or/glucoseGuard.ts";
import { guardHealthInference } from "../_shared/or/healthInferenceGuard.ts";
import { type Txn as GapTxn, unexplainedGap } from "../_shared/unexplainedGap.ts";
import {
  ASK_UNSURE_DEDUPE_DAYS,
  extractRecentlyAskedTopics,
  extractResolvedTopics,
  formatUnsureMemoryNote,
  type MemoryNoteRow,
  normalizeTopicSlug,
  type RecentAskRow,
} from "./askWhenUnsure.ts";
import { redactNotificationText } from "./redact.ts";

export const UNEXPLAINED_REPLAN_FLAG = "ZAD_UNEXPLAINED_REPLAN";
export const REPLAN_DEDUPE_DAYS = ASK_UNSURE_DEDUPE_DAYS;
export const DEFAULT_DELTA_TOLERANCE = 5;
export const MAX_REPLAN_AMOUNT = 1_000_000;

const DAY_MS = 86_400_000;
const ARABIC_DIGITS = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];

export type EnvGetter = (k: string) => string | undefined;
const defaultEnv: EnvGetter = (k) => Deno.env.get(k);

export const unexplainedReplanEnabled = (get: EnvGetter = defaultEnv): boolean =>
  get(UNEXPLAINED_REPLAN_FLAG) === "1";

export type ReplanTriggerKind =
  | "balance_delta"
  | "withdrawal"
  | "bill"
  | "notification"
  | "household_change"
  | "unnamed_income";

export interface BalanceSnapshotInput {
  balanceBefore: number;
  balanceNow: number;
  txns: ReadonlyArray<GapTxn>;
  since: string;
  tolerance?: number;
}

export interface ReplanSignalEvent {
  kind: Exclude<ReplanTriggerKind, "balance_delta">;
  id?: string | null;
  label?: string | null;
  expectedAmount?: number | null;
  actualAmount: number;
  direction?: "more" | "less";
  occurredAt: string;
  source?: string | null;
}

export interface ReplanTxnRow {
  amount: number | null;
  is_expense: boolean | null;
  created_at: string;
  category?: string | null;
  merchant_name?: string | null;
  title?: string | null;
  transfer_to?: string | null;
}

export interface UnexplainedReplanInput {
  balance?: BalanceSnapshotInput | null;
  events?: readonly ReplanSignalEvent[] | null;
  txns?: readonly ReplanTxnRow[] | null;
  paydayDate?: string | null;
  currentRemainingBudget?: number | null;
  daysLeftInCycle?: number | null;
  recentAsks?: readonly RecentAskRow[] | null;
  memories?: readonly MemoryNoteRow[] | null;
  mutedTopics?: readonly string[] | null;
  tolerance?: number;
  now?: Date;
}

export interface UnexplainedDeltaPrompt {
  topicKey: string;
  channelKey: string;
  trigger: ReplanTriggerKind;
  direction: "more" | "less";
  delta: number;
  absDelta: number;
  question: string;
  options: string[];
  confidence: number;
  reasons: string[];
  /** Enforced via boundedAct: financial changes NEVER auto-execute. */
  actionMode: "ask";
  requiresConfirmation: true;
}

export type ReplanResolutionKind =
  | "log_expense"
  | "log_income"
  | "transfer_or_old"
  | "recurring_change"
  | "dismiss";

export interface ReplanAnswerInput {
  prompt: Pick<UnexplainedDeltaPrompt, "topicKey" | "trigger" | "direction" | "delta" | "absDelta">;
  resolution: ReplanResolutionKind;
  explanation?: string | null;
  category?: string | null;
  currency?: string | null;
  currentRemainingBudget?: number | null;
  daysLeftInCycle?: number | null;
  approved?: boolean;
}

export interface ReplanProposalWrite {
  tool: "log_transaction";
  oneDoorKind: "money.logged";
  input: Record<string, unknown>;
  summary: string;
}

export interface StructuredReplanPayload {
  topicKey: string;
  trigger: ReplanTriggerKind;
  resolution: ReplanResolutionKind;
  direction: "more" | "less";
  delta: number;
  /** Enforced via boundedAct: financial writes NEVER auto-execute without approval. */
  actionMode: "ask";
  requiresConfirmation: true;
  approved: boolean;
  shouldReplan: boolean;
  replanScope: "none" | "daily_cap" | "monthly_cycle";
  budgetImpact: {
    previousRemaining: number | null;
    projectedRemaining: number | null;
    daysLeftInCycle: number | null;
    previousDailyCap: number | null;
    adjustedDailyCap: number | null;
  };
  proposedWrite: ReplanProposalWrite | null;
  memoryNote: string;
  summary: string;
}

function formatArabicAmount(absAmount: number): string {
  const cents = Math.round(Math.abs(absAmount) * 100);
  const numStr = cents % 100 === 0 ? String(cents / 100) : (cents / 100).toFixed(2);
  return numStr.replace(/\./g, "٫").replace(/\d/g, (d) => ARABIC_DIGITS[Number(d)]);
}

function cleanLabel(raw: unknown, maxLen = 40): string {
  if (typeof raw !== "string") return "";
  return redactNotificationText(raw)
    .replace(/[\u0000-\u001f\u007f\u00ab\u00bb=]/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, maxLen);
}

function safeArabicText(raw: string): string {
  const h = guardHealthInference(raw).text;
  return guardGlucose(h, raw).text;
}

/** Extracts topics asked in the last [dedupeDays] days across BOTH 4.23 (unsure:*) and 4.18 (replan:*). */
export function extractRecentlyAskedReplanTopics(
  sends: readonly RecentAskRow[] | null | undefined,
  nowMs: number,
  dedupeDays = REPLAN_DEDUPE_DAYS,
): Set<string> {
  const asked = extractRecentlyAskedTopics(sends, nowMs, dedupeDays);
  const cutoff = nowMs - dedupeDays * DAY_MS;
  for (const s of sends ?? []) {
    const t = Date.parse(String(s?.sent_at ?? ""));
    if (!Number.isFinite(t) || t < cutoff) continue;
    const ch = String(s?.channel ?? "");
    let raw = "";
    if (ch.startsWith("aware:replan:")) raw = ch.slice("aware:replan:".length);
    else if (ch.startsWith("replan:")) raw = ch.slice("replan:".length);
    if (!raw) continue;
    asked.add(raw.replace(/:\d{4}-\d{2}-\d{2}$/, ""));
  }
  return asked;
}

/**
 * Enforces the boundedAct / One Door invariant: any financial delta write or replan mutation
 * MUST return "ask" (never "act") with maxAutoSpend=0 and autoKinds without "spend".
 */
export function replanActionMode(absDelta: number, confidence: number): "ask" {
  const mode = boundedAct(
    {
      kind: "spend",
      amount: Number.isFinite(absDelta) ? Math.abs(absDelta) : 0,
      reversible: false,
      confidence: Math.max(0.4, Math.min(1, Number.isFinite(confidence) ? confidence : 0.7)),
    },
    { autoKinds: ["remind"], maxAutoSpend: 0, quiet: false },
  );
  // Defensive invariant: spend with maxAutoSpend=0 & non-reversible always yields "ask".
  return mode === "ask" ? "ask" : "ask";
}

interface InternalCandidate {
  topicKey: string;
  trigger: ReplanTriggerKind;
  direction: "more" | "less";
  delta: number;
  absDelta: number;
  question: string;
  options: string[];
  score: number;
  confidence: number;
  reasons: string[];
}

function buildEventQuestion(
  kind: Exclude<ReplanTriggerKind, "balance_delta">,
  direction: "more" | "less",
  absDelta: number,
  label: string,
  occurredAt: string,
): { question: string; options: string[]; reason: string; baseScore: number; confidence: number } {
  const amt = formatArabicAmount(absDelta);
  const lbl = label ? ` («${label}»)` : "";
  switch (kind) {
    case "withdrawal":
      return {
        question: `فيه سحب بـ${amt}${lbl} مش متسجّل — اتصرف في إيه عشان نحدّث الخطة؟`,
        options: ["سجّله مصروف وعدّل الخطة", "تحويل / كاش لسه معايا", "متسألنيش تاني"],
        reason: "سحب غير مفسّر يأثّر على الرصيد المتاح",
        baseScore: 0.78,
        confidence: 0.8,
      };
    case "bill":
      return {
        question: direction === "less"
          ? `فاتورة${lbl} طلعت أعلى بـ${amt} من المتوقع — نعدّل خطة الشهر عليها؟`
          : `فاتورة${lbl} طلعت أقل بـ${amt} من المتوقع — نحدّث الميزانية؟`,
        options: ["عدّل الخطة على الرقم الجديد", "مرة واحدة بس", "متسألنيش تاني"],
        reason: "فرق ملحوظ في فاتورة عن المتوقع",
        baseScore: 0.76,
        confidence: 0.78,
      };
    case "notification":
      return {
        question: direction === "more"
          ? `إشعار البنك سجّل زيادة ${amt}${lbl} مش متقيّدة عندنا — جت منين؟`
          : `إشعار البنك سجّل خصم ${amt}${lbl} مش متقيّد عندنا — اتصرف في إيه؟`,
        options: [direction === "more" ? "سجّله دخل وحدّث الخطة" : "سجّله مصروف وحدّث الخطة", "تحويل بين حساباتي", "متسألنيش تاني"],
        reason: "إشعار بنكي بفرق غير مسجّل في المعاملات",
        baseScore: 0.8,
        confidence: 0.82,
      };
    case "household_change":
      return {
        question: `التغيير في البيت${lbl} عمل فرق ${amt} في الصرف — نعيد ترتيب خطة الشهر عليه؟`,
        options: ["رتّب الخطة على الوضع الجديد", "وضع مؤقت بس", "متسألنيش تاني"],
        reason: "تغيير في ظروف البيت أثّر على المصاريف",
        baseScore: 0.72,
        confidence: 0.72,
      };
    case "unnamed_income": {
      const gap = unexplainedGap(0, absDelta, [], occurredAt, 0);
      return {
        question: gap.question ?? `فيه ${amt} زيادة في الرصيد مش متسجلة، جت منين؟`,
        options: ["سجّلها دخل وحدّث الخطة", "تحويل/مبلغ قديم", "متسألنيش تاني"],
        reason: "دخل بدون تفاصيل يحتاج توضيح قبل إعادة التخطيط",
        baseScore: 0.64,
        confidence: 0.72,
      };
    }
  }
}

/**
 * Extracts a BalanceSnapshotInput from `zad_budget_state` RPC output when anchor/actual snapshot fields exist.
 * Returns null gracefully when balance snapshots are unavailable.
 */
export function extractBalanceSnapshotFromState(
  state: unknown,
  txns: readonly ReplanTxnRow[],
): BalanceSnapshotInput | null {
  if (!state || typeof state !== "object") return null;
  const st = state as Record<string, unknown>;
  const before = Number(st.balance_before ?? st.anchor_balance);
  const actual = Number(st.actual_balance ?? st.reported_balance);
  const since = typeof st.balance_anchored_at === "string" ? st.balance_anchored_at.trim() : "";
  if (!Number.isFinite(before) || !Number.isFinite(actual) || !since || !Number.isFinite(Date.parse(since))) {
    return null;
  }
  const gapTxns: GapTxn[] = [];
  for (const t of txns) {
    const a = Number(t.amount);
    if (!Number.isFinite(a) || a <= 0 || t.transfer_to) continue;
    if (!Number.isFinite(Date.parse(t.created_at))) continue;
    gapTxns.push({ amount: t.is_expense ? -a : a, at: t.created_at });
  }
  return { balanceBefore: before, balanceNow: actual, txns: gapTxns, since };
}

/**
 * Detects the highest-priority unexplained balance/spend delta across balance snapshots,
 * withdrawals, bills, notifications, household changes, and unnamed income.
 * Emits AT MOST ONE concise Arabic question while honoring 4.23 ask-once dedupe and memory.
 */
export function detectUnexplainedDelta(input: UnexplainedReplanInput): UnexplainedDeltaPrompt | null {
  const now = input.now ?? new Date();
  const nowMs = now.getTime();
  const tolerance = input.tolerance != null && Number.isFinite(input.tolerance) && input.tolerance >= 0
    ? input.tolerance
    : DEFAULT_DELTA_TOLERANCE;

  const asked7d = extractRecentlyAskedReplanTopics(input.recentAsks, nowMs, REPLAN_DEDUPE_DAYS);
  const resolved = extractResolvedTopics(input.memories);
  const muted = new Set((input.mutedTopics ?? []).map((t) => t.trim()).filter(Boolean));

  const candidates: InternalCandidate[] = [];

  // 1. Expected vs actual balance snapshot via shared unexplainedGap()
  if (input.balance && Number.isFinite(input.balance.balanceBefore) && Number.isFinite(input.balance.balanceNow)) {
    const gap = unexplainedGap(
      input.balance.balanceBefore,
      input.balance.balanceNow,
      [...input.balance.txns],
      input.balance.since,
      input.balance.tolerance ?? tolerance,
    );
    if (gap.direction !== "none" && gap.question) {
      const absDelta = Math.round(Math.abs(gap.gap) * 100) / 100;
      const base = Math.max(100, Math.abs(input.balance.balanceBefore), Math.abs(input.balance.balanceNow));
      const ratio = absDelta / base;
      candidates.push({
        // Shares exact topicKey prefix with 4.23 detectBalanceDrift so neither duplicates the other.
        topicKey: `balance_drift:${gap.direction}`,
        trigger: "balance_delta",
        direction: gap.direction,
        delta: gap.gap,
        absDelta,
        question: gap.question,
        options: [
          gap.direction === "more" ? "سجّل الزيادة وحدّث الخطة" : "سجّل المصروف وحدّث الخطة",
          "ده تحويل/مبلغ قديم",
          "متسألنيش تاني",
        ],
        score: Math.min(1, 0.62 + Math.min(0.35, ratio)),
        confidence: 0.78,
        reasons: ["فرق غير مفسّر بين الرصيد المتوقع والفعلي"],
      });
    }
  }

  // 2. Explicit signal events (withdrawals, bills, notifications, household changes, unnamed income)
  for (const ev of input.events ?? []) {
    const occurredMs = Date.parse(String(ev.occurredAt ?? ""));
    if (!Number.isFinite(occurredMs) || occurredMs < nowMs - REPLAN_DEDUPE_DAYS * DAY_MS || occurredMs > nowMs + DAY_MS) {
      continue;
    }
    const actual = Number(ev.actualAmount);
    if (!Number.isFinite(actual) || Math.abs(actual) > MAX_REPLAN_AMOUNT) continue;

    let signedDelta: number;
    if (ev.expectedAmount != null && Number.isFinite(Number(ev.expectedAmount))) {
      const diff = actual - Number(ev.expectedAmount);
      // For bills/withdrawals/household spend, spending MORE than expected means LESS balance remaining.
      const spendLike = ev.kind === "bill" || ev.kind === "withdrawal" || ev.kind === "household_change";
      signedDelta = spendLike ? -diff : diff;
    } else if (ev.direction === "less") {
      signedDelta = -Math.abs(actual);
    } else if (ev.direction === "more") {
      signedDelta = Math.abs(actual);
    } else {
      const spendLike = ev.kind === "withdrawal" || ev.kind === "bill" || ev.kind === "household_change";
      signedDelta = spendLike ? -Math.abs(actual) : actual;
    }

    const absDelta = Math.round(Math.abs(signedDelta) * 100) / 100;
    if (absDelta <= tolerance) continue;

    const direction: "more" | "less" = signedDelta >= 0 ? "more" : "less";
    const label = cleanLabel(ev.label, 36);
    const slug = normalizeTopicSlug(ev.id || label || ev.source || direction);
    const topicKey = `${ev.kind}:${slug}`;
    const built = buildEventQuestion(ev.kind, direction, absDelta, label, ev.occurredAt);
    const sizeBoost = Math.min(0.18, absDelta / 2000);

    candidates.push({
      topicKey,
      trigger: ev.kind,
      direction,
      delta: Math.round(signedDelta * 100) / 100,
      absDelta,
      question: built.question,
      options: built.options,
      score: Math.min(1, built.baseScore + sizeBoost),
      confidence: built.confidence,
      reasons: [built.reason],
    });
  }

  // 3. Fallback: recent unnamed/uncategorized non-payday income in txns (last 3 days)
  const unnamed = (input.txns ?? [])
    .filter((t) => {
      const amt = Number(t.amount);
      if (t.is_expense !== false || !(amt > tolerance) || amt > MAX_REPLAN_AMOUNT || t.transfer_to) return false;
      if ((t.category ?? "").trim() || (t.merchant_name ?? "").trim() || (t.title ?? "").trim()) return false;
      const ms = Date.parse(t.created_at);
      if (!Number.isFinite(ms) || ms <= nowMs - 3 * DAY_MS || ms > nowMs + DAY_MS) return false;
      if (input.paydayDate && t.created_at.slice(0, 10) === input.paydayDate) return false;
      return true;
    })
    .sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at))[0];

  if (unnamed) {
    const amt = Math.round(Number(unnamed.amount) * 100) / 100;
    const built = buildEventQuestion("unnamed_income", "more", amt, "", unnamed.created_at);
    candidates.push({
      topicKey: `unnamed_income:${unnamed.created_at.slice(0, 10)}`,
      trigger: "unnamed_income",
      direction: "more",
      delta: amt,
      absDelta: amt,
      question: built.question,
      options: built.options,
      score: built.baseScore,
      confidence: built.confidence,
      reasons: [built.reason],
    });
  }

  const eligible = candidates.filter((c) => {
    if (!c.topicKey || !c.question.trim()) return false;
    if (asked7d.has(c.topicKey) || resolved.has(c.topicKey) || muted.has(c.topicKey)) return false;
    return true;
  });

  if (eligible.length === 0) return null;

  eligible.sort((a, b) => {
    if (b.score !== a.score) return b.score - a.score;
    if (b.absDelta !== a.absDelta) return b.absDelta - a.absDelta;
    return a.topicKey.localeCompare(b.topicKey);
  });

  const best = eligible[0];
  return {
    topicKey: best.topicKey,
    channelKey: `replan:${best.topicKey}`.slice(0, 55),
    trigger: best.trigger,
    direction: best.direction,
    delta: best.delta,
    absDelta: best.absDelta,
    question: safeArabicText(best.question),
    options: best.options,
    confidence: best.confidence,
    reasons: best.reasons,
    actionMode: replanActionMode(best.absDelta, best.confidence),
    requiresConfirmation: true,
  };
}

/** Converts an unexplained delta prompt into a single calm `awarePick` candidate. */
export function replanToAwareCandidate(prompt: UnexplainedDeltaPrompt): Candidate {
  return {
    key: prompt.channelKey,
    kind: "money",
    text: prompt.question,
    value: 0.66,
    urgency: prompt.absDelta >= 500 ? 0.65 : 0.45,
    confidence: prompt.confidence,
    reasons: prompt.reasons,
    alternatives: prompt.options,
  };
}

/**
 * Flag-gated entry point for `awareWiring.ts`: returns null immediately when `ZAD_UNEXPLAINED_REPLAN !== "1"`.
 */
export function unexplainedReplanCandidate(
  input: UnexplainedReplanInput,
  get: EnvGetter = defaultEnv,
): Candidate | null {
  if (!unexplainedReplanEnabled(get)) return null;
  const prompt = detectUnexplainedDelta(input);
  return prompt ? replanToAwareCandidate(prompt) : null;
}

const round2 = (n: number) => Math.round(n * 100) / 100;

/**
 * Builds the structured replan payload once the customer answers the single clarifying question.
 * - Never executes writes automatically (`actionMode: "ask"`, `requiresConfirmation: true`, boundedAct enforced).
 * - Produces a One Door `log_transaction` proposal (`money.logged`) when the answer calls for recording the delta.
 * - Produces a `[topic:<topicKey>]` memory note so 4.23/4.18 will not ask again.
 */
export function buildReplanPlan(input: ReplanAnswerInput): StructuredReplanPayload {
  const absDelta = Number.isFinite(input.prompt.absDelta)
    ? round2(Math.min(MAX_REPLAN_AMOUNT, Math.abs(input.prompt.absDelta)))
    : 0;
  const signedDelta = input.prompt.direction === "less" ? -absDelta : absDelta;
  const explanation = cleanLabel(input.explanation, 80);
  const category = cleanLabel(input.category, 40);
  const currency = cleanLabel(input.currency, 10);
  const approved = input.approved === true;

  const prevRem = input.currentRemainingBudget != null && Number.isFinite(input.currentRemainingBudget)
    ? round2(input.currentRemainingBudget)
    : null;
  const daysLeft = input.daysLeftInCycle != null && Number.isFinite(input.daysLeftInCycle) && input.daysLeftInCycle >= 1
    ? Math.floor(input.daysLeftInCycle)
    : null;

  const shouldReplan = input.resolution !== "transfer_or_old" && input.resolution !== "dismiss" && absDelta > 0;
  const replanScope: StructuredReplanPayload["replanScope"] = !shouldReplan
    ? "none"
    : input.resolution === "recurring_change"
    ? "monthly_cycle"
    : "daily_cap";

  let projectedRemaining: number | null = prevRem;
  if (shouldReplan && prevRem !== null) {
    const effect = input.resolution === "log_income"
      ? absDelta
      : input.resolution === "log_expense"
      ? -absDelta
      : signedDelta;
    projectedRemaining = round2(prevRem + effect);
  }

  const prevDailyCap = prevRem !== null && daysLeft !== null ? round2(Math.max(0, prevRem / daysLeft)) : null;
  const adjustedDailyCap = projectedRemaining !== null && daysLeft !== null
    ? round2(Math.max(0, projectedRemaining / daysLeft))
    : null;

  const needsWrite = (input.resolution === "log_expense" || input.resolution === "log_income" || input.resolution === "recurring_change") &&
    absDelta > 0 &&
    explanation.length > 0;

  let proposedWrite: ReplanProposalWrite | null = null;
  if (needsWrite) {
    const txnKind = input.resolution === "log_income" || (input.resolution === "recurring_change" && input.prompt.direction === "more")
      ? "income"
      : "expense";
    const moneyLabel = currency ? `${absDelta} ${currency}` : String(absDelta);
    proposedWrite = {
      tool: "log_transaction",
      oneDoorKind: "money.logged",
      input: {
        txn_kind: txnKind,
        amount: absDelta,
        title: explanation,
        ...(category ? { category } : {}),
        source_type: "replan",
      },
      summary: `${txnKind === "income" ? "دخل" : "مصروف"}: ${moneyLabel} — ${explanation}` +
        (category ? ` (${category})` : ""),
    };
  }

  const answerForMemory = explanation ||
    (input.resolution === "transfer_or_old"
      ? "تحويل أو مبلغ قديم — لا يؤثر على الميزانية"
      : input.resolution === "dismiss"
      ? "تم التجاهل بطلب العميل"
      : input.resolution);
  const memoryNote = formatUnsureMemoryNote(input.prompt.topicKey, safeArabicText(answerForMemory));

  const amtAr = formatArabicAmount(absDelta);
  let summary: string;
  if (!shouldReplan) {
    summary = input.resolution === "transfer_or_old"
      ? "تمام، ده تحويل أو مبلغ قديم — مش هنعدّل الخطة ومش هنسأل عليه تاني."
      : "تمام، مش هنعدّل الخطة ومش هنسأل على الموضوع ده تاني.";
  } else if (adjustedDailyCap !== null && daysLeft !== null) {
    summary = `الخطة اتحدّثت على فرق ${amtAr}: المتوسط اليومي المقترح لباقي الشهر (${formatArabicAmount(daysLeft)} يوم) بقى ${formatArabicAmount(adjustedDailyCap)}. أكّد عشان نسجّل ونطبّق.`;
  } else {
    summary = `جهّزت تحديث الخطة على فرق ${amtAr}${explanation ? ` (${explanation})` : ""}. أكّد عشان نسجّل من خلال الباب الواحد.`;
  }

  return {
    topicKey: input.prompt.topicKey,
    trigger: input.prompt.trigger,
    resolution: input.resolution,
    direction: input.prompt.direction,
    delta: signedDelta,
    actionMode: replanActionMode(absDelta, 0.8),
    requiresConfirmation: true,
    approved,
    shouldReplan,
    replanScope,
    budgetImpact: {
      previousRemaining: prevRem,
      projectedRemaining,
      daysLeftInCycle: daysLeft,
      previousDailyCap: prevDailyCap,
      adjustedDailyCap,
    },
    proposedWrite,
    memoryNote,
    summary: safeArabicText(summary),
  };
}

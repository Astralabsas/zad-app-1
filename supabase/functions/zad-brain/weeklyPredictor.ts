// 4.28: «يتنبأ ويشك ويشوف اللي محدش شايفه» (ZAD_WEEKLY_PREDICT === "1", مقفول افتراضياً).
// يطلع توقعات أسبوعية بالأرقام (نواقص جاية، فاتورة متكررة زادت، روتين اتكسر) + فكرة جديدة واحدة بالكتير في الأسبوع،
// ويفوّض النتائج اللي ثقتها قليلة لـ askWhenUnsure (4.23)، ويحترم سقف الانتباه (4.2) وساعات الهدوء (4.9).
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { Candidate } from "../_shared/awarePick.ts";
import { attentionCapEnabled } from "../_shared/attentionCap.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { type LevelReading, pantryForecast } from "../_shared/or/pantryForecast.ts";
import { detectRecurringBills, type BankTxn } from "../_shared/or/recurringBills.ts";
import { guardGlucose } from "../_shared/or/glucoseGuard.ts";
import { guardHealthInference } from "../_shared/or/healthInferenceGuard.ts";
import {
  formulateSingleClarifyingQuestion,
  type LowConfidenceDelegation,
  type MemoryNoteRow,
  normalizeTopicSlug,
  type RecentAskRow,
  type UnsureQuestion,
} from "./askWhenUnsure.ts";
import { isQuietHourIn, localHourIn, quietWindowOf } from "./shared.ts";
import { isoWeekKey } from "./weekKey.ts";

export const WEEKLY_PREDICT_FLAG = "ZAD_WEEKLY_PREDICT";
export const WEEKLY_HIGH_CONFIDENCE_MIN = 0.65;
export const WEEKLY_HORIZON_DAYS = 7;

const DAY_MS = 86_400_000;
const DAILY_ATTENTION_CAP = 6;
const nf = (n: number) => String(Math.round(n)).replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);
const nf1 = (n: number) => String(Math.round(n * 10) / 10).replace(/\./g, "٫").replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);

export const weeklyPredictEnabled = (
  get: (k: string) => string | undefined = (k) => Deno.env.get(k),
): boolean => get(WEEKLY_PREDICT_FLAG) === "1";

export interface StockoutInputItem {
  id?: string;
  name: string;
  quantity: number;
  readings?: readonly LevelReading[];
  priorDaily?: number;
  dailyRate?: number;
  restockMode?: string | null;
  isMedicine?: boolean | null;
  confidence?: number | null;
}

export interface BillHistoryInput {
  id?: string;
  title: string;
  currentAmount: number;
  priorAmounts: readonly number[];
  dueDate?: string | null;
  confidence?: number | null;
}

export interface RoutineInput {
  key: string;
  label: string;
  kind: "medicine" | "bill" | "routine";
  expectedEveryDays: number;
  daysSinceLast: number;
  occurrences?: number;
  confidence?: number | null;
}

export interface WeeklySpendSummary {
  category: string;
  weeklyAverage: number;
}

export type WeeklyPredictionKind = "stockout" | "bill_delta" | "broken_routine";

export interface WeeklyPrediction {
  key: string;
  kind: WeeklyPredictionKind;
  label: string;
  text: string;
  confidence: number;
  numericMetric: {
    value: number;
    unit: string;
    baseline?: number;
    delta?: number;
  };
  reasons: string[];
}

export interface WeeklyIdea {
  key: string;
  title: string;
  text: string;
  category: string;
  estimatedWeeklySaving?: number;
}

export interface WeeklyMessage {
  channelKey: string;
  kind: "prediction" | "idea" | "unsure";
  title: string;
  body: string;
  priority: "normal" | "high";
}

export interface WeeklyPlanInput {
  now: Date;
  timeZone?: string;
  sleepBed?: string | null;
  sleepWake?: string | null;
  capLeft?: number;
  stockItems?: readonly StockoutInputItem[];
  bills?: readonly BillHistoryInput[];
  routines?: readonly RoutineInput[];
  spending?: readonly WeeklySpendSummary[];
  recentIdeaWeeks?: readonly string[];
  recentPredictionWeeks?: readonly string[];
  recentAsks?: readonly RecentAskRow[];
  memories?: readonly MemoryNoteRow[];
  dismissedKeys?: readonly string[];
  confidenceThreshold?: number;
}

export interface WeeklyPlanResult {
  weekKey: string;
  quiet: boolean;
  capped: boolean;
  predictions: WeeklyPrediction[];
  idea: WeeklyIdea | null;
  delegatedQuestion: UnsureQuestion | null;
  messages: WeeklyMessage[];
}

function median(xs: readonly number[]): number {
  const s = [...xs].sort((a, b) => a - b);
  const m = s.length >> 1;
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
}

function safeText(raw: string): string {
  const h = guardHealthInference(raw).text;
  return guardGlucose(h, raw).text;
}

/** توقع النواقص القادمة خلال ٧ أيام بالأرقام + فصل قليل الثقة للتفويض لـ askWhenUnsure. */
export function predictUpcomingStockouts(
  items: readonly StockoutInputItem[] | null | undefined,
  nowMs: number,
  threshold = WEEKLY_HIGH_CONFIDENCE_MIN,
): { predictions: WeeklyPrediction[]; lowConfidence: LowConfidenceDelegation[] } {
  const predictions: WeeklyPrediction[] = [];
  const lowConfidence: LowConfidenceDelegation[] = [];

  for (const item of items ?? []) {
    const name = String(item.name ?? "").trim();
    if (!name) continue;
    if (item.restockMode === "occasional" || item.isMedicine === true) continue;
    const qty = Number(item.quantity);
    if (!Number.isFinite(qty) || qty <= 0) continue;

    let daysLeft: number | null = null;
    let rate = 0;
    let confidence = typeof item.confidence === "number" && Number.isFinite(item.confidence) ? item.confidence : NaN;

    if (item.readings && item.readings.length > 0) {
      const f = pantryForecast(qty, item.readings, item.priorDaily ?? item.dailyRate ?? 0, nowMs);
      daysLeft = f.daysLeft;
      rate = f.rate;
      if (!Number.isFinite(confidence)) {
        confidence = f.basis === "observed"
          ? 0.85
          : f.basis === "blended" && item.readings.length >= 3
          ? 0.7
          : 0.48;
      }
    } else if (typeof item.dailyRate === "number" && Number.isFinite(item.dailyRate) && item.dailyRate > 0) {
      rate = item.dailyRate;
      daysLeft = Math.round((qty / rate) * 10) / 10;
      if (!Number.isFinite(confidence)) confidence = 0.72;
    } else if (typeof item.priorDaily === "number" && Number.isFinite(item.priorDaily) && item.priorDaily > 0) {
      rate = item.priorDaily;
      daysLeft = Math.round((qty / rate) * 10) / 10;
      if (!Number.isFinite(confidence)) confidence = 0.5;
    }

    if (daysLeft === null || !Number.isFinite(daysLeft) || daysLeft < 0 || daysLeft > WEEKLY_HORIZON_DAYS) continue;
    if (!Number.isFinite(confidence)) confidence = 0.5;

    const roundedDays = Math.max(1, Math.round(daysLeft));
    if (confidence >= threshold) {
      predictions.push({
        key: `predict:stockout:${normalizeTopicSlug(item.id || name)}`,
        kind: "stockout",
        label: name,
        text: `«${name}» متوقع يخلص خلال ${nf(roundedDays)} ${roundedDays <= 2 ? "يوم" : "أيام"} (فاضل ${nf1(qty)} بمعدل ${nf1(rate)}/يوم).`,
        confidence,
        numericMetric: { value: roundedDays, unit: "days" },
        reasons: [`معدل الاستهلاك ${nf1(rate)}/يوم والكمية الحالية ${nf1(qty)}`],
      });
    } else {
      lowConfidence.push({
        topicKey: `stockout_uncertain:${normalizeTopicSlug(item.id || name)}`,
        kind: "low_confidence",
        label: name,
        confidence,
        questionHint: `«${name}» فاضل منه ${nf1(qty)} — خلص تقريبًا ولا لسه مكفّي الأسبوع ده؟`,
        priority: 0.58,
        reasons: ["بيانات الاستهلاك لسه قليلة للتوقع الأكيد"],
        options: ["قرّب يخلص", "لسه مكفّي", "متسألنيش تاني"],
      });
    }
  }

  predictions.sort((a, b) => a.numericMetric.value - b.numericMetric.value || b.confidence - a.confidence);
  return { predictions, lowConfidence };
}

/** كشف الفواتير المتكررة اللي زادت ≥ ١٥٪ وفرق ≥ ٢٠ مقارنة بمتوسطها السابق. */
export function predictRisingBillDeltas(
  bills: readonly BillHistoryInput[] | null | undefined,
  threshold = WEEKLY_HIGH_CONFIDENCE_MIN,
): { predictions: WeeklyPrediction[]; lowConfidence: LowConfidenceDelegation[] } {
  const predictions: WeeklyPrediction[] = [];
  const lowConfidence: LowConfidenceDelegation[] = [];

  for (const b of bills ?? []) {
    const title = String(b.title ?? "").trim();
    const cur = Number(b.currentAmount);
    const priors = (b.priorAmounts ?? []).map(Number).filter((n) => Number.isFinite(n) && n > 0);
    if (!title || !Number.isFinite(cur) || cur <= 0 || priors.length === 0) continue;

    const baseline = median(priors);
    if (baseline <= 0) continue;
    const delta = cur - baseline;
    const pct = (delta / baseline) * 100;
    if (pct < 15 || delta < 20) continue;

    const confidence = typeof b.confidence === "number" && Number.isFinite(b.confidence)
      ? b.confidence
      : priors.length >= 3
      ? 0.84
      : priors.length === 2
      ? 0.68
      : 0.48;

    const roundedPct = Math.round(pct);
    const roundedCur = Math.round(cur);
    const roundedBase = Math.round(baseline);
    const roundedDelta = Math.round(delta);

    if (confidence >= threshold) {
      predictions.push({
        key: `predict:bill:${normalizeTopicSlug(b.id || title)}`,
        kind: "bill_delta",
        label: title,
        text: `فاتورة «${title}» زادت بنسبة ${nf(roundedPct)}٪ (${nf(roundedCur)} بدل متوسط ${nf(roundedBase)}، زيادة +${nf(roundedDelta)}).`,
        confidence,
        numericMetric: { value: roundedCur, unit: "currency", baseline: roundedBase, delta: roundedDelta },
        reasons: [`متوسط آخر ${nf(priors.length)} مرات كان ${nf(roundedBase)}`],
      });
    } else {
      lowConfidence.push({
        topicKey: `bill_delta_uncertain:${normalizeTopicSlug(b.id || title)}`,
        kind: "low_confidence",
        label: title,
        confidence,
        questionHint: `فاتورة «${title}» وصلت ${nf(roundedCur)} بدل ${nf(roundedBase)} — دي زيادة دايمة ولا شهر استثنائي؟`,
        priority: 0.6,
        reasons: ["تاريخ الفاتورة قليل للتأكد إذا كانت زيادة ثابتة"],
        options: ["زيادة دايمة", "شهر استثنائي", "متسألنيش تاني"],
      });
    }
  }

  predictions.sort((a, b) => (b.numericMetric.delta ?? 0) - (a.numericMetric.delta ?? 0));
  return { predictions, lowConfidence };
}

/** كشف الروتين المكسور بالأرقام + تفويض غير المؤكد. */
export function predictBrokenRoutines(
  routines: readonly RoutineInput[] | null | undefined,
  threshold = WEEKLY_HIGH_CONFIDENCE_MIN,
): { predictions: WeeklyPrediction[]; lowConfidence: LowConfidenceDelegation[] } {
  const predictions: WeeklyPrediction[] = [];
  const lowConfidence: LowConfidenceDelegation[] = [];

  for (const r of routines ?? []) {
    const label = String(r.label ?? "").trim();
    if (!label || !(r.expectedEveryDays >= 1) || !(r.daysSinceLast > 0)) continue;
    const minTrigger = Math.max(r.expectedEveryDays * 1.5, r.expectedEveryDays + 2);
    if (r.daysSinceLast < minTrigger) continue;

    const overdue = Math.max(1, Math.round(r.daysSinceLast - r.expectedEveryDays));
    const occ = r.occurrences ?? 0;
    const confidence = typeof r.confidence === "number" && Number.isFinite(r.confidence)
      ? r.confidence
      : occ >= 4
      ? 0.82
      : occ >= 2
      ? 0.66
      : 0.48;

    if (confidence >= threshold) {
      predictions.push({
        key: `predict:routine:${normalizeTopicSlug(r.key || label)}`,
        kind: "broken_routine",
        label,
        text: `روتين «${label}» متأخر بقاله ${nf(overdue)} ${overdue <= 2 ? "يوم" : "أيام"} (المعتاد كل ${nf(r.expectedEveryDays)} يوم).`,
        confidence,
        numericMetric: { value: overdue, unit: "days", baseline: r.expectedEveryDays },
        reasons: [`المعتاد كل ${nf(r.expectedEveryDays)} يوم وآخر تسجيل من ${nf(r.daysSinceLast)} يوم`],
      });
    } else {
      lowConfidence.push({
        topicKey: `missing_routine:${normalizeTopicSlug(r.key || label)}`,
        kind: "missing_routine",
        label,
        confidence,
        questionHint: `«${label}» مااتسجلش بقاله ${nf(r.daysSinceLast)} يوم — اتوقف ولا لسه ماشي؟`,
        priority: 0.56,
        reasons: ["روتين متأخر بثقة مبدئية"],
        options: ["لسه ماشي", "اتوقف / اتغيّر", "متسألنيش تاني"],
      });
    }
  }

  predictions.sort((a, b) => b.numericMetric.value - a.numericMetric.value);
  return { predictions, lowConfidence };
}

/** فكرة جديدة واحدة بالكتير في الأسبوع، مبنية على بيانات العميل الحقيقية ومن غير تخمين أرقام. */
export function pickFreshWeeklyIdea(input: {
  weekKey: string;
  spending?: readonly WeeklySpendSummary[];
  stockouts?: readonly WeeklyPrediction[];
  recentIdeaWeeks?: readonly string[];
  dismissedKeys?: readonly string[];
}): WeeklyIdea | null {
  if ((input.recentIdeaWeeks ?? []).includes(input.weekKey)) return null;
  const dismissed = new Set(input.dismissedKeys ?? []);

  // فكرة ١: ترشيد ١٥٪ من أعلى فئة صرف اختياري أسبوعية
  const topSpend = [...(input.spending ?? [])]
    .filter((s) => s.category.trim() !== "" && Number.isFinite(s.weeklyAverage) && s.weeklyAverage >= 100)
    .sort((a, b) => b.weeklyAverage - a.weeklyAverage)[0];

  if (topSpend) {
    const key = `predict:idea:trim:${normalizeTopicSlug(topSpend.category)}:${input.weekKey}`;
    const baseTopicKey = `predict:idea:trim:${normalizeTopicSlug(topSpend.category)}`;
    if (!dismissed.has(key) && !dismissed.has(baseTopicKey)) {
      const save = Math.max(15, Math.round(topSpend.weeklyAverage * 0.15));
      return {
        key,
        title: "فكرة الأسبوع",
        text: `فكرة الأسبوع: لو قلّلنا «${topSpend.category}» ١٥٪ الأسبوع ده، هنوفّر حوالي ${nf(save)} من متوسط ${nf(topSpend.weeklyAverage)}.`,
        category: topSpend.category,
        estimatedWeeklySaving: save,
      };
    }
  }

  // فكرة ٢: تجميع النواقص في مشوار واحد بدل مشاوير متفرقة
  const stockouts = input.stockouts ?? [];
  if (stockouts.length >= 2) {
    const key = `predict:idea:bundle_shop:${input.weekKey}`;
    if (!dismissed.has(key) && !dismissed.has("predict:idea:bundle_shop")) {
      const names = stockouts.slice(0, 3).map((s) => s.label).join(" و");
      return {
        key,
        title: "فكرة الأسبوع",
        text: `فكرة الأسبوع: عندنا ${nf(stockouts.length)} نواقص جاية (${names}) — نجمعهم في طلب واحد الأسبوع ده عشان نوفر وقت ومصاريف توصيل.`,
        category: "shopping",
      };
    }
  }

  return null;
}

/**
 * التخطيط الكامل للأسبوع:
 * - يحترم ساعات الهدوء (4.9) وسقف الانتباه (4.2)
 * - يولّد توقعات أسبوعية بالأرقام
 * - يفوّض النتائج قليلة الثقة لـ askWhenUnsure (4.23)
 * - يختار فكرة أسبوعية جديدة واحدة بالكتير
 */
export function planWeeklyDigest(input: WeeklyPlanInput): WeeklyPlanResult {
  const weekKey = isoWeekKey(input.now);
  const tz = input.timeZone || "Africa/Cairo";
  const win = quietWindowOf(input.sleepBed, input.sleepWake);
  const quiet = isQuietHourIn(localHourIn(tz, input.now.getTime()), win);
  const capLeft = typeof input.capLeft === "number" && Number.isFinite(input.capLeft)
    ? Math.max(0, Math.floor(input.capLeft))
    : DAILY_ATTENTION_CAP;
  const capped = capLeft <= 0;
  const threshold = input.confidenceThreshold ?? WEEKLY_HIGH_CONFIDENCE_MIN;

  const stock = predictUpcomingStockouts(input.stockItems, input.now.getTime(), threshold);
  const bills = predictRisingBillDeltas(input.bills, threshold);
  const routines = predictBrokenRoutines(input.routines, threshold);

  const predictions = [...bills.predictions, ...stock.predictions, ...routines.predictions]
    .sort((a, b) => b.confidence - a.confidence);

  const lowConfidence = [...stock.lowConfidence, ...bills.lowConfidence, ...routines.lowConfidence];
  const delegatedQuestion = lowConfidence.length > 0
    ? formulateSingleClarifyingQuestion({
      delegated: lowConfidence,
      recentAsks: input.recentAsks,
      memories: input.memories,
      mutedTopics: input.dismissedKeys,
      now: input.now,
    })
    : null;

  const idea = pickFreshWeeklyIdea({
    weekKey,
    spending: input.spending,
    stockouts: stock.predictions,
    recentIdeaWeeks: input.recentIdeaWeeks,
    dismissedKeys: input.dismissedKeys,
  });

  const messages: WeeklyMessage[] = [];
  if (!quiet && !capped) {
    let remainingSlots = capLeft;
    const weekAlreadySent = (input.recentPredictionWeeks ?? []).includes(weekKey);
    if (predictions.length > 0 && !weekAlreadySent && remainingSlots > 0) {
      const topLines = predictions.slice(0, 3).map((p) => `• ${p.text}`);
      messages.push({
        channelKey: `predict:week:${weekKey}`,
        kind: "prediction",
        title: "توقعات الأسبوع من زاد",
        body: safeText(topLines.join("\n")),
        priority: "normal",
      });
      remainingSlots--;
    }

    if (delegatedQuestion && remainingSlots > 0) {
      messages.push({
        channelKey: delegatedQuestion.channelKey,
        kind: "unsure",
        title: "سؤال سريع من زاد",
        body: safeText(delegatedQuestion.question),
        priority: "normal",
      });
      remainingSlots--;
    }

    if (idea && remainingSlots > 0) {
      messages.push({
        channelKey: idea.key,
        kind: "idea",
        title: idea.title,
        body: safeText(idea.text),
        priority: "normal",
      });
    }
  }

  return {
    weekKey,
    quiet,
    capped,
    predictions,
    idea,
    delegatedQuestion,
    messages,
  };
}

/** تحويل خطة الأسبوع لمرشحي awarePick لمن يحب دمجها في سطر الوعي الواحد. */
export function weeklyCandidates(plan: WeeklyPlanResult): Candidate[] {
  const out: Candidate[] = [];
  for (const p of plan.predictions) {
    out.push({
      key: p.key.slice(0, 55),
      kind: p.kind === "bill_delta" ? "money" : p.kind === "stockout" ? "stock" : "schedule",
      text: p.text,
      value: 0.72,
      urgency: p.kind === "stockout" && p.numericMetric.value <= 2 ? 0.8 : 0.55,
      confidence: p.confidence,
      reasons: p.reasons,
      alternatives: [],
    });
  }
  if (plan.idea) {
    out.push({
      key: plan.idea.key.slice(0, 55),
      kind: "money",
      text: plan.idea.text,
      value: 0.58,
      urgency: 0.35,
      confidence: 0.75,
      reasons: ["فكرة أسبوعية مقترحة مرة واحدة"],
      alternatives: [],
    });
  }
  return out;
}

export type WeeklyPush = (userId: string, title: string, body: string) => Promise<string>;

export async function runWeeklyPredictor(
  sb: SupabaseClient,
  push: WeeklyPush,
  now: Date = new Date(),
  opts: { get?: (k: string) => string | undefined } = {},
): Promise<{ users: number; sent: number; skipped: number; delegated: number; flagOff?: boolean }> {
  if (!weeklyPredictEnabled(opts.get)) {
    return { users: 0, sent: 0, skipped: 0, delegated: 0, flagOff: true };
  }

  const { data: act } = await sb.rpc("zad_active_user_ids", { p_days: 7 });
  const ids = ((act ?? []) as Array<string | { zad_active_user_ids?: string }>)
    .map((r) => (typeof r === "string" ? r : String(r?.zad_active_user_ids ?? "")))
    .filter(Boolean);

  let sent = 0;
  let skipped = 0;
  let delegated = 0;

  for (const uid of ids) {
    try {
      const minor = await isMinorAccount(sb, uid);
      if (minor) {
        skipped++;
        continue;
      }

      const weekAgo = new Date(now.getTime() - 7 * DAY_MS).toISOString();
      const sixtyDaysAgo = new Date(now.getTime() - 60 * DAY_MS).toISOString();
      const [uRes, sendsRes, memRes, invRes, oblsRes, subsRes, txRes, disRes] = await Promise.all([
        sb.from("zad_users").select("country,timezone,sleep_bed,sleep_wake").eq("id", uid).maybeSingle(),
        sb.from("zad_attention_sends").select("channel,sent_at,critical,held").eq("user_id", uid).gte("sent_at", weekAgo).limit(500),
        sb.from("zad_memory").select("scope,note").eq("user_id", uid).is("superseded_by", null).limit(200),
        sb.from("zad_inventory").select("id,item_name,quantity,restock_mode,restock_cycle_days").eq("user_id", uid).limit(100),
        sb.from("zad_obligations").select("id,title,amount,recurrence,due_day,due_date,active").eq("user_id", uid).eq("active", true).limit(100),
        sb.from("zad_subscriptions").select("id,title,amount,billing_cycle,renewal_date,due_day,is_active").eq("user_id", uid).eq("is_active", true).limit(100),
        sb.from("zad_transactions").select("amount,is_expense,category,title,merchant_name,created_at,counts_toward_budget,transfer_to").eq("user_id", uid).gte("created_at", sixtyDaysAgo).limit(1000),
        sb.from("zad_insights").select("dedupe_key,status").eq("user_id", uid).eq("status", "dismissed").limit(100),
      ]);

      const uRow = uRes.data as { country?: string | null; timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } | null;
      let tz = uRow?.timezone || "";
      if (!tz) {
        tz = String((await sb.rpc("zad_market_timezone", { p_country: uRow?.country ?? null })).data ?? "") || "Africa/Cairo";
      }

      const sendRows = (sendsRes.data ?? []) as Array<{ channel: string; sent_at: string; critical: boolean; held: boolean }>;
      const todayCount = sendRows.filter((r) => !r.critical && !r.held && Date.parse(r.sent_at) > now.getTime() - DAY_MS).length;
      const capLeft = attentionCapEnabled() ? Math.max(0, DAILY_ATTENTION_CAP - todayCount) : DAILY_ATTENTION_CAP;

      const recentPredictionWeeks = sendRows
        .filter((r) => r.channel.startsWith("aware:predict:week:"))
        .map((r) => r.channel.slice("aware:predict:week:".length));
      const recentIdeaWeeks = sendRows
        .filter((r) => r.channel.startsWith("aware:predict:idea:"))
        .map((r) => r.channel.split(":").pop() ?? "")
        .filter(Boolean);

      const txRows = (txRes.data ?? []) as Array<{
        amount: number | null;
        is_expense: boolean | null;
        category: string | null;
        title?: string | null;
        merchant_name?: string | null;
        created_at: string;
        counts_toward_budget?: boolean | null;
        transfer_to?: string | null;
      }>;

      // بناء متوسطات الصرف الأسبوعية من آخر 28 يوم
      const spendByCat = new Map<string, number>();
      const fourWeeksAgo = now.getTime() - 28 * DAY_MS;
      for (const tx of txRows) {
        const amt = Number(tx.amount);
        const cat = (tx.category ?? "").trim();
        const at = Date.parse(tx.created_at);
        if (!tx.is_expense || tx.counts_toward_budget === false || tx.transfer_to || !cat || !(amt > 0) || !Number.isFinite(at) || at < fourWeeksAgo) {
          continue;
        }
        spendByCat.set(cat, (spendByCat.get(cat) ?? 0) + amt);
      }
      const spending: WeeklySpendSummary[] = [...spendByCat.entries()].map(([category, total]) => ({
        category,
        weeklyAverage: Math.round(total / 4),
      }));

      // بناء مرشحي الفواتير المتزايدة من المعاملات مقابل الالتزامات/الاشتراكات المسجلة
      const bills: BillHistoryInput[] = [];
      const bankTxns: BankTxn[] = txRows
        .filter((t) => t.is_expense && Number(t.amount) > 0)
        .map((t) => ({
          title: t.title ?? null,
          merchant_name: t.merchant_name ?? null,
          amount: Number(t.amount),
          created_at: t.created_at,
          txn_kind: "expense",
        }));
      const recurring = detectRecurringBills(bankTxns, [], now);
      for (const obl of (oblsRes.data ?? []) as Array<{ id: string; title: string; amount: number | null }>) {
        const base = Number(obl.amount);
        if (!obl.title || !(base > 0)) continue;
        const hit = txRows
          .filter((t) => t.is_expense && Number(t.amount) > 0 && ((t.title ?? "").includes(obl.title) || (t.merchant_name ?? "").includes(obl.title)))
          .sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at));
        if (hit.length >= 1) {
          bills.push({ id: obl.id, title: obl.title, currentAmount: Number(hit[0].amount), priorAmounts: [base] });
        }
      }
      for (const sub of (subsRes.data ?? []) as Array<{ id: string; title: string; amount: number | null }>) {
        const base = Number(sub.amount);
        if (!sub.title || !(base > 0)) continue;
        const hit = txRows
          .filter((t) => t.is_expense && Number(t.amount) > 0 && ((t.title ?? "").includes(sub.title) || (t.merchant_name ?? "").includes(sub.title)))
          .sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at));
        if (hit.length >= 1) {
          bills.push({ id: sub.id, title: sub.title, currentAmount: Number(hit[0].amount), priorAmounts: [base] });
        }
      }
      // أيضاً فحص التغييرات في الالتزامات المتكررة المكتشفة
      for (const r of recurring) {
        if (!bills.some((b) => b.title.toLowerCase() === r.merchant.toLowerCase())) {
          const matching = txRows
            .filter((t) => t.is_expense && Number(t.amount) > 0 && ((t.merchant_name ?? t.title ?? "").toLowerCase().includes(r.merchant.toLowerCase())))
            .sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at));
          if (matching.length >= 2) {
            bills.push({
              title: r.merchant,
              currentAmount: Number(matching[0].amount),
              priorAmounts: matching.slice(1).map((x) => Number(x.amount)),
            });
          }
        }
      }

      // مخزون بعمر دورة معروفة
      const stockItems: StockoutInputItem[] = ((invRes.data ?? []) as Array<{
        id: string;
        item_name: string;
        quantity: number | null;
        restock_mode?: string | null;
        restock_cycle_days?: number | null;
      }>).map((inv) => {
        const qty = Number(inv.quantity ?? 0);
        const cycle = Number(inv.restock_cycle_days ?? 0);
        return {
          id: inv.id,
          name: inv.item_name,
          quantity: qty,
          restockMode: inv.restock_mode ?? null,
          priorDaily: cycle > 0 && qty > 0 ? Math.max(0.1, qty / cycle) : undefined,
        };
      });

      const dismissedKeys = ((disRes.data ?? []) as Array<{ dedupe_key?: string | null }>)
        .map((d) => String(d.dedupe_key ?? "").trim())
        .filter(Boolean);

      const plan = planWeeklyDigest({
        now,
        timeZone: tz,
        sleepBed: uRow?.sleep_bed ?? null,
        sleepWake: uRow?.sleep_wake ?? null,
        capLeft,
        stockItems,
        bills,
        spending,
        recentIdeaWeeks,
        recentPredictionWeeks,
        recentAsks: sendRows,
        memories: (memRes.data ?? []) as MemoryNoteRow[],
        dismissedKeys,
      });

      if (plan.delegatedQuestion) delegated++;

      if (plan.messages.length === 0) {
        skipped++;
        continue;
      }

      let userSent = false;
      for (const msg of plan.messages) {
        const delivery = await push(uid, msg.title, msg.body);
        if (delivery === "sent") {
          await sb.from("zad_attention_sends").insert({
            user_id: uid,
            channel: `aware:${msg.channelKey}`,
            critical: false,
            topic: msg.kind,
            title: msg.title,
          });
          sent++;
          userSent = true;
        }
      }
      if (!userSent) skipped++;
    } catch (e) {
      console.error("[weekly_predict] user failed:", (e as Error).message);
      skipped++;
    }
  }

  return { users: ids.length, sent, skipped, delegated };
}

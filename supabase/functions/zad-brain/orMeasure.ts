// البند ١١: حكم قياس ZAD_LAYERED_SOLVE وZAD_HYBRID_MEMORY. دوال صافية (من غير شبكة ولا كتابة).
// العتبات هنا **مقترحة** وفي docs/agent/ENGINE_REFERENCE.md («Item 11 measurement»): المالك لازم يوافق عليها.
// الحكم مابيفتحش أي فلاج أبداً: بيرجع passed وreason بس، والتسجيل في zad_or_measurements.

import type { PlanCompare, RankCompare } from "./flagCompare.ts";

export type MeasureKind = "layered_solve" | "hybrid_memory";

export interface Verdict {
  kind: MeasureKind;
  n: number;
  households: number;
  passed: boolean;
  /** "ok" أو كود أول شرط وقع. */
  reason: string;
  detail: Record<string, unknown>;
}

// معيار المالك (٢٠٢٦-١٢-٠٧): دقة >= الأساس، زمن < 800ms، صفر أخطاء (fallback). باقي العتبات مقترحة.
export const THRESHOLDS = {
  layered: { minCases: 200, minHouseholds: 20, maxFallbackRate: 0, minItemsRatio: 0.95, maxP95Ms: 800, maxMs: 800 },
  hybrid: {
    minQueries: 300,
    minHouseholds: 20,
    minEmbeddingShare: 0.5,
    maxFallbackRate: 0,
    maxAvgHitsDropped: 1,
    minLabels: 100,
    maxWorseRate: 0.05,
  },
} as const;

const sum = (xs: number[]) => xs.reduce((s, x) => s + x, 0);
const round = (x: number) => Math.round(x * 1000) / 1000;

export function percentile(xs: number[], p: number): number {
  if (!xs.length) return 0;
  const s = [...xs].sort((a, b) => a - b);
  return s[Math.min(s.length - 1, Math.ceil(p * s.length) - 1)];
}

function verdict(kind: MeasureKind, n: number, households: number, checks: Array<[string, boolean]>, detail: Record<string, unknown>): Verdict {
  const failed = checks.find(([, ok]) => !ok);
  return { kind, n, households, passed: !failed, reason: failed ? failed[0] : "ok", detail };
}

/** الحل ذي الطبقات قصاد planOnBudget على نفس الميزانيات. أي ضروري اتخسر = رفض، مهما كان الباقي. */
export function judgeLayered(rows: ReadonlyArray<PlanCompare>, households: number): Verdict {
  const t = THRESHOLDS.layered;
  const n = rows.length;
  const essOld = sum(rows.map((r) => r.essentials[0]));
  const essNew = sum(rows.map((r) => r.essentials[1]));
  const itemsOld = sum(rows.map((r) => r.items[0]));
  const itemsNew = sum(rows.map((r) => r.items[1]));
  const fewer = rows.filter((r) => r.essentials[1] < r.essentials[0]).length;
  const fellBack = n ? rows.filter((r) => r.fellBack).length / n : 0;
  const ms = rows.map((r) => r.ms[1]);
  const detail = {
    essentialsOld: essOld, essentialsNew: essNew, itemsOld, itemsNew, casesWithFewerEssentials: fewer,
    fallbackRate: round(fellBack), p95Ms: round(percentile(ms, 0.95)), maxMs: round(Math.max(0, ...ms)),
  };
  return verdict("layered_solve", n, households, [
    ["not_enough_cases", n >= t.minCases],
    ["not_enough_households", households >= t.minHouseholds],
    ["essentials_regressed", fewer === 0 && essNew >= essOld],
    ["fallback_rate_high", fellBack <= t.maxFallbackRate],
    ["items_dropped", itemsNew >= itemsOld * t.minItemsRatio],
    ["p95_runtime_high", percentile(ms, 0.95) <= t.maxP95Ms],
    ["max_runtime_high", Math.max(0, ...ms) <= t.maxMs],
  ], detail);
}

export interface OwnerLabels {
  better: number;
  worse: number;
  same: number;
}

/**
 * الذاكرة الهجينة قصاد القديمة. من غير حقيقة أرضية مش بنقدر نقيس recall@k، فالحكم بيحتاج تقييم المالك على عينة
 * (better/worse/same بين الترتيبين) وعدّاد انحراف حارس الأرقام من إعادة تشغيل نفس الأسئلة (لازم صفر).
 * null في أي منهم = مش اتقاس = مش عدّى.
 */
export function judgeHybrid(
  rows: ReadonlyArray<RankCompare>,
  households: number,
  embedded: number,
  labels: OwnerLabels | null,
  numberGuardRegressions: number | null,
): Verdict {
  const t = THRESHOLDS.hybrid;
  const n = rows.length;
  const fellBack = n ? rows.filter((r) => r.fellBack).length / n : 0;
  const dropped = n ? sum(rows.map((r) => r.hitsDropped)) / n : 0;
  const nLabels = labels ? labels.better + labels.worse + labels.same : 0;
  const detail = {
    fallbackRate: round(fellBack), avgHitsDropped: round(dropped), embeddingShare: n ? round(embedded / n) : 0,
    orderDiffers: rows.filter((r) => r.orderDiffers).length, labels, numberGuardRegressions,
  };
  return verdict("hybrid_memory", n, households, [
    ["not_enough_queries", n >= t.minQueries],
    ["not_enough_households", households >= t.minHouseholds],
    ["embedding_coverage_low", n > 0 && embedded / n >= t.minEmbeddingShare],
    ["fallback_rate_high", fellBack <= t.maxFallbackRate],
    ["hits_dropped_high", dropped <= t.maxAvgHitsDropped],
    ["needs_owner_labels", nLabels >= t.minLabels],
    ["labels_worse_rate_high", nLabels > 0 && labels!.worse / nLabels <= t.maxWorseRate],
    ["labels_not_better", labels !== null && labels.better > labels.worse],
    ["number_guard_not_measured", numberGuardRegressions !== null],
    ["number_guard_regressed", numberGuardRegressions === 0],
  ], detail);
}

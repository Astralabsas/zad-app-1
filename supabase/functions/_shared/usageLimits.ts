// 6.1: Per-member & per-family hard/soft usage limits (behind `ZAD_HARD_LIMITS`, default OFF).
//
// Evaluates member + family usage totals from `zad_usage_ledger` against daily/monthly USD
// and call caps with soft warnings.
//
// Preserved Invariants:
//   1. Routine Spend Logging is ALWAYS 100% free and unmetered across App & Telegram bot.
//   2. Family Care / Medication Safety (medicines, doses, pharmacy radar, health/care plans,
//      emergencies) is ALWAYS exempt from usage hard limits.
//   3. Feature flag `ZAD_HARD_LIMITS` is OFF by default: when OFF, no request is hard-blocked.
//   4. Zero unredacted PII in logs or returned diagnostics.

import {
  classifyFamilyCare,
  type FamilyCareContext,
  type FamilyCareReason,
} from "./budgetGuard.ts";
import type { RpcClient } from "./usageLedger.ts";

export type Env = (name: string) => string | undefined;
const denoEnv: Env = (n) => Deno.env.get(n);

export const HARD_LIMITS_FLAG = "ZAD_HARD_LIMITS";
export const DEFAULT_SOFT_WARN_PCT = 80;

/** Flag is OFF by default; enabled only when explicitly set to "1" or "true". */
export function hardLimitsEnabled(env: Env = denoEnv): boolean {
  const raw = (env(HARD_LIMITS_FLAG) ?? "").trim().toLowerCase();
  return raw === "1" || raw === "true";
}

export type LimitScope = "member" | "family";
export type LimitDimension = "daily_usd" | "monthly_usd" | "daily_calls" | "monthly_calls";

export interface UsageSnapshot {
  dailyUsd: number;
  monthlyUsd: number;
  dailyCalls: number;
  monthlyCalls: number;
}

export interface UsageCapPolicy {
  enabled: boolean;
  dailyUsdCap?: number | null;
  monthlyUsdCap?: number | null;
  dailyCallsCap?: number | null;
  monthlyCallsCap?: number | null;
  /** Soft warning threshold percentage (1..100). Defaults to 80. */
  softWarnPct?: number | null;
}

export interface UsageLimitContext extends FamilyCareContext {
  /** Explicit flag indicating routine spend logging (always 100% free & unmetered). */
  routineSpendLogging?: boolean;
}

export interface UsageWarning {
  scope: LimitScope;
  dimension: LimitDimension;
  used: number;
  cap: number;
  pct: number;
}

export type UsageLimitStatus =
  | "exempt"
  | "flag_disabled"
  | "unlimited"
  | "ok"
  | "soft_warning"
  | "hard_limit_reached";

export type UsageExemptionReason = "routine_spend_free" | "family_care_safety";

export interface UsageLimitEvaluation {
  allowed: boolean;
  status: UsageLimitStatus;
  enforced: boolean;
  exemption: UsageExemptionReason | null;
  familyCareReason: FamilyCareReason | null;
  breachedScope: LimitScope | null;
  breachedDimension: LimitDimension | null;
  warnings: UsageWarning[];
  memberUsage: UsageSnapshot;
  familyUsage: UsageSnapshot | null;
}

export interface EvaluateUsageLimitsInput {
  memberUsage: UsageSnapshot;
  familyUsage?: UsageSnapshot | null;
  memberPolicy?: UsageCapPolicy | null;
  familyPolicy?: UsageCapPolicy | null;
  estimatedCostUsd?: number;
  estimatedCalls?: number;
  context?: UsageLimitContext | null;
  /** Override env flag directly (useful for callers that already resolved config). */
  flagEnabled?: boolean;
  env?: Env;
}

const ROUTINE_SPEND_FEATURES = new Set([
  "routine_spend",
  "routine_spend_logging",
  "spend_log",
  "log_expense",
  "log_transaction",
  "money_logged",
  "expense_log",
  "receipt_spend_log",
]);

const ROUTINE_SPEND_TOOLS = new Set([
  "log_transaction",
  "log_expense",
  "log_spend",
  "money.logged",
  "money.cash_spent",
]);

const MICRO = 1_000_000;
const toMicro = (n: number): number => Math.round(n * MICRO);
const fromMicro = (m: number): number => Math.round(m) / MICRO;

function safeNonNegative(n: unknown): number {
  const v = Number(n);
  return Number.isFinite(v) && v > 0 ? v : 0;
}

function safeCap(n: unknown): number | null {
  if (n === null || n === undefined) return null;
  const v = Number(n);
  return Number.isFinite(v) && v >= 0 ? v : null;
}

function normalizeSnapshot(raw?: UsageSnapshot | null): UsageSnapshot {
  return {
    dailyUsd: fromMicro(toMicro(safeNonNegative(raw?.dailyUsd))),
    monthlyUsd: fromMicro(toMicro(safeNonNegative(raw?.monthlyUsd))),
    dailyCalls: Math.floor(safeNonNegative(raw?.dailyCalls)),
    monthlyCalls: Math.floor(safeNonNegative(raw?.monthlyCalls)),
  };
}

/**
 * Returns true when the request is routine spend logging, which is ALWAYS 100% free
 * and unmetered across App & Telegram bot.
 */
export function isRoutineSpendLogging(ctx?: UsageLimitContext | null): boolean {
  if (!ctx) return false;
  if (ctx.routineSpendLogging === true) return true;
  const feat = typeof ctx.feature === "string" ? ctx.feature.trim().toLowerCase() : "";
  if (feat && ROUTINE_SPEND_FEATURES.has(feat)) return true;
  if (Array.isArray(ctx.tools) && ctx.tools.length > 0) {
    const cleaned = ctx.tools
      .map((t) => (typeof t === "string" ? t.trim().toLowerCase() : ""))
      .filter(Boolean);
    if (cleaned.length > 0 && cleaned.every((t) => ROUTINE_SPEND_TOOLS.has(t))) {
      return true;
    }
  }
  return false;
}

function evaluateSingleScope(
  scope: LimitScope,
  policy: UsageCapPolicy | null | undefined,
  usage: UsageSnapshot,
  estCostUsd: number,
  estCalls: number,
): {
  breached: LimitDimension | null;
  warnings: UsageWarning[];
} {
  if (!policy || policy.enabled !== true) {
    return { breached: null, warnings: [] };
  }

  const softPctRaw = Number(policy.softWarnPct);
  const softWarnPct = Number.isFinite(softPctRaw) && softPctRaw > 0 && softPctRaw <= 100
    ? softPctRaw
    : DEFAULT_SOFT_WARN_PCT;

  const warnings: UsageWarning[] = [];
  let breached: LimitDimension | null = null;

  const checkUsd = (dim: "daily_usd" | "monthly_usd", currentUsd: number, capUsd: number | null) => {
    if (capUsd === null) return;
    const projectedMicro = toMicro(currentUsd) + toMicro(estCostUsd);
    const capMicro = toMicro(capUsd);
    if (projectedMicro > capMicro && breached === null) {
      breached = dim;
    }
    if (capMicro > 0) {
      const pct = Math.round((projectedMicro / capMicro) * 10000) / 100;
      if (pct >= softWarnPct) {
        warnings.push({
          scope,
          dimension: dim,
          used: fromMicro(projectedMicro),
          cap: fromMicro(capMicro),
          pct,
        });
      }
    }
  };

  const checkCalls = (dim: "daily_calls" | "monthly_calls", currentCalls: number, capCalls: number | null) => {
    if (capCalls === null) return;
    const projected = currentCalls + estCalls;
    const capInt = Math.floor(capCalls);
    if (projected > capInt && breached === null) {
      breached = dim;
    }
    if (capInt > 0) {
      const pct = Math.round((projected / capInt) * 10000) / 100;
      if (pct >= softWarnPct) {
        warnings.push({
          scope,
          dimension: dim,
          used: projected,
          cap: capInt,
          pct,
        });
      }
    }
  };

  checkUsd("daily_usd", usage.dailyUsd, safeCap(policy.dailyUsdCap));
  checkUsd("monthly_usd", usage.monthlyUsd, safeCap(policy.monthlyUsdCap));
  checkCalls("daily_calls", usage.dailyCalls, safeCap(policy.dailyCallsCap));
  checkCalls("monthly_calls", usage.monthlyCalls, safeCap(policy.monthlyCallsCap));

  return { breached, warnings };
}

/**
 * Pure deterministic usage-limit evaluator.
 * - Routine spend logging -> ALWAYS allowed (`exempt: routine_spend_free`).
 * - Family Care / Medication Safety -> ALWAYS allowed (`exempt: family_care_safety`).
 * - When `ZAD_HARD_LIMITS` is OFF -> never hard-blocks (`status: flag_disabled`).
 * - When `ZAD_HARD_LIMITS` is ON -> enforces member & family hard caps and emits soft warnings.
 */
export function evaluateUsageLimits(input: EvaluateUsageLimitsInput): UsageLimitEvaluation {
  const memberUsage = normalizeSnapshot(input.memberUsage);
  const familyUsage = input.familyUsage ? normalizeSnapshot(input.familyUsage) : null;
  const estCostUsd = fromMicro(toMicro(safeNonNegative(input.estimatedCostUsd)));
  const estCalls = Math.floor(
    input.estimatedCalls === undefined ? 1 : safeNonNegative(input.estimatedCalls),
  );

  // Invariant 1: 100% free unmetered routine spend logging
  if (isRoutineSpendLogging(input.context)) {
    return {
      allowed: true,
      status: "exempt",
      enforced: false,
      exemption: "routine_spend_free",
      familyCareReason: null,
      breachedScope: null,
      breachedDimension: null,
      warnings: [],
      memberUsage,
      familyUsage,
    };
  }

  // Invariant 2: Family Care & Medication Safety exemption
  const care = classifyFamilyCare(input.context);
  if (care.exempt) {
    return {
      allowed: true,
      status: "exempt",
      enforced: false,
      exemption: "family_care_safety",
      familyCareReason: care.reason,
      breachedScope: null,
      breachedDimension: null,
      warnings: [],
      memberUsage,
      familyUsage,
    };
  }

  const enabled = input.flagEnabled !== undefined
    ? Boolean(input.flagEnabled)
    : hardLimitsEnabled(input.env ?? denoEnv);

  const memberEval = evaluateSingleScope("member", input.memberPolicy, memberUsage, estCostUsd, estCalls);
  const familyEval = familyUsage
    ? evaluateSingleScope("family", input.familyPolicy, familyUsage, estCostUsd, estCalls)
    : { breached: null, warnings: [] };

  const warnings = [...memberEval.warnings, ...familyEval.warnings];

  if (!enabled) {
    return {
      allowed: true,
      status: "flag_disabled",
      enforced: false,
      exemption: null,
      familyCareReason: null,
      breachedScope: null,
      breachedDimension: null,
      warnings,
      memberUsage,
      familyUsage,
    };
  }

  const anyPolicyActive = input.memberPolicy?.enabled === true || input.familyPolicy?.enabled === true;
  if (!anyPolicyActive) {
    return {
      allowed: true,
      status: "unlimited",
      enforced: true,
      exemption: null,
      familyCareReason: null,
      breachedScope: null,
      breachedDimension: null,
      warnings: [],
      memberUsage,
      familyUsage,
    };
  }

  if (memberEval.breached !== null) {
    return {
      allowed: false,
      status: "hard_limit_reached",
      enforced: true,
      exemption: null,
      familyCareReason: null,
      breachedScope: "member",
      breachedDimension: memberEval.breached,
      warnings,
      memberUsage,
      familyUsage,
    };
  }

  if (familyEval.breached !== null) {
    return {
      allowed: false,
      status: "hard_limit_reached",
      enforced: true,
      exemption: null,
      familyCareReason: null,
      breachedScope: "family",
      breachedDimension: familyEval.breached,
      warnings,
      memberUsage,
      familyUsage,
    };
  }

  return {
    allowed: true,
    status: warnings.length > 0 ? "soft_warning" : "ok",
    enforced: true,
    exemption: null,
    familyCareReason: null,
    breachedScope: null,
    breachedDimension: null,
    warnings,
    memberUsage,
    familyUsage,
  };
}

export interface CheckMemberLimitRpcParams {
  userId: string;
  familyId?: string | null;
  estimatedCostUsd?: number;
  context?: UsageLimitContext | null;
  nowIso?: string;
  env?: Env;
}

export interface CheckMemberLimitRpcResult {
  allowed: boolean;
  status: UsageLimitStatus | "rpc_error";
  exemption: UsageExemptionReason | null;
  breachedScope: LimitScope | null;
  breachedDimension: LimitDimension | null;
  warnings: Array<{ scope: LimitScope; dimension: LimitDimension }>;
}

/**
 * RPC wrapper calling `public.zad_check_member_limit`.
 * Short-circuits locally for routine spend logging, Family Care safety, and disabled flag.
 * Fails open only when flag is OFF; fails closed when flag is ON and RPC errors (never logs PII).
 */
export async function checkMemberLimitRpc(
  sb: RpcClient,
  params: CheckMemberLimitRpcParams,
): Promise<CheckMemberLimitRpcResult> {
  if (isRoutineSpendLogging(params.context)) {
    return {
      allowed: true,
      status: "exempt",
      exemption: "routine_spend_free",
      breachedScope: null,
      breachedDimension: null,
      warnings: [],
    };
  }

  const care = classifyFamilyCare(params.context);
  if (care.exempt) {
    return {
      allowed: true,
      status: "exempt",
      exemption: "family_care_safety",
      breachedScope: null,
      breachedDimension: null,
      warnings: [],
    };
  }

  if (!hardLimitsEnabled(params.env ?? denoEnv)) {
    return {
      allowed: true,
      status: "flag_disabled",
      exemption: null,
      breachedScope: null,
      breachedDimension: null,
      warnings: [],
    };
  }

  try {
    const res = await sb.rpc("zad_check_member_limit", {
      p_user: params.userId,
      p_family_id: params.familyId ?? null,
      p_estimated_cost_usd: fromMicro(toMicro(safeNonNegative(params.estimatedCostUsd))),
      p_feature: params.context?.feature ?? null,
      p_is_routine_spend: false,
      ...(params.nowIso ? { p_now: params.nowIso } : {}),
    });

    if (res?.error || !res?.data || typeof res.data !== "object") {
      return {
        allowed: false,
        status: "rpc_error",
        exemption: null,
        breachedScope: null,
        breachedDimension: null,
        warnings: [],
      };
    }

    const d = res.data as Record<string, unknown>;
    const rawWarnings = Array.isArray(d.warnings) ? d.warnings : [];
    const warnings = rawWarnings
      .filter((w): w is { scope: LimitScope; dimension: LimitDimension } =>
        Boolean(w && typeof w === "object" && "scope" in w && "dimension" in w)
      );

    return {
      allowed: d.allowed === true,
      status: typeof d.status === "string" ? (d.status as UsageLimitStatus) : "ok",
      exemption: d.exemption === "routine_spend_free" || d.exemption === "family_care_safety"
        ? d.exemption
        : null,
      breachedScope: d.breached_scope === "member" || d.breached_scope === "family"
        ? d.breached_scope
        : null,
      breachedDimension:
        d.breached_dimension === "daily_usd" ||
          d.breached_dimension === "monthly_usd" ||
          d.breached_dimension === "daily_calls" ||
          d.breached_dimension === "monthly_calls"
          ? d.breached_dimension
          : null,
      warnings,
    };
  } catch {
    return {
      allowed: false,
      status: "rpc_error",
      exemption: null,
      breachedScope: null,
      breachedDimension: null,
      warnings: [],
    };
  }
}

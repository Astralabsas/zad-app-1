// 7.6: Opt-In Routine Delegation Evaluator & One Door Intent Mapper
// (behind `ZAD_ROUTINE_DELEGATION`, default OFF).
//
// Evaluates opt-in recurring household routine rules (`zad_routine_delegations`):
//   - recurring_staple / pantry_restock -> One Door `shopping.added`
//   - scheduled_reminder / chore_nudge  -> One Door `appointment.added`
//   - bill_check                        -> One Door `obligation.added` / `obligation.updated`
//
// Strict Safety Invariants:
//   1. Flag `ZAD_ROUTINE_DELEGATION` is OFF by default.
//   2. Strictly enforces `rule.revokedAt === null && rule.enabled === true`.
//   3. Blocks minors/children on restricted money/bills/health/pharmacy scopes.
//   4. NEVER bypasses confirmation when `rule.requiresConfirm === true`.
//   5. Every write maps to a canonical `zad_commit_intent` One Door payload with a
//      deterministic `<= 100` char `client_event_id` (zero direct table writes).

import type { RpcClient } from "./usageLedger.ts";

export type Env = (name: string) => string | undefined;
const denoEnv: Env = (n) => Deno.env.get(n);

export const ROUTINE_DELEGATION_FLAG = "ZAD_ROUTINE_DELEGATION";

/** Flag is OFF by default; enabled only when explicitly set to "1" or "true". */
export function routineDelegationEnabled(env: Env = denoEnv): boolean {
  const raw = (env(ROUTINE_DELEGATION_FLAG) ?? "").trim().toLowerCase();
  return raw === "1" || raw === "true";
}

export type RoutineRuleKind =
  | "recurring_staple"
  | "scheduled_reminder"
  | "bill_check"
  | "pantry_restock"
  | "chore_nudge";

export type RoutineScope =
  | "pantry"
  | "shopping"
  | "reminders"
  | "chores"
  | "money"
  | "bills"
  | "health"
  | "pharmacy";

export type RoutineOneDoorIntentKind =
  | "shopping.added"
  | "appointment.added"
  | "obligation.added"
  | "obligation.updated";

export const RESTRICTED_ROUTINE_SCOPES: ReadonlySet<RoutineScope> = new Set([
  "money",
  "bills",
  "health",
  "pharmacy",
]);

export function isRestrictedRoutineScope(scope: string): boolean {
  return RESTRICTED_ROUTINE_SCOPES.has(scope.trim().toLowerCase() as RoutineScope);
}

export interface RoutineRule {
  id: string;
  userId: string;
  familyId?: string | null;
  ruleKind: RoutineRuleKind;
  scope: RoutineScope;
  title: string;
  scheduleCron?: string | null;
  config: Record<string, unknown>;
  requiresConfirm: boolean;
  enabled: boolean;
  revokedAt: string | null;
}

export interface RoutineActor {
  userId: string;
  role?: string | null;
  memberKind?: string | null;
  isMinor?: boolean;
}

export interface RoutineConfirmation {
  confirmed: boolean;
  confirmedBy?: string;
  confirmedAt?: string;
}

export interface OneDoorCommitIntent {
  user_id: string;
  kind: RoutineOneDoorIntentKind;
  client_event_id: string;
  source: "cron" | "manual";
  payload: Record<string, unknown>;
}

export type RoutineDecision = "ready_to_commit" | "needs_confirmation" | "blocked";

export type RoutineBlockReason =
  | "flag_disabled"
  | "rule_revoked"
  | "rule_disabled"
  | "minor_restricted_scope"
  | "invalid_rule_config";

export interface RoutineEvaluationResult {
  decision: RoutineDecision;
  reason: "ok" | "confirmation_required" | RoutineBlockReason;
  commitIntent: OneDoorCommitIntent | null;
  confirmPromptAr: string | null;
  confirmPromptEn: string | null;
}

export interface EvaluateRoutineInput {
  rule: RoutineRule;
  actor: RoutineActor;
  /** Deterministic scheduling window key (e.g. "2026-12-18" or "2026-W51") for idempotency. */
  windowKey: string;
  confirmation?: RoutineConfirmation | null;
  flagEnabled?: boolean;
  env?: Env;
}

/** Returns true when actor is a minor/child/teen. */
export function isMinorActor(actor: RoutineActor): boolean {
  if (actor.isMinor === true) return true;
  const role = String(actor.role ?? "").trim().toLowerCase();
  const kind = String(actor.memberKind ?? "").trim().toLowerCase();
  return role === "child" || kind === "child" || kind === "teen";
}

function cleanStr(v: unknown, maxLen = 120): string {
  return String(v ?? "").replace(/[\r\n\t]+/g, " ").trim().slice(0, maxLen);
}

function buildClientEventId(ruleId: string, windowKey: string): string {
  const safeRule = ruleId.replace(/[^A-Za-z0-9_-]/g, "").slice(0, 40) || "rule";
  const safeWin = windowKey.replace(/[^A-Za-z0-9:_-]/g, "").slice(0, 40) || "win";
  return `routine:${safeRule}:${safeWin}`.slice(0, 100);
}

/**
 * Maps a routine rule into a canonical One Door `zad_commit_intent` payload.
 * Returns null if required rule config fields are invalid/missing.
 */
export function buildRoutineCommitIntent(
  rule: RoutineRule,
  windowKey: string,
  confirmedByUser: boolean,
): OneDoorCommitIntent | null {
  const clientEventId = buildClientEventId(rule.id, windowKey);
  const source: "cron" | "manual" = confirmedByUser ? "manual" : "cron";
  const cfg = rule.config ?? {};

  if (rule.ruleKind === "recurring_staple" || rule.ruleKind === "pantry_restock") {
    const itemName = cleanStr(cfg.item_name ?? cfg.itemName ?? rule.title, 120);
    if (itemName.length < 2) return null;
    const rawQty = Number(cfg.quantity ?? 1);
    const quantity = Number.isFinite(rawQty) && rawQty > 0 ? Math.min(999, rawQty) : 1;
    const payload: Record<string, unknown> = {
      item_name: itemName,
      quantity,
      routine_rule_id: rule.id,
      ...(typeof cfg.unit === "string" && cfg.unit.trim() ? { unit: cleanStr(cfg.unit, 24) } : {}),
      ...(typeof cfg.store === "string" && cfg.store.trim() ? { store: cleanStr(cfg.store, 60) } : {}),
      ...(rule.familyId ? { family_id: rule.familyId } : {}),
    };
    return {
      user_id: rule.userId,
      kind: "shopping.added",
      client_event_id: clientEventId,
      source,
      payload,
    };
  }

  if (rule.ruleKind === "scheduled_reminder" || rule.ruleKind === "chore_nudge") {
    const title = cleanStr(cfg.title ?? rule.title, 140);
    const startsAt = cleanStr(cfg.starts_at ?? cfg.startsAt ?? "", 64);
    if (title.length < 2 || !startsAt || Number.isNaN(Date.parse(startsAt))) return null;
    const recurrence = cleanStr(cfg.recurrence ?? "once", 24) || "once";
    const payload: Record<string, unknown> = {
      title,
      starts_at: startsAt,
      recurrence,
      routine_rule_id: rule.id,
      ...(rule.familyId ? { family_id: rule.familyId } : {}),
    };
    return {
      user_id: rule.userId,
      kind: "appointment.added",
      client_event_id: clientEventId,
      source,
      payload,
    };
  }

  if (rule.ruleKind === "bill_check") {
    const name = cleanStr(cfg.name ?? rule.title, 120);
    const amount = Number(cfg.amount);
    if (name.length < 2 || !Number.isFinite(amount) || amount < 0) return null;
    const obligationId = typeof cfg.obligation_id === "string" ? cfg.obligation_id.trim() : "";
    if (obligationId) {
      return {
        user_id: rule.userId,
        kind: "obligation.updated",
        client_event_id: clientEventId,
        source,
        payload: {
          item_id: obligationId,
          patch: {
            amount,
            ...(typeof cfg.due_day === "number" ? { due_day: Math.min(31, Math.max(1, Math.floor(cfg.due_day))) } : {}),
          },
          routine_rule_id: rule.id,
        },
      };
    }
    return {
      user_id: rule.userId,
      kind: "obligation.added",
      client_event_id: clientEventId,
      source,
      payload: {
        name,
        amount,
        ...(typeof cfg.due_day === "number" ? { due_day: Math.min(31, Math.max(1, Math.floor(cfg.due_day))) } : {}),
        routine_rule_id: rule.id,
      },
    };
  }

  return null;
}

/**
 * Pure evaluator for an opt-in routine delegation rule.
 * Enforces:
 *   1. `ZAD_ROUTINE_DELEGATION` flag (default OFF)
 *   2. `rule.revokedAt === null && rule.enabled === true`
 *   3. Minor/child block on `money`, `bills`, `health`, `pharmacy` scopes
 *   4. Confirmation gate: NEVER bypasses confirmation when `rule.requiresConfirm === true`
 *   5. One Door `zad_commit_intent` payload generation
 */
export function evaluateRoutineDelegation(input: EvaluateRoutineInput): RoutineEvaluationResult {
  const enabled = input.flagEnabled !== undefined
    ? Boolean(input.flagEnabled)
    : routineDelegationEnabled(input.env ?? denoEnv);

  if (!enabled) {
    return {
      decision: "blocked",
      reason: "flag_disabled",
      commitIntent: null,
      confirmPromptAr: null,
      confirmPromptEn: null,
    };
  }

  const { rule, actor } = input;

  if (rule.revokedAt !== null && rule.revokedAt !== undefined && String(rule.revokedAt).trim() !== "") {
    return {
      decision: "blocked",
      reason: "rule_revoked",
      commitIntent: null,
      confirmPromptAr: null,
      confirmPromptEn: null,
    };
  }

  if (rule.enabled !== true) {
    return {
      decision: "blocked",
      reason: "rule_disabled",
      commitIntent: null,
      confirmPromptAr: null,
      confirmPromptEn: null,
    };
  }

  if (isMinorActor(actor) && isRestrictedRoutineScope(rule.scope)) {
    return {
      decision: "blocked",
      reason: "minor_restricted_scope",
      commitIntent: null,
      confirmPromptAr: null,
      confirmPromptEn: null,
    };
  }

  const confirmedByUser = input.confirmation?.confirmed === true;
  const commitIntent = buildRoutineCommitIntent(rule, input.windowKey, confirmedByUser);
  if (!commitIntent) {
    return {
      decision: "blocked",
      reason: "invalid_rule_config",
      commitIntent: null,
      confirmPromptAr: null,
      confirmPromptEn: null,
    };
  }

  if (rule.requiresConfirm === true && !confirmedByUser) {
    const label = cleanStr(rule.title, 80);
    return {
      decision: "needs_confirmation",
      reason: "confirmation_required",
      commitIntent,
      confirmPromptAr: `هل أؤكد تنفيذ الروتين «${label}» الآن؟`,
      confirmPromptEn: `Confirm running routine "${label}" now?`,
    };
  }

  return {
    decision: "ready_to_commit",
    reason: "ok",
    commitIntent,
    confirmPromptAr: null,
    confirmPromptEn: null,
  };
}

/** Pure instant-revoke helper: returns an updated rule with `enabled=false, revokedAt=nowIso`. */
export function revokeRoutineRule(rule: RoutineRule, nowIso = new Date().toISOString()): RoutineRule {
  return {
    ...rule,
    enabled: false,
    revokedAt: rule.revokedAt ?? nowIso,
  };
}

export interface ExecuteRoutineResult {
  committed: boolean;
  evaluation: RoutineEvaluationResult;
  duplicate?: boolean;
  rowId?: string | null;
  rpcError?: string;
}

/**
 * Evaluates and commits an eligible routine action strictly through One Door (`zad_commit_intent`).
 * Never writes directly to any domain table, and never commits if blocked or awaiting confirmation.
 */
export async function executeRoutineDelegation(
  sb: RpcClient,
  input: EvaluateRoutineInput,
): Promise<ExecuteRoutineResult> {
  const evaluation = evaluateRoutineDelegation(input);
  if (evaluation.decision !== "ready_to_commit" || !evaluation.commitIntent) {
    return { committed: false, evaluation };
  }

  try {
    const res = await sb.rpc("zad_commit_intent", { p_intent: evaluation.commitIntent });
    if (res?.error) {
      return {
        committed: false,
        evaluation,
        rpcError: String(res.error.message ?? "rpc_error"),
      };
    }
    const data = (res?.data ?? {}) as Record<string, unknown>;
    if (data.ok !== true) {
      return {
        committed: false,
        evaluation,
        rpcError: String(data.reason ?? "refused"),
      };
    }
    return {
      committed: true,
      evaluation,
      duplicate: data.duplicate === true,
      rowId: typeof data.row_id === "string" ? data.row_id : null,
    };
  } catch {
    return { committed: false, evaluation, rpcError: "rpc_exception" };
  }
}

/** Calls `public.zad_revoke_routine_delegation` for instant atomic revocation. */
export async function revokeRoutineRuleRpc(
  sb: RpcClient,
  ruleId: string,
): Promise<{ ok: boolean; revokedAt: string | null; reason?: string }> {
  try {
    const res = await sb.rpc("zad_revoke_routine_delegation", { p_rule_id: ruleId });
    if (res?.error) {
      return { ok: false, revokedAt: null, reason: String(res.error.message ?? "rpc_error") };
    }
    const data = (res?.data ?? {}) as Record<string, unknown>;
    if (data.ok !== true) {
      return { ok: false, revokedAt: null, reason: String(data.reason ?? "revoke_failed") };
    }
    return {
      ok: true,
      revokedAt: typeof data.revoked_at === "string" ? data.revoked_at : null,
    };
  } catch {
    return { ok: false, revokedAt: null, reason: "rpc_exception" };
  }
}

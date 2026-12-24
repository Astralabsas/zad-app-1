// zad-brain/budgetGuard.ts — Re-exports shared Google credit budgetGuard + zad-brain turn helpers.
// Keeps zad-brain, _shared/voiceChain, and zad-core-intelligence on one single source of truth.

export * from "../_shared/budgetGuard.ts";

import {
  authorizeGoogleSpend,
  type BudgetGuardResult,
  type BudgetStore,
  classifyFamilyCare,
  estimateLlmCostUsd,
  type FamilyCareContext,
  type RewardedAdGateInput,
} from "../_shared/budgetGuard.ts";

export interface BrainBudgetContext {
  store: BudgetStore | null;
  adGate?: RewardedAdGateInput | null;
  /** Optional hook notified whenever `google_llm_emergency` is evaluated (telemetry / tests). */
  onDecision?: (result: BudgetGuardResult) => void;
  /** Set by callModel when a backup model (Groq) answered a call of this turn. */
  backupModel?: boolean;
}

type BudgetStoreAls = {
  run<T>(ctx: BrainBudgetContext, fn: () => T): T;
  getStore(): BrainBudgetContext | undefined;
};

let budgetAls: BudgetStoreAls | null = null;
try {
  const { AsyncLocalStorage } = await import("node:async_hooks");
  budgetAls = new AsyncLocalStorage<BrainBudgetContext>();
} catch {
  budgetAls = null;
}

/** Runs `fn` with per-request Google budget guard context (same AsyncLocalStorage pattern as `inLane` / `withUsageLedger`). */
export function withBudgetGuard<T>(ctx: BrainBudgetContext, fn: () => T): T {
  return budgetAls ? budgetAls.run(ctx, fn) : fn();
}

/** Current turn's Google budget guard context, if any. */
export function currentBudgetGuard(): BrainBudgetContext | undefined {
  return budgetAls?.getStore();
}

export type TurnLike = {
  role: string;
  text?: string;
  toolCalls?: Array<{ name: string }>;
};

/**
 * Extracts Family Care signals from a zad-brain conversation turn (user/assistant text
 * and actually-invoked/forced tool names, merged with any explicit caller context).
 * Deliberately does NOT scan the full available tool catalog.
 */
export function familyCareFromHistory(
  history: readonly TurnLike[],
  forceTool?: string,
  explicit?: FamilyCareContext | null,
): FamilyCareContext {
  const texts: string[] = [];
  if (explicit?.text) texts.push(explicit.text);
  const tools: string[] = [...(explicit?.tools ?? [])];
  if (forceTool) tools.push(forceTool);

  for (const turn of history) {
    if ((turn.role === "user" || turn.role === "assistant") && turn.text) {
      texts.push(turn.text);
    }
    if (turn.role === "assistant" && Array.isArray(turn.toolCalls)) {
      for (const tc of turn.toolCalls) {
        if (tc?.name) tools.push(tc.name);
      }
    }
  }

  return {
    feature: explicit?.feature,
    familyCare: explicit?.familyCare,
    text: texts.join("\n"),
    tools,
  };
}

/**
 * Guards any paid `google_llm_emergency` call in zad-brain:
 *   - Auto-detects Family Care exemption from turn history / invoked tools / explicit context.
 *   - Enforces Rewarded Ad gate for non-exempt free-tier users.
 *   - Atomically enforces the monthly bucket, household and $9.00 global caps.
 *   - Fails closed when context or store is missing or throws.
 */
export async function guardEmergencyLlmCall(opts: {
  history: readonly TurnLike[];
  forceTool?: string;
  systemChars?: number;
  maxTokens?: number;
  costUsd?: number;
  ctx?: BrainBudgetContext | null;
  /** Count and cap the spend without the Rewarded Ad gate (the streamed first call never had it). */
  skipAdGate?: boolean;
}): Promise<BudgetGuardResult> {
  const ctx = opts.ctx ?? currentBudgetGuard();
  const familyCare = familyCareFromHistory(opts.history, opts.forceTool, ctx?.adGate?.familyCare);
  const adGate: RewardedAdGateInput = {
    tier: ctx?.adGate?.tier ?? "free",
    isPaidSubscriber: ctx?.adGate?.isPaidSubscriber ?? false,
    hasRewardedAdCredit: ctx?.adGate?.hasRewardedAdCredit ?? false,
    familyCare,
  };

  // Sanity check classification (pure, zero side effects)
  classifyFamilyCare(familyCare);

  const historyChars = opts.history.reduce((n, t) => n + (t.text?.length ?? 0), 0);
  const costUsd = opts.costUsd ?? estimateLlmCostUsd((opts.systemChars ?? 0) + historyChars, opts.maxTokens);

  const decision = await authorizeGoogleSpend(ctx?.store ?? null, {
    bucket: "google_llm_emergency",
    costUsd,
    ...(opts.skipAdGate ? {} : { adGate }),
  });
  ctx?.onDecision?.(decision);
  return decision;
}

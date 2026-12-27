// zad-brain/budgetGuard.ts — Re-exports shared Google credit budgetGuard + zad-brain turn helpers.
// Keeps zad-brain, _shared/voiceChain, and zad-core-intelligence on one single source of truth.

export * from "../_shared/budgetGuard.ts";

import {
  authorizeGoogleSpend,
  type BudgetGuardResult,
  type BudgetStore,
  checkRewardedAdGate,
  estimateLlmCostUsd,
  type FamilyCareContext,
  GOOGLE_BUCKET_CAPS_USD,
  type RewardedAdGateInput,
} from "../_shared/budgetGuard.ts";

export interface BrainBudgetContext {
  store: BudgetStore | null;
  adGate?: RewardedAdGateInput | null;
  /** Optional hook notified whenever `google_llm_emergency` is evaluated (telemetry / tests). */
  onDecision?: (result: BudgetGuardResult) => void;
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
 * How much of the month's chat money each kind of message may reach. The paid key is the main brain, so a free account gets it
 * for the messages the app promises, with no ad first (an ad adds messages, not a better brain). What free accounts cannot
 * reach stays for subscribers, a watched ad and family care, and the last tenth for sugar and insulin text, which may go to
 * no other model. Past its share a message is answered by the backup model.
 */
const CHAT_SHARE = { free: 0.75, first: 0.9, noOtherModel: 1 } as const;

/**
 * Guards any paid `google_llm_emergency` call in zad-brain:
 *   - Auto-detects family care from turn history / invoked tools / explicit context.
 *   - Atomically enforces the message's share of the $4.00 bucket cap (CHAT_SHARE) AND the $38.50 global cap.
 *   - Fails closed when context or store is missing or throws.
 */
export async function guardEmergencyLlmCall(opts: {
  history: readonly TurnLike[];
  forceTool?: string;
  systemChars?: number;
  maxTokens?: number;
  costUsd?: number;
  /** Sugar and insulin text may go to no other model, so the last tenth of the bucket is kept for it. */
  noOtherModel?: boolean;
  ctx?: BrainBudgetContext | null;
}): Promise<BudgetGuardResult> {
  const ctx = opts.ctx ?? currentBudgetGuard();
  const familyCare = familyCareFromHistory(opts.history, opts.forceTool, ctx?.adGate?.familyCare);
  const adGate: RewardedAdGateInput = {
    tier: ctx?.adGate?.tier ?? "free",
    isPaidSubscriber: ctx?.adGate?.isPaidSubscriber ?? false,
    hasRewardedAdCredit: ctx?.adGate?.hasRewardedAdCredit ?? false,
    familyCare,
  };

  const first = checkRewardedAdGate(adGate).allowed;
  const historyChars = opts.history.reduce((n, t) => n + (t.text?.length ?? 0), 0);
  const costUsd = opts.costUsd ?? estimateLlmCostUsd((opts.systemChars ?? 0) + historyChars, opts.maxTokens);

  const decision = await authorizeGoogleSpend(ctx?.store ?? null, {
    bucket: "google_llm_emergency",
    costUsd,
    ...(first && { adGate }),
    bucketCapUsd: GOOGLE_BUCKET_CAPS_USD.google_llm_emergency * CHAT_SHARE[opts.noOtherModel ? "noOtherModel" : first ? "first" : "free"],
  });
  ctx?.onDecision?.(decision);
  return decision;
}

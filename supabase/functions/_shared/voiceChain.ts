// voiceChain.ts — one ordered TTS provider chain for the app voice and Telegram voice (plans 1.16, 1.17).
// A provider that answers 429 sleeps until its reset (Retry-After, else 1h); 5xx sleeps 5 min; the next
// provider speaks. State lives in zad_voice_provider_state so every edge instance sees it.
// Providers today: gemini_paid, gemini_free, azure. Free HF Spaces join only once they exist in main code.

import {
  authorizeGoogleSpend,
  type BudgetGuardResult,
  type BudgetStore,
  type GoogleBudgetBucket,
  type RewardedAdGateInput,
} from "./budgetGuard.ts";

export const QUOTA_COOLDOWN_MS = 60 * 60_000;
export const SERVER_COOLDOWN_MS = 5 * 60_000;
/** The account itself is refused (bad key, terms not accepted): every next call fails the same way until a person acts. */
export const REFUSED_COOLDOWN_MS = 12 * 60 * 60_000;
export const accountRefused = (r: { ok: boolean; status?: number | null; error?: string }): boolean => !r.ok && (
  r.status === 401 || r.status === 403 || /^model_(terms|permission)_/.test(r.error ?? ""));

export type StepResult<T> = { ok: true; value: T } | { ok: false; status: number | null; retryAfterSec?: number; error?: string };
export interface ChainStep<T> {
  id: string;
  run: () => Promise<StepResult<T>>;
  /** Optional Google paid budget bucket to authorize before invoking this step (defaults to "google_tts_paid" for id === "gemini_paid"). */
  budgetBucket?: GoogleBudgetBucket;
  /** Optional estimated USD cost for this step. */
  costUsd?: number;
}
export interface VoiceBudgetGuard {
  store: BudgetStore | null;
  adGate?: RewardedAdGateInput | null;
  costUsd?: number;
  /** Optional hook notified when a paid TTS step is skipped by budgetGuard. */
  onDenied?: (stepId: string, result: BudgetGuardResult) => void;
}
export interface VoiceChainStore {
  /** provider id -> cooled_until (epoch ms) */
  cooledUntil(): Promise<Map<string, number>>;
  record(id: string, ok: boolean, cooledUntilMs: number | null, error?: string): Promise<void>;
}

/** Minimal supabase-js shape, so tests need no client. */
// deno-lint-ignore no-explicit-any
export function pgVoiceChainStore(sb: { from: (t: string) => any }): VoiceChainStore {
  const T = "zad_voice_provider_state";
  return {
    async cooledUntil() {
      const out = new Map<string, number>();
      try {
        const { data } = await sb.from(T).select("provider,cooled_until");
        for (const r of data ?? []) if (r.cooled_until) out.set(r.provider, Date.parse(r.cooled_until));
      } catch { /* no state = no cooldown */ }
      return out;
    },
    async record(id, ok, cooledUntilMs, error) {
      try {
        const { data } = await sb.from(T).select("ok_count,fail_count").eq("provider", id).maybeSingle();
        await sb.from(T).upsert({
          provider: id,
          cooled_until: cooledUntilMs ? new Date(cooledUntilMs).toISOString() : null,
          last_error: ok ? null : (error ?? null),
          ok_count: (data?.ok_count ?? 0) + (ok ? 1 : 0),
          fail_count: (data?.fail_count ?? 0) + (ok ? 0 : 1),
          updated_at: new Date().toISOString(),
        });
      } catch { /* state is best effort; voice must not break on it */ }
    },
  };
}

/** Which 429/5xx among a Gemini pool's attempt statuses decides the cooldown (429 wins). */
export function worstStatus(statuses: Array<number | null | undefined>): number | null {
  if (statuses.includes(429)) return 429;
  return statuses.find((s) => typeof s === "number" && s >= 500) ?? null;
}

/**
 * First provider (in order, not cooling) that speaks; null = none, caller falls back to text.
 * [missed] collects `id:reason` for every step that did not speak, including the ones never called.
 */
export async function runVoiceChain<T>(
  steps: ChainStep<T>[],
  store: VoiceChainStore | null,
  now: () => number = Date.now,
  budget?: VoiceBudgetGuard | null,
  missed: string[] = [],
): Promise<{ id: string; value: T } | null> {
  const cooled = store ? await store.cooledUntil() : new Map<string, number>();
  for (const s of steps) {
    if ((cooled.get(s.id) ?? 0) > now()) {
      missed.push(`${s.id}:resting`);
      continue;
    }
    const bucket = s.budgetBucket ?? (s.id === "gemini_paid" ? "google_tts_paid" : undefined);
    if (bucket && budget !== undefined && budget !== null) {
      const decision = await authorizeGoogleSpend(budget.store, {
        bucket,
        costUsd: s.costUsd ?? budget.costUsd,
        adGate: budget.adGate,
      });
      if (!decision.allowed) {
        budget.onDenied?.(s.id, decision);
        missed.push(`${s.id}:${decision.reason}`);
        continue;
      }
    }
    let r: StepResult<T>;
    try { r = await s.run(); } catch (e) { r = { ok: false, status: null, error: String((e as Error)?.name ?? e) }; }
    if (r.ok) {
      await store?.record(s.id, true, null);
      return { id: s.id, value: r.value };
    }
    const until = r.status === 429 ? now() + (r.retryAfterSec ? r.retryAfterSec * 1000 : QUOTA_COOLDOWN_MS)
      : r.status !== null && r.status >= 500 ? now() + SERVER_COOLDOWN_MS
      : accountRefused(r) ? now() + REFUSED_COOLDOWN_MS : null;
    const why = r.error ?? (r.status === null ? "threw" : `http_${r.status}`);
    missed.push(`${s.id}:${why}`);
    await store?.record(s.id, false, until, why);
  }
  return null;
}

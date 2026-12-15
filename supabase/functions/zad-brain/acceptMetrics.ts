import type { Event } from "../_shared/acceptRate.ts";

type Shown = { kind: string | null; shown_at: string; settled_at: string | null; outcome: string | null };
type Correction = { kind: string | null; created_at: string };

// zad_bandit_shown: reward = accepted, failure = dismissed, unsettled = ignored. zad_corrections = corrected.
// Aggregates only: no ids leave this function.
export function toEvents(shown: Shown[], corrections: Correction[]): Event[] {
  return [
    ...shown.map((s) => ({
      kind: s.kind ?? "unknown",
      at: s.shown_at,
      reaction: s.outcome === "reward" ? "accepted" as const : s.outcome === "failure" ? "dismissed" as const : "ignored" as const,
    })),
    ...corrections.map((c) => ({ kind: c.kind ?? "unknown", at: c.created_at, reaction: "corrected" as const })),
  ];
}

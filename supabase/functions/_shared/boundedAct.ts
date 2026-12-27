export type Action = {
  kind: "remind" | "reorder" | "move_task" | "spend" | "message_member";
  amount?: number;
  reversible: boolean;
  confidence: number;
};

export type Limits = {
  autoKinds: string[];
  maxAutoSpend: number;
  quiet: boolean;
};

export type Mode = "act" | "suggest" | "ask" | "skip";

/**
 * Determines the mode of operation based on an action and user limits.
 *
 * The decision follows the ordered rules described in the task:
 * 1. Low confidence → skip.
 * 2. message_member never acts directly.
 * 3. spend has strict requirements.
 * 4. quiet mode downgrades act to suggest.
 * 5. General autoKinds rule.
 * 6. Fallback based on confidence.
 */
export function boundedAct(a: Action, l: Limits): Mode {
  // Rule 1
  if (a.confidence < 0.4) return "skip";

  // Rule 2
  if (a.kind === "message_member") {
    // confidence already >= 0.4 due to rule 1
    return "ask";
  }

  // Rule 3 – spend specific handling
  if (a.kind === "spend") {
    const amountValid =
      typeof a.amount === "number" && Number.isFinite(a.amount) && a.amount >= 0;
    const canAutoSpend =
      l.autoKinds.includes("spend") &&
      amountValid &&
      a.amount! <= l.maxAutoSpend &&
      a.confidence >= 0.8 &&
      a.reversible;
    if (canAutoSpend) {
      // Rule 4 may downgrade later
      return l.quiet ? "suggest" : "act";
    }
    return "ask";
  }

  // Rule 4 – quiet downgrade for anything that would be act later
  // We'll compute potential act according to rule 5 and then downgrade if quiet.
  const autoKindMatch = l.autoKinds.includes(a.kind);
  const canActByAutoKind = autoKindMatch && a.reversible && a.confidence >= 0.7;

  if (canActByAutoKind) {
    return l.quiet ? "suggest" : "act";
  }

  // Rule 6 – fallback
  if (a.confidence >= 0.6) {
    return "suggest";
  }
  return "ask";
}

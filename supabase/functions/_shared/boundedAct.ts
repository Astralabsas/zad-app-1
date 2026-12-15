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

export function boundedAct(a: Action, l: Limits): Mode {
  // 1. confidence < 0.4 => "skip"
  if (a.confidence < 0.4) {
    return "skip";
  }

  // 2. kind "message_member" => never "act": "ask" if confidence >= 0.4
  if (a.kind === "message_member") {
    return "ask";
  }

  // 3. kind "spend": "act" only if "spend" in autoKinds AND amount is a finite number >= 0 AND amount <= maxAutoSpend AND confidence >= 0.8 AND reversible; else "ask"
  if (a.kind === "spend") {
    const canAct =
      l.autoKinds.includes("spend") &&
      typeof a.amount === "number" &&
      Number.isFinite(a.amount) &&
      a.amount >= 0 &&
      a.amount <= l.maxAutoSpend &&
      a.confidence >= 0.8 &&
      a.reversible;

    if (canAct) {
      return l.quiet ? "suggest" : "act";
    }
    return "ask";
  }

  // 4 & 5. kind in autoKinds AND reversible AND confidence >= 0.7 => "act" (or "suggest" if quiet)
  if (l.autoKinds.includes(a.kind) && a.reversible && a.confidence >= 0.7) {
    return l.quiet ? "suggest" : "act";
  }

  // 6. confidence >= 0.6 => "suggest", else "ask"
  if (a.confidence >= 0.6) {
    return "suggest";
  }

  return "ask";
}

export type Decision = {
  suggestion: string;
  reasons: readonly string[];
  confidence: number;
  alternatives: readonly string[];
};

export type Card = {
  title: string;
  why: string | null;
  sure: "عالية" | "متوسطة" | "ضعيفة";
  others: string | null;
  valid: boolean;
};

export function decisionCard(d: Decision): Card {
  const invalidCard: Card = {
    title: "",
    why: null,
    sure: "ضعيفة",
    others: null,
    valid: false,
  };

  const trimmedSuggestion = String(d?.suggestion ?? "").trim();
  const isValidConfidence =
    typeof d?.confidence === "number" &&
    Number.isFinite(d.confidence) &&
    d.confidence >= 0 &&
    d.confidence <= 1;

  if (trimmedSuggestion === "" || !isValidConfidence) {
    return invalidCard;
  }

  // Why: up to 2 trimmed, unique (case-insensitive) non-empty reasons.
  const seenReasons = new Set<string>();
  const validReasons: string[] = [];
  for (const raw of d.reasons ?? []) {
    const r = String(raw ?? "").trim();
    if (r === "") continue;
    const key = r.toLowerCase();
    if (seenReasons.has(key)) continue;
    seenReasons.add(key);
    validReasons.push(r);
    if (validReasons.length >= 2) break;
  }

  const why = validReasons.length > 0 ? "عشان " + validReasons.join("، ") : null;

  // Sure
  let sure: Card["sure"];
  if (d.confidence >= 0.75) {
    sure = "عالية";
  } else if (d.confidence >= 0.45) {
    sure = "متوسطة";
  } else {
    sure = "ضعيفة";
  }

  // Others: up to 3 trimmed, unique alternatives excluding the suggestion itself.
  const suggestionLower = trimmedSuggestion.toLowerCase();
  const seenAlts = new Set<string>();
  const validAlternatives: string[] = [];

  for (const alt of d.alternatives ?? []) {
    const trimmedAlt = String(alt ?? "").trim();
    if (trimmedAlt === "") continue;

    const altLower = trimmedAlt.toLowerCase();
    if (altLower === suggestionLower) continue;

    if (!seenAlts.has(altLower)) {
      seenAlts.add(altLower);
      validAlternatives.push(trimmedAlt);
    }

    if (validAlternatives.length >= 3) break;
  }

  const others =
    validAlternatives.length > 0
      ? "أو ممكن: " + validAlternatives.join(" أو ")
      : null;

  return {
    title: trimmedSuggestion,
    why,
    sure,
    others,
    valid: true,
  };
}

/** Formats a valid Decision Card into concise Arabic lines, or null if invalid. */
export function formatDecisionCard(card: Card): string | null {
  if (!card.valid) return null;
  return [card.title, card.why, card.others].filter(Boolean).join("\n");
}

export type Decision = {
  suggestion: string;
  reasons: string[];
  confidence: number;
  alternatives: string[];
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

  const trimmedSuggestion = d.suggestion.trim();
  const isValidConfidence =
    typeof d.confidence === "number" &&
    !Number.isNaN(d.confidence) &&
    d.confidence >= 0 &&
    d.confidence <= 1;

  if (trimmedSuggestion === "" || !isValidConfidence) {
    return invalidCard;
  }

  // Why
  const validReasons = d.reasons
    .map((r) => r.trim())
    .filter((r) => r !== "")
    .slice(0, 2);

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

  // Others
  const suggestionLower = trimmedSuggestion.toLowerCase();
  const seen = new Set<string>();
  const validAlternatives: string[] = [];

  for (const alt of d.alternatives) {
    const trimmedAlt = alt.trim();
    if (trimmedAlt === "") continue;

    const altLower = trimmedAlt.toLowerCase();
    if (altLower === suggestionLower) continue;

    if (!seen.has(altLower)) {
      seen.add(altLower);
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

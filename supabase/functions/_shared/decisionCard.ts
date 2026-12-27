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
  const title = (d.suggestion || "").trim();
  const isValidConfidence =
    typeof d.confidence === "number" &&
    !Number.isNaN(d.confidence) &&
    d.confidence >= 0 &&
    d.confidence <= 1;

  if (!title || !isValidConfidence) {
    return { title: "", why: null, sure: "ضعيفة", others: null, valid: false };
  }

  const validReasons = (d.reasons || [])
    .map((r) => r.trim())
    .filter((r) => r.length > 0)
    .slice(0, 2);

  const why = validReasons.length > 0 ? `عشان ${validReasons.join("، ")}` : null;

  let sure: "عالية" | "متوسطة" | "ضعيفة" = "ضعيفة";
  if (d.confidence >= 0.75) {
    sure = "عالية";
  } else if (d.confidence >= 0.45) {
    sure = "متوسطة";
  }

  const seen = new Set<string>();
  const validAlts: string[] = [];
  const targetLower = title.toLowerCase();

  for (const alt of d.alternatives || []) {
    const trimmed = alt.trim();
    if (!trimmed) continue;
    const lower = trimmed.toLowerCase();
    if (lower === targetLower) continue;
    if (!seen.has(lower)) {
      seen.add(lower);
      validAlts.push(trimmed);
    }
  }

  const topAlts = validAlts.slice(0, 3);
  const others = topAlts.length > 0 ? `أو ممكن: ${topAlts.join(" أو ")}` : null;

  return {
    title,
    why,
    sure,
    others,
    valid: true,
  };
}

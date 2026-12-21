export interface OpenAsk {
  id: string;
  fromAlias: string;
  question: string;
  created_at: string; // ISO
}

export function pickAgentAsk(open: readonly OpenAsk[], text: string): string | null {
  if (open.length === 0) return null;

  const lowerText = text.toLowerCase();

  // Rule 2: Filter candidates by alias if any alias (len >= 2) is found in text
  const candidates = open.filter((ask) => {
    const alias = ask.fromAlias;
    if (alias.length < 2) return false;
    return lowerText.includes(alias.toLowerCase());
  });

  const effectiveCandidates = candidates.length > 0 ? candidates : [...open];

  if (effectiveCandidates.length === 1) {
    return effectiveCandidates[0].id;
  }

  // Rule 3: Multiple candidates
  // Extract words from text (len >= 3, lowercased)
  const textWords = new Set(
    text
      .toLowerCase()
      .split(/\s+/)
      .filter((w) => w.length >= 3)
  );

  const scored = effectiveCandidates.map((ask) => {
    const questionWords = ask.question
      .toLowerCase()
      .split(/\s+/)
      .filter((w) => w.length >= 3);
    const overlap = questionWords.filter((w) => textWords.has(w)).length;
    return { ask, overlap };
  });

  const maxOverlap = Math.max(...scored.map((s) => s.overlap));
  const topCandidates = scored.filter((s) => s.overlap === maxOverlap);

  if (topCandidates.length === 1) {
    return topCandidates[0].ask.id;
  }

  // Tie or zero overlap with more than one candidate
  // Check if all candidates in topCandidates have the same fromAlias
  const aliases = new Set(topCandidates.map((s) => s.ask.fromAlias));
  if (aliases.size === 1) {
    // Pick the newest created_at
    const newest = topCandidates.reduce((a, b) =>
      new Date(a.ask.created_at) > new Date(b.ask.created_at) ? a : b
    );
    return newest.ask.id;
  }

  return null;
}

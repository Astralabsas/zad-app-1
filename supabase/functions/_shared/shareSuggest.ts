export interface PersonalFact {
  id: string;
  note: string;
  evidence_count: number;
  last_seen: string;
  shared: boolean;
  declined_share?: boolean;
}

export function shareSuggestions(
  facts: readonly PersonalFact[],
  isSensitive: (note: string) => boolean,
  nowMs: number,
  max = 2,
): PersonalFact[] {
  const sixtyDaysMs = 60 * 24 * 60 * 60 * 1000;

  return facts
    .filter((f) => {
      if (f.shared) return false;
      if (f.declined_share) return false;
      if (isSensitive(f.note)) return false;
      if (f.evidence_count < 3) return false;

      const lastSeenMs = Date.parse(f.last_seen);
      if (isNaN(lastSeenMs)) return false;

      const diff = nowMs - lastSeenMs;
      // Within 60 days inclusive (0 to 60 days ago)
      if (diff < 0 || diff > sixtyDaysMs) return false;

      return true;
    })
    .sort((a, b) => {
      if (b.evidence_count !== a.evidence_count) {
        return b.evidence_count - a.evidence_count;
      }
      return Date.parse(b.last_seen) - Date.parse(a.last_seen);
    })
    .slice(0, max);
}

export function shareOfferLine(f: PersonalFact): string {
  return `أشارك العيلة إن ${f.note}؟ (قلتها ${f.evidence_count} مرات)`;
}

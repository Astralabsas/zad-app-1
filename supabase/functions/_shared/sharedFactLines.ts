export interface SharedFact {
  note: string;
  shared_by: string;
  last_seen?: string | null;
  evidence_count?: number | null;
}

export function sharedFactLines(facts: SharedFact[], max = 12): string[] {
  const parseDate = (d?: string | null) => {
    if (!d) return 0;
    const t = new Date(d).getTime();
    return isNaN(t) ? 0 : t;
  };

  const normalize = (s: string) => s.trim().replace(/\s+/g, " ");

  const deduped = new Map<string, SharedFact>();

  for (const fact of facts) {
    const trimmedNote = fact.note.trim();
    if (trimmedNote.length < 3) continue;

    const norm = normalize(fact.note);
    const existing = deduped.get(norm);

    if (!existing) {
      deduped.set(norm, fact);
      continue;
    }

    const currentEv = fact.evidence_count ?? 0;
    const existingEv = existing.evidence_count ?? 0;

    if (currentEv > existingEv) {
      deduped.set(norm, fact);
    } else if (currentEv === existingEv) {
      if (parseDate(fact.last_seen) > parseDate(existing.last_seen)) {
        deduped.set(norm, fact);
      }
    }
  }

  return Array.from(deduped.values())
    .sort((a, b) => {
      const dateA = parseDate(a.last_seen);
      const dateB = parseDate(b.last_seen);
      if (dateA !== dateB) return dateB - dateA;
      return (b.evidence_count ?? 0) - (a.evidence_count ?? 0);
    })
    .slice(0, max)
    .map((f) => {
      let displayNote = f.note;
      if (displayNote.length > 200) {
        displayNote = displayNote.substring(0, 200) + "…";
      }
      const author = f.shared_by.trim() || "فرد في العيلة";
      return `- ${displayNote} (من ${author})`;
    });
}

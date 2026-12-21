export interface Waiting {
  id: string;
  what: string;
  fromAlias: string;
  created_at: string;
}

export function approvalNudge(
  items: readonly Waiting[],
  nowMs: number,
  minHours = 6,
): string | null {
  const minMs = minHours * 60 * 60 * 1000;

  const valid = items
    .map((item) => {
      const ts = Date.parse(item.created_at);
      if (Number.isNaN(ts)) return null;
      const age = nowMs - ts;
      if (age < minMs) return null;
      return { item, ts, age };
    })
    .filter((x): x is { item: Waiting; ts: number; age: number } => x !== null);

  if (valid.length === 0) return null;

  const truncate = (s: string): string => {
    const t = s.trim();
    return t.length > 30 ? t.slice(0, 30) + "…" : t;
  };

  if (valid.length === 1) {
    const { item } = valid[0];
    return `${item.fromAlias} مستني موافقتك على «${truncate(item.what)}»`;
  }

  const oldest = valid.reduce((a, b) => (a.ts <= b.ts ? a : b));
  return `عندك ${valid.length} حاجات مستنية موافقتك، أقدمهم «${truncate(oldest.item.what)}» من ${oldest.item.fromAlias}`;
}

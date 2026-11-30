// E23: a short in-memory read cache for read-only lookups (area trends) so a repeated ask in
// the same chat does not hit Postgres again. Per isolate, no table, nothing persisted.
// The key MUST carry the user id: the RPC derives the area from the user, so two users never
// share an entry.

const MAX_ENTRIES = 500;

export type ReadCache<T> = {
  get(key: string, now?: number): T | undefined;
  set(key: string, value: T, now?: number): void;
  size(): number;
};

export function makeReadCache<T>(ttlMs: number, max = MAX_ENTRIES): ReadCache<T> {
  const m = new Map<string, { v: T; at: number }>();
  return {
    get(key, now = Date.now()) {
      const e = m.get(key);
      if (!e) return undefined;
      if (now - e.at >= ttlMs) {
        m.delete(key);
        return undefined;
      }
      return e.v;
    },
    set(key, value, now = Date.now()) {
      if (m.size >= max && !m.has(key)) m.delete(m.keys().next().value as string);
      m.set(key, { v: value, at: now });
    },
    size: () => m.size,
  };
}

/** Area trends move slowly; five minutes covers a chat without serving stale numbers. */
export const AREA_TRENDS_TTL_MS = 5 * 60 * 1000;
export const areaTrendsKey = (userId: string, days: number) => `area_trends:${userId}:${days}`;

export type Obs = { householdId: string; key: string; value: number };
export type Pattern = { key: string; households: number; median: number; p25: number; p75: number };

export function crowdPattern(obs: Obs[], minHouseholds = 3): Pattern[] {
  const min = Math.max(3, minHouseholds);
  const byKey = new Map<string, Map<string, number[]>>();

  for (const o of obs) {
    if (!o.householdId || !o.key) continue;
    if (!Number.isFinite(o.value)) continue;

    if (!byKey.has(o.key)) byKey.set(o.key, new Map());
    const hhMap = byKey.get(o.key)!;
    if (!hhMap.has(o.householdId)) hhMap.set(o.householdId, []);
    hhMap.get(o.householdId)!.push(o.value);
  }

  const results: Pattern[] = [];

  for (const [key, hhMap] of byKey) {
    const n = hhMap.size;
    if (n < min) continue;

    const avgs: number[] = [];
    for (const vals of hhMap.values()) {
      const sum = vals.reduce((a, b) => a + b, 0);
      avgs.push(sum / vals.length);
    }

    avgs.sort((a, b) => a - b);

    const percentile = (p: number): number => {
      const idx = p * (avgs.length - 1);
      const lo = Math.floor(idx);
      const hi = Math.ceil(idx);
      if (lo === hi) return avgs[lo];
      const frac = idx - lo;
      return avgs[lo] + (avgs[hi] - avgs[lo]) * frac;
    };

    const round2 = (x: number) => Math.round(x * 100) / 100;

    results.push({
      key,
      households: n,
      median: round2(percentile(0.5)),
      p25: round2(percentile(0.25)),
      p75: round2(percentile(0.75)),
    });
  }

  results.sort((a, b) => {
    if (b.households !== a.households) return b.households - a.households;
    return a.key.localeCompare(b.key);
  });

  return results;
}

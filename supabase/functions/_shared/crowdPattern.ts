export type Obs = { householdId: string; key: string; value: number };
export type Pattern = {
  key: string;
  households: number;
  median: number;
  p25: number;
  p75: number;
};

/**
 * Compute crowd pattern statistics.
 *
 * @param obs - array of observations
 * @param minHouseholds - minimum distinct households required (treated as at least 3)
 * @returns array of Pattern objects sorted by households desc then key asc
 */
export function crowdPattern(obs: Obs[], minHouseholds = 3): Pattern[] {
  const minHH = Math.max(3, Math.floor(minHouseholds));
  // Map: key -> Map<householdId, {sum, count}>
  const keyMap = new Map<string, Map<string, { sum: number; count: number }>>();

  for (const o of obs) {
    if (!o.householdId || !o.key) continue;
    if (!Number.isFinite(o.value)) continue;

    let hhMap = keyMap.get(o.key);
    if (!hhMap) {
      hhMap = new Map();
      keyMap.set(o.key, hhMap);
    }
    const agg = hhMap.get(o.householdId) ?? { sum: 0, count: 0 };
    agg.sum += o.value;
    agg.count += 1;
    hhMap.set(o.householdId, agg);
  }

  const results: Pattern[] = [];

  for (const [key, hhMap] of keyMap.entries()) {
    const householdAverages: number[] = [];
    for (const agg of hhMap.values()) {
      if (agg.count > 0) {
        householdAverages.push(agg.sum / agg.count);
      }
    }
    const households = householdAverages.length;
    if (households < minHH) continue;

    householdAverages.sort((a, b) => a - b);
    const n = households;

    const getPercentile = (p: number): number => {
      const idx = p * (n - 1);
      const lower = Math.floor(idx);
      const upper = Math.ceil(idx);
      if (lower === upper) return householdAverages[lower];
      const weight = idx - lower;
      return householdAverages[lower] * (1 - weight) + householdAverages[upper] * weight;
    };

    const median = round2(getPercentile(0.5));
    const p25 = round2(getPercentile(0.25));
    const p75 = round2(getPercentile(0.75));

    results.push({ key, households, median, p25, p75 });
  }

  results.sort((a, b) => {
    if (b.households !== a.households) return b.households - a.households;
    return a.key.localeCompare(b.key);
  });

  return results;
}

function round2(num: number): number {
  return Math.round(num * 100) / 100;
}

export type Series = { key: string; label: string; points: { day: number; value: number }[] };
export type Forecast = { key: string; label: string; daysLeft: number; perDay: number; confidence: number };

export function foresee(series: Series[], horizonDays: number): Forecast[] {
  const results: Forecast[] = [];

  for (const s of series) {
    // Sort points by day
    const points = [...s.points].sort((a, b) => a.day - b.day);

    // Need >= 3 points with distinct days
    const distinctDays = new Set(points.map(p => p.day));
    if (points.length < 3 || distinctDays.size < 3) {
      continue;
    }

    const n = points.length;
    const days = points.map(p => p.day);
    const values = points.map(p => p.value);

    // Least squares slope and intercept
    const sumX = days.reduce((a, b) => a + b, 0);
    const sumY = values.reduce((a, b) => a + b, 0);
    const sumXY = days.reduce((a, d, i) => a + d * values[i], 0);
    const sumX2 = days.reduce((a, d) => a + d * d, 0);

    const denom = n * sumX2 - sumX * sumX;
    if (denom === 0) continue;

    const slope = (n * sumXY - sumX * sumY) / denom;
    const intercept = (sumY - slope * sumX) / n;

    // Only falling series count
    if (slope >= 0) continue;

    const perDay = Math.round(-slope * 100) / 100;

    // last = value of the latest point
    const last = values[n - 1];
    if (last <= 0) continue;

    const daysLeft = Math.floor(last / perDay);
    if (daysLeft > horizonDays) continue;

    // R² calculation
    const meanY = sumY / n;
    let ssTot = 0;
    let ssRes = 0;
    for (let i = 0; i < n; i++) {
      const predicted = intercept + slope * days[i];
      ssRes += (values[i] - predicted) ** 2;
      ssTot += (values[i] - meanY) ** 2;
    }

    let r2 = 1;
    if (ssTot > 0) {
      r2 = 1 - ssRes / ssTot;
    }
    // Clamp R² to [0, 1]
    if (r2 < 0) r2 = 0;
    if (r2 > 1) r2 = 1;

    const r2Rounded = Math.round(r2 * 100) / 100;
    const factor = Math.min(1, n / 7);
    const factorRounded = Math.round(factor * 100) / 100;
    const confidence = Math.round(r2Rounded * factorRounded * 100) / 100;

    if (confidence < 0.4) continue;

    results.push({
      key: s.key,
      label: s.label,
      daysLeft,
      perDay,
      confidence
    });
  }

  // Sort by daysLeft asc, then key asc
  results.sort((a, b) => {
    if (a.daysLeft !== b.daysLeft) return a.daysLeft - b.daysLeft;
    return a.key.localeCompare(b.key);
  });

  return results;
}

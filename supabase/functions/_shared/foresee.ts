export type Series = {
  key: string;
  label: string;
  points: { day: number; value: number }[];
};

export type Forecast = {
  key: string;
  label: string;
  daysLeft: number;
  perDay: number;
  confidence: number;
};

function round2(num: number): number {
  return Math.round(num * 100) / 100;
}

/** Compute least‑squares slope, intercept and R² for given points (sorted by day). */
function linearFit(
  points: { day: number; value: number }[],
): { slope: number; intercept: number; r2: number } | null {
  const n = points.length;
  if (n < 2) return null;

  let sumX = 0,
    sumY = 0,
    sumXY = 0,
    sumX2 = 0,
    sumY2 = 0;
  for (const p of points) {
    sumX += p.day;
    sumY += p.value;
    sumXY += p.day * p.value;
    sumX2 += p.day * p.day;
    sumY2 += p.value * p.value;
  }

  const denom = n * sumX2 - sumX * sumX;
  if (denom === 0) return null; // all x equal

  const slope = (n * sumXY - sumX * sumY) / denom;
  const intercept = (sumY - slope * sumX) / n;

  const meanY = sumY / n;
  let ssTot = 0,
    ssRes = 0;
  for (const p of points) {
    const yPred = slope * p.day + intercept;
    ssTot += (p.value - meanY) ** 2;
    ssRes += (p.value - yPred) ** 2;
  }
  const r2 = ssTot === 0 ? 1 : 1 - ssRes / ssTot;
  return { slope, intercept, r2 };
}

/** Main forecasting function */
export function foresee(series: Series[], horizonDays: number): Forecast[] {
  const forecasts: Forecast[] = [];

  for (const s of series) {
    // need at least 3 distinct days
    const distinctDays = new Set(s.points.map((p) => p.day));
    if (distinctDays.size < 3) continue;

    // sort by day ascending
    const pts = [...s.points].sort((a, b) => a.day - b.day);

    const fit = linearFit(pts);
    if (!fit) continue;
    const { slope, r2 } = fit;

    if (slope >= 0) continue; // not falling

    const perDay = round2(-slope);
    if (perDay === 0) continue;

    const lastValue = pts[pts.length - 1].value;
    if (lastValue <= 0) continue;

    const daysLeftRaw = lastValue / perDay;
    const daysLeft = Math.floor(daysLeftRaw);
    if (daysLeft > horizonDays) continue;

    const confidenceRaw = r2 * Math.min(1, pts.length / 7);
    const confidence = round2(confidenceRaw);
    if (confidence < 0.4) continue;

    forecasts.push({
      key: s.key,
      label: s.label,
      daysLeft,
      perDay,
      confidence,
    });
  }

  forecasts.sort((a, b) => {
    if (a.daysLeft !== b.daysLeft) return a.daysLeft - b.daysLeft;
    return a.key < b.key ? -1 : a.key > b.key ? 1 : 0;
  });

  return forecasts;
}

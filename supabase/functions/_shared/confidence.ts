export type Level = "high" | "medium" | "low";

export interface Evidence {
  count: number;
  lastSeenDays: number;
  source: string;
}

export function confidenceOf(e: Evidence): Level {
  const { count, lastSeenDays } = e;
  if (isNaN(count) || isNaN(lastSeenDays) || count < 0 || lastSeenDays < 0) {
    return "low";
  }

  const isHigh = count >= 3 && lastSeenDays <= 30;
  if (isHigh) return "high";

  const isMedium = count >= 2 || lastSeenDays <= 7;
  if (isMedium) return "medium";

  return "low";
}

export function confidenceLine(e: Evidence): string {
  const level = confidenceOf(e);
  const labels: Record<Level, string> = {
    high: "متأكد",
    medium: "غالباً",
    low: "مش متأكد",
  };
  const label = labels[level];
  const source = e.source.trim();
  return source ? `${label} · المصدر: ${source}` : label;
}

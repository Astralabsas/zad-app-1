export type FreshnessLabel = "fresh" | "aging" | "stale" | "unknown";

export interface FactFreshnessResult {
  ageDays: number | null;
  label: FreshnessLabel;
}

export function factFreshness(
  atIso: string | null,
  nowIso: string,
  freshDays: number,
): FactFreshnessResult {
  if (atIso === null || freshDays <= 0) {
    return { ageDays: null, label: "unknown" };
  }

  const atMs = Date.parse(atIso);
  const nowMs = Date.parse(nowIso);

  if (Number.isNaN(atMs) || Number.isNaN(nowMs)) {
    return { ageDays: null, label: "unknown" };
  }

  const diffMs = nowMs - atMs;
  const ageDays = Math.max(0, Math.floor(diffMs / 86400000));

  let label: FreshnessLabel;
  if (ageDays <= freshDays) {
    label = "fresh";
  } else if (ageDays <= 3 * freshDays) {
    label = "aging";
  } else {
    label = "stale";
  }

  return { ageDays, label };
}

export function labelAr(label: FreshnessLabel): string {
  switch (label) {
    case "fresh":
      return "محدث";
    case "aging":
      return "من فترة";
    case "stale":
      return "قديم، اتأكد";
    case "unknown":
      return "مش معروف إمتى";
  }
}

export interface Slot {
  startMin: number;
  endMin: number;
} // minutes of the local day, end exclusive

export interface Adult {
  userId: string;
  alias: string | null;
  minor: boolean;
}

export function freeAdult(
  clash: Slot,
  me: string,
  adults: readonly Adult[],
  busy: Readonly<Record<string, readonly Slot[]>>,
): { userId: string; alias: string | null } | null {
  if (
    !Number.isFinite(clash.startMin) ||
    !Number.isFinite(clash.endMin) ||
    clash.endMin <= clash.startMin
  ) {
    return null;
  }

  let bestAdult: { userId: string; alias: string | null } | null = null;
  let minBusyMinutes = Infinity;

  for (const adult of adults) {
    if (adult.userId === me || adult.minor) {
      continue;
    }

    const adultBusySlots = busy[adult.userId] || [];
    const isOverlapping = adultBusySlots.some((s) =>
      s.startMin < clash.endMin && clash.startMin < s.endMin
    );

    if (!isOverlapping) {
      const totalBusyMinutes = adultBusySlots.reduce(
        (sum, s) => sum + (s.endMin - s.startMin),
        0,
      );

      // Tie-breaker: keep input order (only update if strictly less)
      if (totalBusyMinutes < minBusyMinutes) {
        minBusyMinutes = totalBusyMinutes;
        bestAdult = { userId: adult.userId, alias: adult.alias };
      }
    }
  }

  return bestAdult;
}

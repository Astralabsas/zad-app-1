export function mayOffer(
  h: { offeredAt?: string | null; declinedAt?: string | null; declines?: number },
  nowMs: number,
): boolean {
  if (h.declines !== undefined && h.declines >= 2) {
    return false;
  }

  if (h.declinedAt) {
    const declinedMs = Date.parse(h.declinedAt);
    if (!isNaN(declinedMs) && nowMs - declinedMs < 90 * 24 * 60 * 60 * 1000) {
      return false;
    }
  }

  if (h.offeredAt) {
    const offeredMs = Date.parse(h.offeredAt);
    if (!isNaN(offeredMs) && nowMs - offeredMs < 7 * 24 * 60 * 60 * 1000) {
      return false;
    }
  }

  return true;
}

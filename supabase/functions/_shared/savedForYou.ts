export type SavedEvent = {
  kind: "cheaper_price" | "avoided_waste" | "cancelled_sub" | "avoided_duplicate";
  amount: number;
  at: string;
  label: string;
};

export function savedForYou(
  events: SavedEvent[],
  fromIso: string,
  toIso: string,
): {
  total: number;
  byKind: Record<SavedEvent["kind"], number>;
  top: SavedEvent[];
} {
  const from = Date.parse(fromIso);
  const to = Date.parse(toIso);

  const byKind: Record<SavedEvent["kind"], number> = {
    cheaper_price: 0,
    avoided_waste: 0,
    cancelled_sub: 0,
    avoided_duplicate: 0,
  };

  let total = 0;
  const counted: SavedEvent[] = [];

  for (const event of events) {
    const at = Date.parse(event.at);
    if (Number.isNaN(at)) continue;
    if (at < from || at >= to) continue;
    if (!Number.isFinite(event.amount) || event.amount <= 0) continue;

    total += event.amount;
    byKind[event.kind] += event.amount;
    counted.push(event);
  }

  const roundedTotal = Math.round(total * 100) / 100;
  const roundedByKind: Record<SavedEvent["kind"], number> = {
    cheaper_price: Math.round(byKind.cheaper_price * 100) / 100,
    avoided_waste: Math.round(byKind.avoided_waste * 100) / 100,
    cancelled_sub: Math.round(byKind.cancelled_sub * 100) / 100,
    avoided_duplicate: Math.round(byKind.avoided_duplicate * 100) / 100,
  };

  const top = [...counted]
    .sort((a, b) => b.amount - a.amount)
    .slice(0, 3);

  return {
    total: roundedTotal,
    byKind: roundedByKind,
    top,
  };
}

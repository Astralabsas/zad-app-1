export type Reaction = "accepted" | "dismissed" | "snoozed" | "corrected" | "ignored";
export type Event = { kind: string; reaction: Reaction; at: string };
export type KindStats = {
  kind: string;
  shown: number;
  accepted: number;
  corrected: number;
  acceptRate: number;
  correctRate: number;
  flag: "ok" | "noisy" | "wrong" | "few";
};

export function acceptRate(events: Event[], from: string, to: string): KindStats[] {
  const fromTime = new Date(from).getTime();
  const toTime = new Date(to).getTime();

  const counts: Record<string, { shown: number; accepted: number; corrected: number; dismissed: number; ignored: number }> = {};

  for (const event of events) {
    const atTime = new Date(event.at).getTime();
    if (atTime >= fromTime && atTime < toTime) {
      if (!counts[event.kind]) {
        counts[event.kind] = { shown: 0, accepted: 0, corrected: 0, dismissed: 0, ignored: 0 };
      }
      const c = counts[event.kind];
      c.shown++;
      if (event.reaction === "accepted") c.accepted++;
      else if (event.reaction === "corrected") c.corrected++;
      else if (event.reaction === "dismissed") c.dismissed++;
      else if (event.reaction === "ignored") c.ignored++;
    }
  }

  const stats: KindStats[] = [];

  for (const [kind, c] of Object.entries(counts)) {
    if (c.shown === 0) continue;

    const acceptRate = Math.round((c.accepted / c.shown) * 100) / 100;
    const correctRate = Math.round((c.corrected / c.shown) * 100) / 100;

    let flag: KindStats["flag"];
    if (c.shown < 5) {
      flag = "few";
    } else if (correctRate >= 0.2) {
      flag = "wrong";
    } else if ((c.dismissed + c.ignored) / c.shown >= 0.6) {
      flag = "noisy";
    } else {
      flag = "ok";
    }

    stats.push({
      kind,
      shown: c.shown,
      accepted: c.accepted,
      corrected: c.corrected,
      acceptRate,
      correctRate,
      flag,
    });
  }

  stats.sort((a, b) => {
    if (b.shown !== a.shown) return b.shown - a.shown;
    return a.kind.localeCompare(b.kind);
  });

  return stats;
}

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

  const statsMap = new Map<
    string,
    {
      shown: number;
      accepted: number;
      corrected: number;
      dismissed: number;
      ignored: number;
    }
  >();

  for (const ev of events) {
    const atTime = new Date(ev.at).getTime();
    if (atTime >= fromTime && atTime < toTime) {
      let stats = statsMap.get(ev.kind);
      if (!stats) {
        stats = { shown: 0, accepted: 0, corrected: 0, dismissed: 0, ignored: 0 };
        statsMap.set(ev.kind, stats);
      }
      stats.shown += 1;
      if (ev.reaction === "accepted") {
        stats.accepted += 1;
      } else if (ev.reaction === "corrected") {
        stats.corrected += 1;
      } else if (ev.reaction === "dismissed") {
        stats.dismissed += 1;
      } else if (ev.reaction === "ignored") {
        stats.ignored += 1;
      }
    }
  }

  const result: KindStats[] = [];

  for (const [kind, s] of statsMap.entries()) {
    if (s.shown === 0) continue;

    const acceptRate = Math.round((s.accepted / s.shown) * 100) / 100;
    const correctRate = Math.round((s.corrected / s.shown) * 100) / 100;

    let flag: "ok" | "noisy" | "wrong" | "few";
    if (s.shown < 5) {
      flag = "few";
    } else if (correctRate >= 0.2) {
      flag = "wrong";
    } else if ((s.dismissed + s.ignored) / s.shown >= 0.6) {
      flag = "noisy";
    } else {
      flag = "ok";
    }

    result.push({
      kind,
      shown: s.shown,
      accepted: s.accepted,
      corrected: s.corrected,
      acceptRate,
      correctRate,
      flag,
    });
  }

  result.sort((a, b) => {
    if (b.shown !== a.shown) {
      return b.shown - a.shown;
    }
    return a.kind.localeCompare(b.kind);
  });

  return result;
}

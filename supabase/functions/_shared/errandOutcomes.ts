type Row = {
  handoff_id: string;
  to_status: string;
  at: string;
};

type Outcome = {
  offered: number;
  accepted: number;
  done: number;
  declined: number;
  unavailable: number;
  medianMinutesToDone: number | null;
};

export function errandOutcomes(
  rows: Row[],
  runnerOf: Record<string, string>,
  nowIso: string,
  days = 30,
): Record<string, Outcome> {
  const nowMs = Date.parse(nowIso);
  const cutoffMs = nowMs - days * 24 * 60 * 60 * 1000;

  const perHandoff = new Map<
    string,
    {
      offered: boolean;
      accepted: boolean;
      done: boolean;
      declined: boolean;
      unavailable: boolean;
      earliestAcceptedMs: number | null;
      doneMs: number[];
    }
  >();

  for (const row of rows) {
    const runnerId = runnerOf[row.handoff_id];
    if (runnerId === undefined) continue;

    const atMs = Date.parse(row.at);
    if (Number.isNaN(atMs)) continue;
    if (atMs < cutoffMs || atMs > nowMs) continue;

    let entry = perHandoff.get(row.handoff_id);
    if (!entry) {
      entry = {
        offered: false,
        accepted: false,
        done: false,
        declined: false,
        unavailable: false,
        earliestAcceptedMs: null,
        doneMs: [],
      };
      perHandoff.set(row.handoff_id, entry);
    }

    entry.offered = true;

    if (row.to_status === "accepted") {
      entry.accepted = true;
      if (
        entry.earliestAcceptedMs === null || atMs < entry.earliestAcceptedMs
      ) {
        entry.earliestAcceptedMs = atMs;
      }
    } else if (row.to_status === "done") {
      entry.done = true;
      entry.doneMs.push(atMs);
    } else if (row.to_status === "declined") {
      entry.declined = true;
    } else if (row.to_status === "unavailable") {
      entry.unavailable = true;
    }
  }

  const perRunner = new Map<
    string,
    {
      offered: number;
      accepted: number;
      done: number;
      declined: number;
      unavailable: number;
      durations: number[];
    }
  >();

  for (const [handoffId, entry] of perHandoff) {
    const runnerId = runnerOf[handoffId];
    if (runnerId === undefined) continue;

    let agg = perRunner.get(runnerId);
    if (!agg) {
      agg = {
        offered: 0,
        accepted: 0,
        done: 0,
        declined: 0,
        unavailable: 0,
        durations: [],
      };
      perRunner.set(runnerId, agg);
    }

    if (entry.offered) agg.offered++;
    if (entry.accepted) agg.accepted++;
    if (entry.done) agg.done++;
    if (entry.declined) agg.declined++;
    if (entry.unavailable) agg.unavailable++;

    // rows are unordered: pick the earliest done after the earliest accept only now
    const acc = entry.earliestAcceptedMs;
    const after = acc === null ? [] : entry.doneMs.filter((t) => t > acc);
    if (acc !== null && after.length > 0) {
      agg.durations.push((Math.min(...after) - acc) / 60000);
    }
  }

  const result: Record<string, Outcome> = {};
  for (const [runnerId, agg] of perRunner) {
    let median: number | null = null;
    if (agg.durations.length > 0) {
      const sorted = [...agg.durations].sort((a, b) => a - b);
      const mid = Math.floor(sorted.length / 2);
      if (sorted.length % 2 === 0) {
        median = (sorted[mid - 1] + sorted[mid]) / 2;
      } else {
        median = sorted[mid];
      }
      median = Math.round(median * 10) / 10;
    }

    result[runnerId] = {
      offered: agg.offered,
      accepted: agg.accepted,
      done: agg.done,
      declined: agg.declined,
      unavailable: agg.unavailable,
      medianMinutesToDone: median,
    };
  }

  return result;
}

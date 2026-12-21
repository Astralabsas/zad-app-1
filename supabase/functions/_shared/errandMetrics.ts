export interface LogRow {
  from: string | null;
  to: string;
  at: string; // ISO time
}

export interface ErrandMetrics {
  outcome: "done" | "declined" | "expired" | "unavailable" | "approval_declined" | "open";
  minutesToAnswer: number | null; // first log row whose `to` is accepted|declined, minus the first row's at
  minutesToDone: number | null; // row with to=done minus first row's at
  approvalWaitMinutes: number | null; // from to=awaiting_approval to the next row after it
  usedAlternative: boolean; // any row with to=alt_accepted
  realSpend: number | null; // ONLY the recorded purchase amount passed in; never estimated
}

const VALID_OUTCOMES = new Set<ErrandMetrics["outcome"]>([
  "done",
  "declined",
  "expired",
  "unavailable",
  "approval_declined",
]);

function calcMinutes(startAt: string, endAt: string): number | null {
  const start = new Date(startAt).getTime();
  const end = new Date(endAt).getTime();
  if (Number.isNaN(start) || Number.isNaN(end)) {
    return null;
  }
  const diffMinutes = (end - start) / (1000 * 60);
  if (!Number.isFinite(diffMinutes)) {
    return null;
  }
  return Math.round(diffMinutes * 10) / 10;
}

export function errandMetrics(
  log: LogRow[],
  recordedAmount: number | null,
): ErrandMetrics {
  if (log.length === 0) {
    return {
      outcome: "open",
      minutesToAnswer: null,
      minutesToDone: null,
      approvalWaitMinutes: null,
      usedAlternative: false,
      realSpend: null,
    };
  }

  // A row with a broken time cannot be ordered: drop it, and then no duration is trusted.
  const valid = log.filter((r) => !Number.isNaN(new Date(r.at).getTime()));
  const timesOk = valid.length === log.length;
  if (valid.length === 0) return errandMetrics([], null);
  const sortedLog = valid.sort((a, b) => new Date(a.at).getTime() - new Date(b.at).getTime());

  const lastRow = sortedLog[sortedLog.length - 1];
  const outcome: ErrandMetrics["outcome"] = VALID_OUTCOMES.has(
      lastRow.to as ErrandMetrics["outcome"],
    )
    ? (lastRow.to as ErrandMetrics["outcome"])
    : "open";

  const firstRow = sortedLog[0];

  const answerRow = sortedLog.find(
    (row) => row.to === "accepted" || row.to === "declined",
  );
  const minutesToAnswer = (timesOk && answerRow)
    ? calcMinutes(firstRow.at, answerRow.at)
    : null;

  const doneRow = sortedLog.find((row) => row.to === "done");
  const minutesToDone = (timesOk && doneRow)
    ? calcMinutes(firstRow.at, doneRow.at)
    : null;

  let approvalWaitMinutes: number | null = null;
  const awaitingIdx = sortedLog.findIndex(
    (row) => row.to === "awaiting_approval",
  );
  if (timesOk && awaitingIdx !== -1 && awaitingIdx + 1 < sortedLog.length) {
    approvalWaitMinutes = calcMinutes(
      sortedLog[awaitingIdx].at,
      sortedLog[awaitingIdx + 1].at,
    );
  }

  const usedAlternative = sortedLog.some((row) => row.to === "alt_accepted");

  const realSpend =
    outcome === "done" && typeof recordedAmount === "number" &&
      Number.isFinite(recordedAmount) && recordedAmount > 0
      ? recordedAmount
      : null;

  return {
    outcome,
    minutesToAnswer,
    minutesToDone,
    approvalWaitMinutes,
    usedAlternative,
    realSpend,
  };
}

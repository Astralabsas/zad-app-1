export type DutyKind = "chore" | "errand" | "medicine_follow_up";
export interface Duty { id: string; title: string; kind: DutyKind; minutes: number; dueIso: string }
export interface Helper { id: string; name: string; isMinor: boolean; canDrive: boolean; freeMinutes: number }
export interface AwayCoverInput { awayFromIso: string; awayUntilIso: string; duties: readonly Duty[]; helpers: readonly Helper[] }
export interface Assignment { dutyId: string; helperId: string; returnsAtIso: string }
export interface AwayCoverPlan { assignments: Assignment[]; uncovered: Array<{ dutyId: string; reason: "no_one_allowed" | "no_time" }> }

const KIND_RANK: Record<DutyKind, number> = { medicine_follow_up: 0, errand: 1, chore: 2 };

function parseIso(iso: string, label: string): number {
  const ms = Date.parse(iso);
  if (Number.isNaN(ms)) throw new RangeError(`${label} is not a valid date: ${iso}`);
  return ms;
}

function checkMinutes(value: number, label: string): void {
  if (!Number.isFinite(value) || value < 0) throw new RangeError(`${label} must be a finite number >= 0`);
}

function isAllowed(kind: DutyKind, helper: Helper): boolean {
  if (kind === "chore") return true;
  if (helper.isMinor) return false;
  if (kind === "errand") return helper.canDrive;
  return true; // medicine_follow_up
}

export function planAwayCover(input: AwayCoverInput): AwayCoverPlan {
  const fromMs = parseIso(input.awayFromIso, "awayFromIso");
  const untilMs = parseIso(input.awayUntilIso, "awayUntilIso");
  if (untilMs <= fromMs) throw new RangeError("awayUntilIso must be after awayFromIso");

  // Validate every duty and helper, not only the ones in the window.
  const inWindow: Array<{ duty: Duty; dueMs: number }> = [];
  for (const duty of input.duties) {
    const dueMs = parseIso(duty.dueIso, `dueIso of ${duty.id}`);
    checkMinutes(duty.minutes, `minutes of ${duty.id}`);
    if (dueMs >= fromMs && dueMs < untilMs) inWindow.push({ duty, dueMs });
  }
  for (const helper of input.helpers) checkMinutes(helper.freeMinutes, `freeMinutes of ${helper.id}`);

  inWindow.sort((a, b) =>
    KIND_RANK[a.duty.kind] - KIND_RANK[b.duty.kind] ||
    a.dueMs - b.dueMs ||
    (a.duty.id < b.duty.id ? -1 : a.duty.id > b.duty.id ? 1 : 0));

  const assigned = new Map<string, number>();
  for (const helper of input.helpers) assigned.set(helper.id, 0);

  const assignments: Assignment[] = [];
  const uncovered: AwayCoverPlan["uncovered"] = [];
  for (const { duty } of inWindow) {
    const allowed = input.helpers.filter((h) => isAllowed(duty.kind, h));
    if (allowed.length === 0) {
      uncovered.push({ dutyId: duty.id, reason: "no_one_allowed" });
      continue;
    }

    let best: Helper | undefined;
    for (const helper of allowed) {
      const used = assigned.get(helper.id) ?? 0;
      if (helper.freeMinutes - used < duty.minutes) continue;
      if (best === undefined) {
        best = helper;
        continue;
      }
      const bestUsed = assigned.get(best.id) ?? 0;
      if (used < bestUsed || (used === bestUsed && helper.id < best.id)) best = helper;
    }

    if (best === undefined) {
      uncovered.push({ dutyId: duty.id, reason: "no_time" });
      continue;
    }
    assigned.set(best.id, (assigned.get(best.id) ?? 0) + duty.minutes);
    assignments.push({ dutyId: duty.id, helperId: best.id, returnsAtIso: input.awayUntilIso });
  }

  return { assignments, uncovered };
}

export function dutiesBackNow(assignments: readonly Assignment[], nowIso: string): string[] {
  const nowMs = parseIso(nowIso, "nowIso");
  return assignments
    .filter((a) => parseIso(a.returnsAtIso, `returnsAtIso of ${a.dutyId}`) <= nowMs)
    .map((a) => a.dutyId);
}

// Independent check of the family-day optimizer (audit 2 Jan 2027).
// Reference = brute force over every candidate combination, with a separately written
// feasibility checker. Objective = the engine's own score (sum of scoreDelta), so the
// comparison measures search quality and constraint validity, not a different taste.
import { assertEquals } from "jsr:@std/assert@1";
import {
  buildFamilyCandidates,
  type FamilyOrProblem,
  type FamilyOrResource,
  type FamilyOrTask,
  type PriorityTier,
  solveFamilyScheduleConflicts,
  type TaskAssignment,
} from "../familyOrOptimizer.ts";
import { solveFamilyScheduleConflictsMilp } from "./familyMilp.ts";

const overlap = (a: TaskAssignment, b: TaskAssignment) =>
  a.assignedStartMin < b.assignedEndMin && b.assignedStartMin < a.assignedEndMin;

/** Real-world hard rules, written from the problem, not from the engine's code. */
export function violations(p: FamilyOrProblem, plan: readonly TaskAssignment[]): string[] {
  const out: string[] = [];
  const res = new Map(p.resources.map((r) => [r.id, r]));
  const task = new Map(p.tasks.map((t) => [t.id, t]));
  let cost = 0;
  const uses = new Map<string, number>();
  for (const a of plan) {
    const t = task.get(a.taskId)!;
    cost += a.totalCost;
    if (a.action === "defer") continue;
    if (!t.reschedulable && a.assignedStartMin !== t.startMin) out.push(`${t.id}: fixed task moved`);
    const rids = [a.driverId, a.escortId].filter((x): x is string => !!x);
    for (const rid of rids) {
      const r = res.get(rid);
      if (!r) { out.push(`${t.id}: unknown resource ${rid}`); continue; }
      const inWindow = r.availableWindows.some((w) => w.startMin <= a.assignedStartMin && a.assignedEndMin <= w.endMin);
      if (!inWindow) out.push(`${t.id}: ${rid} not available then`);
      uses.set(rid, (uses.get(rid) ?? 0) + 1);
    }
    if (t.needsDriver && a.action !== "delegate_transport" && !a.driverId) out.push(`${t.id}: needs a driver, none`);
    if (t.needsMedicalEscort && !a.escortId && !a.driverId) out.push(`${t.id}: needs a medical escort, none`);
  }
  for (const [rid, n] of uses) {
    const cap = res.get(rid)?.maxAssignments;
    if (cap !== undefined && n > cap) out.push(`${rid}: ${n} jobs over cap ${cap}`);
  }
  if (cost > p.budgetHeadroom + 1e-6) out.push(`cost ${cost} over budget ${p.budgetHeadroom}`);
  const live = plan.filter((a) => a.action !== "defer");
  for (let i = 0; i < live.length; i++) {
    for (let j = i + 1; j < live.length; j++) {
      const a = live[i], b = live[j];
      if (!overlap(a, b)) continue;
      if (a.ownerUserId === b.ownerUserId) out.push(`${a.taskId}/${b.taskId}: same person twice`);
      if (a.subjectName && a.subjectName === b.subjectName && !a.subjectNotPresent && !b.subjectNotPresent) out.push(`${a.taskId}/${b.taskId}: same subject twice`);
      const ra = [a.driverId, a.escortId].filter(Boolean), rb = [b.driverId, b.escortId].filter(Boolean);
      if (ra.some((x) => rb.includes(x))) out.push(`${a.taskId}/${b.taskId}: resource double-booked`);
    }
  }
  return out;
}

/** Best plan by brute force; null when more than `cap` combinations. */
function reference(p: FamilyOrProblem, cap = 300_000): { score: number; feasible: number } | null {
  const { candidates } = buildFamilyCandidates(p);
  const total = candidates.reduce((n, c) => n * Math.max(1, c.length), 1);
  if (total > cap) return null;
  let best = -Infinity, feasible = 0;
  const pick: number[] = new Array(candidates.length).fill(0);
  const walk = (i: number) => {
    if (i === candidates.length) {
      const plan = pick.map((k, t) => candidates[t][k].assignment);
      if (violations(p, plan).length === 0) {
        feasible++;
        best = Math.max(best, pick.reduce((n, k, t) => n + candidates[t][k].scoreDelta, 0));
      }
      return;
    }
    for (let k = 0; k < candidates[i].length; k++) { pick[i] = k; walk(i + 1); }
  };
  walk(0);
  return { score: Math.round(best * 100) / 100, feasible };
}

function rng(seed: number) {
  return () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648);
}

function randomProblem(seed: number): FamilyOrProblem {
  const r = rng(seed), pick = <T>(xs: readonly T[]) => xs[Math.floor(r() * xs.length)];
  const tiers: PriorityTier[] = ["fixed_critical", "work_commitment", "routine_outing", "routine_outing", "emergency_health"];
  const people = ["dad", "mum", "gran", "son", "kid1"];
  const n = 4 + Math.floor(r() * 6);
  const tasks: FamilyOrTask[] = Array.from({ length: n }, (_, i) => {
    const tier = i === 0 ? "fixed_critical" : pick(tiers.slice(0, 4));
    const start = 7 * 60 + Math.floor(r() * 12) * 60, dur = pick([30, 45, 60, 90]);
    const routine = tier === "routine_outing";
    return {
      id: `t${i}`, title: `t${i}`, ownerUserId: pick(people), subjectName: pick(["", "gran", "kid1"]),
      startMin: start, endMin: start + dur, priorityTier: tier, reschedulable: routine,
      ...(routine ? { shiftOptionsMin: [60, 120, -60] } : {}),
      needsDriver: r() < 0.5, needsMedicalEscort: tier === "fixed_critical" && r() < 0.4,
      estimatedCost: pick([0, 0, 50, 150, 300]), delegateTransportCost: pick([60, 120, 200]),
    };
  });
  const resources: FamilyOrResource[] = [];
  const drivers = 1 + Math.floor(r() * 2);
  for (let d = 0; d < drivers; d++) {
    const a = 7 * 60 + Math.floor(r() * 6) * 60;
    resources.push({ id: `drv${d}`, name: `drv${d}`, kind: "driver", canDrive: true,
      availableWindows: [{ startMin: a, endMin: Math.min(1440, a + 6 * 60) }], ...(r() < 0.3 ? { maxAssignments: 2 } : {}) });
  }
  if (r() < 0.6) resources.push({ id: "esc0", name: "esc0", kind: "escort", canEscortMedical: true, availableWindows: [{ startMin: 8 * 60, endMin: 20 * 60 }] });
  return { familyId: "f", coordinatorUserId: "dad", members: [], tasks, resources, budgetHeadroom: pick([0, 150, 300, 600]), currency: "EGP" };
}

/** The owner's example as the model can hold it: one house driver, a tight budget. */
export function ownerCase(): FamilyOrProblem {
  const t = (id: string, owner: string, subject: string, s: number, e: number, tier: PriorityTier, extra: Partial<FamilyOrTask> = {}): FamilyOrTask =>
    ({ id, title: id, ownerUserId: owner, subjectName: subject, startMin: s, endMin: e, priorityTier: tier, reschedulable: tier === "routine_outing", ...extra });
  return {
    familyId: "f", coordinatorUserId: "dad", members: [], budgetHeadroom: 250, currency: "EGP",
    tasks: [
      t("dad_meeting", "dad", "", 600, 720, "work_commitment"),
      t("gran_doctor", "mum", "gran", 630, 690, "fixed_critical", { needsDriver: true, needsMedicalEscort: true, estimatedCost: 150, delegateTransportCost: 120 }),
      t("kids_school_pickup", "mum", "kid1", 810, 840, "fixed_critical", { needsDriver: true, delegateTransportCost: 80 }),
      t("son_gym", "son", "", 660, 750, "routine_outing", { shiftOptionsMin: [120, 240, -120] }),
      t("medicine_before_18", "son", "", 720, 765, "routine_outing", { needsDriver: true, shiftOptionsMin: [60, 180, 300], delegateTransportCost: 60, estimatedCost: 90 }),
      t("groceries", "mum", "", 660, 750, "routine_outing", { needsDriver: true, shiftOptionsMin: [120, 360, -120], delegateTransportCost: 60, estimatedCost: 200 }),
    ],
    resources: [
      { id: "car_dad", name: "the family car, with dad", kind: "driver", canDrive: true, availableWindows: [{ startMin: 420, endMin: 600 }, { startMin: 720, endMin: 1320 }] },
      { id: "mum_escort", name: "mum", kind: "escort", canEscortMedical: true, availableWindows: [{ startMin: 480, endMin: 1200 }] },
    ],
  };
}

Deno.test("family optimizer vs brute force on 300 random family days", async () => {
  let compared = 0, engineFeasible = 0, engineOptimal = 0, milpOptimal = 0, milpChanged = 0, noPlanButFeasible = 0, skipped = 0;
  let gapSum = 0, gapMax = 0;
  const bad: string[] = [];
  for (let seed = 1; seed <= 300; seed++) {
    const p = randomProblem(seed);
    const ref = reference(p);
    if (!ref) { skipped++; continue; }
    const eng = solveFamilyScheduleConflicts(p, { enabled: true, maxAlternatives: 2 });
    const milp = await solveFamilyScheduleConflictsMilp(p, { enabled: true, milp: true, maxAlternatives: 2 });
    if (!eng.ok) { if (ref.feasible > 0) noPlanButFeasible++; continue; }
    compared++;
    const v = violations(p, eng.optimalPlan.assignments);
    if (v.length === 0) engineFeasible++; else if (bad.length < 5) bad.push(`seed ${seed}: ${v.join("; ")}`);
    const gap = ref.feasible > 0 ? Math.max(0, ref.score - eng.optimalPlan.score) : 0;
    if (gap < 0.01) engineOptimal++;
    gapSum += gap; gapMax = Math.max(gapMax, gap);
    if (milp.ok) {
      if (ref.feasible === 0 || ref.score - milp.optimalPlan.score < 0.01) milpOptimal++;
      if (milp.optimalPlan.score > eng.optimalPlan.score + 0.01) milpChanged++;
    }
  }
  console.log(JSON.stringify({ compared, skipped, engineFeasible, engineOptimal, milpOptimal, milpChanged, noPlanButFeasible,
    meanGap: compared ? Math.round(gapSum / compared * 100) / 100 : 0, maxGap: Math.round(gapMax * 100) / 100, bad }));
  assertEquals({ feasible: engineFeasible, optimal: engineOptimal, noPlanButFeasible }, { feasible: compared, optimal: compared, noPlanButFeasible: 0 });
});

// Known model gap (audit 2 Jan 2027): the budget is a hard cap, so the plan defers the grandmother's doctor
// rather than go 20 over «المتاح», and "medicine before 18:00" is not a deadline. The test logs the decision.
Deno.test("the owner's composite family day", async () => {
  const p = ownerCase();
  const ref = reference(p)!;
  const eng = solveFamilyScheduleConflicts(p, { enabled: true, maxAlternatives: 2 });
  const milp = await solveFamilyScheduleConflictsMilp(p, { enabled: true, milp: true, maxAlternatives: 2 });
  const show = (r: typeof eng, q: FamilyOrProblem = p) => r.ok
    ? { score: r.optimalPlan.score, cost: r.optimalPlan.totalCost, alternatives: r.alternativePlans.length,
        plan: r.optimalPlan.assignments.map((a) => `${a.taskId}:${a.action}@${a.assignedStartMin}${a.driverId ? "/" + a.driverId : ""}${a.escortId ? "/" + a.escortId : ""}`),
        violations: violations(q, r.optimalPlan.assignments) }
    : { failed: r.reason };
  console.log(JSON.stringify({ reference: ref, engine: show(eng), milp: show(milp) }));
  // A moved appointment: the doctor moves to 13:30, on top of the school pickup.
  const moved = { ...p, tasks: p.tasks.map((t) => t.id === "gran_doctor" ? { ...t, startMin: 810, endMin: 870 } : t) };
  const e2 = solveFamilyScheduleConflicts(moved, { enabled: true, maxAlternatives: 2 });
  console.log(JSON.stringify({ moved: { reference: reference(moved), engine: show(e2, moved) } }));
  const richer = { ...p, budgetHeadroom: 300 };
  console.log(JSON.stringify({ budget300: { reference: reference(richer), engine: show(solveFamilyScheduleConflicts(richer, { enabled: true, maxAlternatives: 2 }), richer) } }));
});

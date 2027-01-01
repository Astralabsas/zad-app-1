// Measures whether ZAD_OR_MILP changes a day-plan decision: same problem through the default engine and the MILP path.
// Proof level 1: made-up fixtures, not production. The rows print at the end (run with --allow-all, read the "MILP_TABLE" lines).
import { assert, assertEquals } from "jsr:@std/assert@1";
import type { FamilyOrProblem, FamilyOrResource, FamilyOrSolveResult, FamilyOrTask, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { milpPick, solveFamilyScheduleConflictsMilp } from "../_shared/or/familyMilp.ts";
import { solveLp } from "../_shared/or/lp.ts";
import { appt, doctor, family, med, milk, outing } from "./familyDayFixture.ts";

const rows: string[] = [];
const DAY = [{ startMin: 360, endMin: 1320 }];
const driver: FamilyOrResource = { id: "drv", name: "السواق", kind: "driver", availableWindows: DAY, canDrive: true };
const mom: FamilyOrResource = { id: "res-mom", name: "ماما", kind: "parent", availableWindows: DAY, canEscortMedical: true };
const task = (id: string, startMin: number, priorityTier: FamilyOrTask["priorityTier"], more: Partial<FamilyOrTask> = {}): FamilyOrTask => ({
  id, title: id, ownerUserId: "u-dad", subjectName: "", startMin, endMin: startMin + 60, priorityTier, reschedulable: priorityTier === "routine_outing",
  ...(priorityTier === "routine_outing" ? { shiftOptionsMin: [60, 120, -60] } : {}), ...more,
});
const problem = (tasks: FamilyOrTask[], budgetHeadroom: number, resources: FamilyOrResource[] = [driver, mom]): FamilyOrProblem => ({
  familyId: "f", coordinatorUserId: "u-dad", members: [], tasks, resources, budgetHeadroom, currency: "EGP",
});

// Shaped like the exam problems in scripts/qa/family_problems.json (p7, p8, p9); the numbers are made up.
const CASES: Record<string, FamilyOrProblem> = {
  "p7 desert trip, gear, budget 1200": problem([
    task("gear shopping", 600, "routine_outing", { estimatedCost: 500 }),
    task("desert trip", 900, "routine_outing", { estimatedCost: 600, needsDriver: true, delegateTransportCost: 150 }),
    task("doctor dad pressure", 930, "fixed_critical", { estimatedCost: 150, domain: "medical" }),
  ], 1200),
  "p8 dad away, grandma heart, school drop-off, budget 400": problem([
    task("grandma heart", 540, "emergency_health", { needsDriver: true, needsMedicalEscort: true, preferredEscortIds: ["res-mom"], estimatedCost: 300, domain: "medical" }),
    task("school drop-off", 540, "fixed_critical", { needsDriver: true, delegateTransportCost: 60, estimatedCost: 0 }),
    task("club outing", 540, "routine_outing", { estimatedCost: 250 }),
  ], 400),
  "p9 guests dinner, broken AC, budget 250": problem([
    task("fix AC", 600, "routine_outing", { estimatedCost: 350 }),
    task("buy dinner food", 660, "routine_outing", { estimatedCost: 120 }),
    task("guests dinner", 1140, "fixed_critical", { estimatedCost: 0 }),
  ], 250),
  "tight budget, two outings clash": problem([
    task("outing A", 600, "routine_outing", { estimatedCost: 200 }),
    task("outing B", 600, "routine_outing", { estimatedCost: 300 }),
    task("work call", 630, "work_commitment"),
  ], 450),
};

const info = (r: Extract<FamilyOrSolveResult, { ok: true }>) => {
  const a = r.optimalPlan.assignments, load = new Map<string, number>();
  for (const x of a) for (const w of [x.ownerUserId, x.driverId, x.escortId]) if (w) load.set(w, (load.get(w) ?? 0) + 1);
  const n = [...load.values()];
  return { score: r.optimalPlan.score, cost: r.optimalPlan.totalCost, spread: n.length ? Math.max(...n) - Math.min(...n) : 0, options: 1 + r.alternativePlans.length,
    key: a.map((x) => `${x.taskId}:${x.action}@${x.assignedStartMin}`).join(" "), a };
};
const kept = (a: TaskAssignment[], tiers: string[]) => a.filter((x) => tiers.includes(x.priorityTier) && x.action === "keep").map((x) => x.taskId);

for (const [name, p] of Object.entries(CASES)) {
  Deno.test(`MILP vs default: ${name}`, async () => {
    const d = await solveFamilyScheduleConflictsMilp(p, { maxAlternatives: 4, milp: false });
    const m = await solveFamilyScheduleConflictsMilp(p, { maxAlternatives: 4, milp: true });
    assert(d.ok && m.ok, "both paths return a plan");
    const a = info(d), b = info(m);
    assert(a.options >= 1 && b.options >= 1);
    // Hard constraints the default respects: budget, and the critical/medical tasks it keeps are still kept.
    if (a.cost <= p.budgetHeadroom) assert(b.cost <= p.budgetHeadroom, "MILP broke the budget");
    const crit = ["emergency_health", "fixed_critical"];
    for (const id of kept(a.a, crit)) assert(kept(b.a, crit).includes(id), `MILP dropped ${id}`);
    const all = [a, b].flatMap((x) => x.a);
    assert(all.every((x) => x.priorityTier !== "emergency_health" || x.action !== "defer"));
    const ran = (await milpPick(p, solveLp)) !== null; // false = MILP gave up and the engine plan stood
    const cheapest = Math.min(d.optimalPlan.totalCost, ...d.alternativePlans.map((x) => x.totalCost));
    rows.push(`${name} | default: score ${a.score} cost ${a.cost} spread ${a.spread} options ${a.options} cheapest=${a.cost === cheapest} | milp: score ${b.score} cost ${b.cost} spread ${b.spread} options ${b.options} | milp solved=${ran} | differ=${a.key !== b.key}`);
  });
}

// The whole tool on a made-up home (the fixture file), with the flag off and on.
const HOUSES: Record<string, Parameters<typeof family>[0]> = {
  "home: doctor and outing, same evening": { appts: [doctor(), outing], available: 800 },
  "home: doctor, outing, driver trip at 17:00, tight money": { appts: [doctor(), outing], trips: [["مشوار السواق", "17:00"]], available: 500 },
  "home: medicine running out and milk": { appts: [outing], meds: [med()], stock: [milk], available: 800 },
  "home: two outings and a doctor, no money known": { appts: [doctor(), outing, appt("عزومة", "19:30", { expected_cost: 300 })], available: null },
};
for (const [name, h] of Object.entries(HOUSES)) {
  Deno.test(`tool text with ZAD_OR_MILP off vs on: ${name}`, async () => {
    Deno.env.set("ZAD_FAMILY_MESH", "1");
    Deno.env.delete("ZAD_OR_MILP");
    const off = await family(h).plan();
    Deno.env.set("ZAD_OR_MILP", "1");
    let on: string;
    try { on = await family(h).plan(); } finally { Deno.env.delete("ZAD_OR_MILP"); }
    assert(off.length > 0 && on.length > 0);
    assert(!off.startsWith("مرفوض") && !on.startsWith("مرفوض"), "both answer");
    // A medicine or doctor part in the default answer must still be in the MILP answer.
    for (const w of ["دواء الضغط", "دكتور الأطفال"]) assertEquals(off.includes(w), on.includes(w), w);
    const cost = (t: string) => t.match(/إجمالي[^\n]*/)?.[0] ?? "";
    rows.push(`${name} | text identical=${off === on} | default total line: ${cost(off)} | milp total line: ${cost(on)}`);
  });
}

Deno.test("print the measured table", () => { for (const r of rows) console.log("MILP_TABLE " + r); });

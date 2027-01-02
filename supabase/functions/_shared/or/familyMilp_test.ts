import { assert, assertEquals } from "jsr:@std/assert@1";
import type { MeshMember } from "../familyAgentMesh.ts";
import {
  buildFamilyCandidates,
  type CandidateOption,
  type FamilyOrProblem,
  type FamilyOrResource,
  type FamilyOrTask,
  isFamilyPlanFeasible,
  OVER_BUDGET_PENALTY,
  overBudgetBy,
  type PriorityTier,
  solveFamilyScheduleConflicts,
} from "../familyOrOptimizer.ts";
import { MILP_MAX_TASKS, milpPick, solveFamilyScheduleConflictsMilp } from "./familyMilp.ts";
import { type LpModel, solveLp } from "./lp.ts";

const FAM = "11111111-1111-4111-8111-111111111111";
const member = (userId: string, alias: string, extra: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: `m-${userId}`, familyId: FAM, alias, role: "member", memberKind: "adult", chatId: null, ...extra }) as MeshMember;
const MOM = member("u-mom", "موني", { role: "admin", memberKind: "parent", householdRole: "mother", gender: "female", chatId: 1 });
const AHMED = member("u-ahmed", "أحمد", { role: "child", memberKind: "child", personId: "p-ahmed", birthYear: 2014 });
const GRANDMA = member("u-grandma", "تيتة", { memberKind: "elder", personId: "p-grandma" });
const DAD = member("u-dad", "طارق", { role: "parent", memberKind: "parent", householdRole: "father", gender: "male", chatId: 2 });
const MEMBERS = [MOM, DAD, AHMED, GRANDMA];
const DAY = [{ startMin: 360, endMin: 1320 }];
const DRIVER: FamilyOrResource = { id: "res-driver", name: "عم حسن", kind: "driver", availableWindows: DAY };
const MOM_ESC: FamilyOrResource = { id: "res-mom", name: "موني", kind: "parent", availableWindows: DAY, canEscortMedical: true };

// نفس سيناريو التيتة والامتحان والسواق والميزانية في familyOrOptimizer_test.ts.
const scenario = (): FamilyOrProblem => ({
  familyId: FAM,
  coordinatorUserId: MOM.userId,
  members: MEMBERS,
  resources: [DRIVER, MOM_ESC],
  budgetHeadroom: 400,
  tasks: [
    {
      id: "t-grandma-doc", title: "دكتور قلب تيتة", ownerUserId: GRANDMA.userId, subjectPersonId: "p-grandma", subjectName: "تيتة",
      startMin: 540, endMin: 630, priorityTier: "emergency_health", reschedulable: false, needsDriver: true,
      needsMedicalEscort: true, preferredEscortIds: [MOM_ESC.id], estimatedCost: 300, domain: "medical",
    },
    {
      id: "t-ahmed-exam", title: "امتحان أحمد", ownerUserId: AHMED.userId, subjectPersonId: "p-ahmed", subjectName: "أحمد",
      startMin: 540, endMin: 630, priorityTier: "fixed_critical", reschedulable: false, needsDriver: true,
      estimatedCost: 0, delegateTransportCost: 80, domain: "child_driver_trip",
    },
    {
      id: "t-dad-outing", title: "خروجة النادي", ownerUserId: DAD.userId, subjectName: "طارق", startMin: 540, endMin: 630,
      priorityTier: "routine_outing", reschedulable: true, estimatedCost: 250, shiftOptionsMin: [120], domain: "schedule",
    },
  ],
});

const on = { enabled: true };
const asString = (r: unknown) => JSON.stringify(r);

Deno.test("named scenario: solver reports optimal, plan has no clash and equals the engine's best score", async () => {
  const problem = scenario();
  let status = "";
  const spy = async (m: LpModel) => {
    const r = await solveLp(m);
    status = r.status;
    return r;
  };
  const pick = await milpPick(problem, spy);
  assertEquals(status, "optimal");
  assert(pick !== null && isFamilyPlanFeasible(problem, pick));
  const engine = solveFamilyScheduleConflicts(problem, on);
  assert(engine.ok);
  const score = Math.round(pick.reduce((n, c) => n + c.scoreDelta, 0) * 100) / 100;
  assertEquals(score, engine.optimalPlan.score);
  const cost = pick.reduce((n, c) => n + c.assignment.totalCost, 0);
  assertEquals(cost, 380);
  const res = await solveFamilyScheduleConflictsMilp(problem, { ...on, milp: true });
  assert(res.ok);
  const by = new Map(res.optimalPlan.assignments.map((a) => [a.taskId, a.action]));
  assertEquals([by.get("t-grandma-doc"), by.get("t-ahmed-exam"), by.get("t-dad-outing")], ["keep", "delegate_transport", "defer"]);
});

// مولّد بذرة ثابتة (mulberry32).
function rng(seed: number) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function genProblem(seed: number, n: number): FamilyOrProblem {
  const r = rng(seed);
  const int = (k: number) => Math.floor(r() * k);
  const tiers: PriorityTier[] = ["emergency_health", "fixed_critical", "work_commitment", "routine_outing"];
  const owners = [MOM, DAD, AHMED, GRANDMA];
  const tasks: FamilyOrTask[] = Array.from({ length: n }, (_, i) => {
    const startMin = 480 + int(4) * 60;
    const resched = r() < 0.5;
    return {
      id: `t${i}`, title: `مهمة ${i}`, ownerUserId: owners[int(owners.length)].userId, subjectName: `s${int(3)}`,
      startMin, endMin: startMin + 60 + int(2) * 30, priorityTier: tiers[int(4)], reschedulable: resched,
      needsDriver: r() < 0.5, needsEscort: r() < 0.3, estimatedCost: int(4) * 100,
      delegateTransportCost: r() < 0.5 ? 50 + int(100) : undefined, shiftOptionsMin: resched ? [60, -60, 30] : undefined,
    };
  });
  const resources: FamilyOrResource[] = [DRIVER, MOM_ESC, <FamilyOrResource> { id: "res-dad", name: "طارق", kind: "parent", canDrive: true, availableWindows: DAY, maxAssignments: 1 + int(2) }]
    .slice(0, 1 + int(3));
  return { familyId: FAM, coordinatorUserId: MOM.userId, members: MEMBERS, tasks, resources, budgetHeadroom: 100 + int(8) * 100 };
}

function bruteBest(problem: FamilyOrProblem): number | null {
  const { candidates } = buildFamilyCandidates(problem);
  let best: number | null = null;
  const chosen: CandidateOption[] = [];
  const go = (i: number, score: number) => {
    if (i === candidates.length) {
      score -= OVER_BUDGET_PENALTY * overBudgetBy(chosen.map((c) => c.assignment), problem.budgetHeadroom);
      if (best === null || score > best) best = score;
      return;
    }
    for (const c of candidates[i]) {
      chosen.push(c);
      if (isFamilyPlanFeasible(problem, chosen)) go(i + 1, score + c.scoreDelta);
      chosen.pop();
    }
  };
  go(0, 0);
  return best === null ? null : Math.round(best * 100) / 100;
}

Deno.test("generated cases: MILP equals brute force and is never worse than the engine", async () => {
  let cases = 0, beat = 0;
  for (let seed = 1; seed <= 60; seed++) {
    const problem = genProblem(seed, 2 + (seed % 4));
    const brute = bruteBest(problem);
    const pick = await milpPick(problem, solveLp);
    assert(pick !== null, `seed ${seed}: no pick`);
    const score = Math.round((pick.reduce((n, c) => n + c.scoreDelta, 0) -
      OVER_BUDGET_PENALTY * overBudgetBy(pick.map((c) => c.assignment), problem.budgetHeadroom)) * 100) / 100;
    assert(Math.abs(score - brute!) < 0.011, `seed ${seed}: milp ${score} brute ${brute}`);
    const engine = solveFamilyScheduleConflicts(problem, on);
    assert(engine.ok);
    assert(score >= engine.optimalPlan.score - 1e-9, `seed ${seed}: worse than engine`);
    const res = await solveFamilyScheduleConflictsMilp(problem, { ...on, milp: true });
    assert(res.ok && res.optimalPlan.score >= engine.optimalPlan.score);
    if (score > engine.optimalPlan.score) beat++;
    cases++;
  }
  console.log(`family-milp generated cases=${cases} milp_beat_engine=${beat}`);
});

Deno.test("beyond the engine's exact size (11 tasks) the MILP plan wins and stays feasible", async () => {
  let beat = 0, cases = 0;
  for (let seed = 100; seed < 110; seed++) {
    const problem = genProblem(seed, 11);
    const engine = solveFamilyScheduleConflicts(problem, on);
    const res = await solveFamilyScheduleConflictsMilp(problem, { ...on, milp: true });
    if (!engine.ok) continue;
    assert(res.ok && res.optimalPlan.score >= engine.optimalPlan.score);
    cases++;
    if (res.optimalPlan.score > engine.optimalPlan.score) beat++;
    assertEquals(res.optimalPlan.assignments.length, 11);
  }
  console.log(`family-milp 11-task cases=${cases} milp_beat_engine=${beat}`);
});

Deno.test("infeasible, other status, solver error and caps all fall back to the engine plan", async () => {
  const problem = scenario();
  const engine = asString(solveFamilyScheduleConflicts(problem, on));
  const solvers = [
    () => Promise.resolve({ status: "infeasible" as const, objective: null, values: {} }),
    () => Promise.resolve({ status: "other" as const, objective: null, values: {} }),
    () => Promise.resolve({ status: "optimal" as const, objective: 1, values: {} }), // مفيش اختيار = مرفوض
    () => Promise.reject(new Error("wasm")),
  ];
  for (const solve of solvers) {
    assertEquals(asString(await solveFamilyScheduleConflictsMilp(problem, { ...on, milp: true, solve })), engine);
  }
  const big = genProblem(7, MILP_MAX_TASKS + 1);
  let called = 0;
  const solve = (m: LpModel) => (called++, solveLp(m));
  assertEquals(await milpPick(big, solve), null);
  assertEquals(called, 0);
});

Deno.test("an over-budget answer from the solver is rejected by the engine's own check", async () => {
  const problem = scenario();
  // بنختار الاختيار الأول (الأعلى نقاط) لكل مهمة: كلهم "keep" فيتخطوا الميزانية والسواق.
  const firsts = new Set<string>();
  let k = 0;
  for (const list of buildFamilyCandidates(problem).candidates) {
    firsts.add(`x${k}`);
    k += list.length;
  }
  const lie = (m: LpModel) =>
    Promise.resolve({
      status: "optimal" as const,
      objective: 0,
      values: Object.fromEntries(m.vars.map((v) => [v.name, firsts.has(v.name) ? 1 : 0])),
    });
  assertEquals(await milpPick(problem, lie), null);
  const res = await solveFamilyScheduleConflictsMilp(problem, { ...on, milp: true, solve: lie });
  assertEquals(asString(res), asString(solveFamilyScheduleConflicts(problem, on)));
});

Deno.test("flag off: identical output and the solver is never called", async () => {
  let called = 0;
  const solve = (m: LpModel) => (called++, solveLp(m));
  for (const seed of [1, 2, 3]) {
    const problem = genProblem(seed, 4);
    const before = Deno.env.get("ZAD_OR_MILP");
    Deno.env.delete("ZAD_OR_MILP");
    try {
      assertEquals(
        asString(await solveFamilyScheduleConflictsMilp(problem, { ...on, solve })),
        asString(solveFamilyScheduleConflicts(problem, on)),
      );
      assertEquals(
        asString(await solveFamilyScheduleConflictsMilp(problem, { ...on, milp: false, solve })),
        asString(solveFamilyScheduleConflicts(problem, on)),
      );
    } finally {
      if (before !== undefined) Deno.env.set("ZAD_OR_MILP", before);
    }
  }
  assertEquals(called, 0);
});

Deno.test("ties resolve the same way on every run", async () => {
  const problem = genProblem(5, 5);
  const first = asString(await solveFamilyScheduleConflictsMilp(problem, { ...on, milp: true }));
  for (let i = 0; i < 5; i++) {
    assertEquals(asString(await solveFamilyScheduleConflictsMilp(problem, { ...on, milp: true })), first);
  }
  // لو المساواة بين خطتين، خطة المحرك هي اللي بتفضل.
  const engine = asString(solveFamilyScheduleConflicts(scenario(), on));
  assertEquals(asString(await solveFamilyScheduleConflictsMilp(scenario(), { ...on, milp: true })), engine);
});

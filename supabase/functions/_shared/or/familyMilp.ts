// ٨.٧: مسار MILP دقيق لتعارضات يوم العيلة (ZAD_OR_MILP، الافتراضي OFF). نفس مرشحين المحرك ونفس أوزانه:
// متغير ثنائي لكل (مهمة، اختيار)، اختيار واحد بالظبط لكل مهمة، تعارض زوجي، حد موارد، وسقف ميزانية.
// مفيش حد غير خطي في ترتيب المحرك (الـharmony مجرد عرض)، فالنموذج بيطابقه. أي حاجة غريبة = خطة المحرك زي ما هي.
import {
  buildFamilyCandidates,
  type CandidateOption,
  type FamilyOrProblem,
  type FamilyOrSolveResult,
  isCriticalTier,
  isFamilyPlanFeasible,
  OVER_BUDGET_PENALTY,
  overBudgetBy,
  solveFamilyScheduleConflicts,
} from "../familyOrOptimizer.ts";
import type { LpConstraint, LpModel, LpResult } from "./lp.ts";

export const OR_MILP_FLAG = "ZAD_OR_MILP";
export const orMilpEnabled = (): boolean => Deno.env.get(OR_MILP_FLAG) === "1";

/** سقف الشغل: فوقه نرجع لخطة المحرك. */
export const MILP_MAX_TASKS = 12;
export const MILP_MAX_OPTIONS = 150;
export const MILP_MAX_CONFLICTS = 3000;

type Solve = (m: LpModel) => Promise<LpResult>;

const r2 = (n: number) => Math.round(n * 100) / 100;
const r4 = (n: number) => Math.round(n * 1e4) / 1e4;

/** بيحل بـMILP ويرجّع الاختيارات (واحد لكل مهمة بترتيب المحرك) أو null لو مفيش حل مثبت. */
export async function milpPick(problem: FamilyOrProblem, solve: Solve): Promise<CandidateOption[] | null> {
  const { tasks, candidates } = buildFamilyCandidates(problem);
  const flat: Array<{ task: number; cand: CandidateOption }> = [];
  candidates.forEach((list, task) => list.forEach((cand) => flat.push({ task, cand })));
  if (tasks.length === 0 || tasks.length > MILP_MAX_TASKS || flat.length > MILP_MAX_OPTIONS) return null;

  const name = (k: number) => `x${k}`;
  const constraints: LpConstraint[] = [];
  tasks.forEach((_, t) => {
    const terms: Record<string, number> = {};
    flat.forEach((f, k) => {
      if (f.task === t) terms[name(k)] = 1;
    });
    constraints.push({ name: `t${t}`, terms, op: "=", rhs: 1 });
  });
  // الميزانية: الحرج ممكن يعدّي المتاح (ov = max(0, حرج − المتاح) بالظبط عن طريق y)، والباقي جوه اللي فاضل بعده.
  const B = problem.budgetHeadroom, costOf = (f: { cand: CandidateOption }) => f.cand.assignment.totalCost;
  const crit = (f: { cand: CandidateOption }) => isCriticalTier(f.cand.assignment.priorityTier);
  const all: Record<string, number> = {}, critOnly: Record<string, number> = {};
  flat.forEach((f, k) => {
    if (costOf(f) <= 0) return;
    all[name(k)] = costOf(f);
    if (crit(f)) critOnly[name(k)] = costOf(f);
  });
  const M = Object.values(all).reduce((n, c) => n + c, 0) + Math.abs(B) + 1;
  const extraVars: Array<{ name: string; lb?: number; ub?: number; integer?: boolean }> = [];
  if (Object.keys(all).length > 0) {
    constraints.push({ name: "bud", terms: { ...all, ov: -1 }, op: "<=", rhs: B });
    if (Object.keys(critOnly).length > 0) {
      extraVars.push({ name: "ov", lb: 0 }, { name: "y", ub: 1, integer: true });
      constraints.push({ name: "ovlo", terms: { ...critOnly, ov: -1 }, op: "<=", rhs: B });
      constraints.push({ name: "ovy", terms: { ov: 1, y: -M }, op: "<=", rhs: 0 });
      constraints.push({ name: "ovhi", terms: { ov: 1, ...Object.fromEntries(Object.entries(critOnly).map(([k, c]) => [k, -c])), y: M }, op: "<=", rhs: M - B });
      constraints.push({ name: "ycr", terms: { ...critOnly, y: -M }, op: "<=", rhs: B });
    } else {
      extraVars.push({ name: "ov", ub: 0 });
    }
  }
  // حد الاستعمال لكل مورد (maxAssignments).
  for (const r of problem.resources) {
    if (r.maxAssignments === undefined) continue;
    const terms: Record<string, number> = {};
    flat.forEach((f, k) => {
      if (f.cand.resourceIds.includes(r.id)) terms[name(k)] = 1;
    });
    if (Object.keys(terms).length > r.maxAssignments) {
      constraints.push({ name: `r${constraints.length}`, terms, op: "<=", rhs: r.maxAssignments });
    }
  }
  // تعارض زوجي بين مهمتين مختلفتين: نفس شرط المحرك بالظبط.
  let conflicts = 0;
  for (let a = 0; a < flat.length; a++) {
    for (let b = a + 1; b < flat.length; b++) {
      if (flat[a].task === flat[b].task) continue;
      if (isFamilyPairOk(flat[a].cand, flat[b].cand)) continue;
      if (++conflicts > MILP_MAX_CONFLICTS) return null;
      constraints.push({ name: `c${conflicts}`, terms: { [name(a)]: 1, [name(b)]: 1 }, op: "<=", rhs: 1 });
    }
  }

  const objective: Record<string, number> = {};
  flat.forEach((f, k) => objective[name(k)] = r4(f.cand.scoreDelta));
  if (extraVars.some((v) => v.name === "ov")) objective.ov = -OVER_BUDGET_PENALTY;
  const vars = [...flat.map((_, k) => ({ name: name(k), ub: 1, integer: true })), ...extraVars];
  const res = await solve({ sense: "max", objective, vars, constraints });
  if (res.status !== "optimal") return null;

  const pick: CandidateOption[] = [];
  for (let t = 0; t < tasks.length; t++) {
    const on = flat.flatMap((f, k) => f.task === t && (res.values[name(k)] ?? 0) > 0.5 ? [f.cand] : []);
    if (on.length !== 1) return null;
    pick.push(on[0]);
  }
  return isFamilyPlanFeasible(problem, pick) ? pick : null;
}

// زوج واحد من غير ميزانية ولا حد موارد: نفس فحص المحرك على خطة من اتنين.
const NO_PROBLEM: FamilyOrProblem = {
  familyId: "", coordinatorUserId: "", members: [], tasks: [], resources: [], budgetHeadroom: Infinity,
};
const isFamilyPairOk = (a: CandidateOption, b: CandidateOption) => isFamilyPlanFeasible(NO_PROBLEM, [a, b]);

/**
 * نفس solveFamilyScheduleConflicts بس لو ZAD_OR_MILP=1 وطلع حل مثبت أحسن من خطة المحرك (أعلى نقاط) بنستعمله.
 * أي خطأ أو حد أو عدم حل = خطة المحرك. والفلاج OFF = نفس الناتج بالظبط ومن غير تحميل الـsolver.
 */
export async function solveFamilyScheduleConflictsMilp(
  problem: FamilyOrProblem,
  opts: { enabled?: boolean; maxAlternatives?: number; milp?: boolean; solve?: Solve } = {},
): Promise<FamilyOrSolveResult> {
  const base = solveFamilyScheduleConflicts(problem, opts);
  if (!base.ok || !(opts.milp ?? orMilpEnabled())) return base;
  try {
    const solve = opts.solve ?? (await import("./lp.ts")).solveLp;
    const pick = await milpPick(problem, solve);
    if (!pick) return base;
    const score = r2(pick.reduce((n, c) => n + c.scoreDelta, 0) - OVER_BUDGET_PENALTY * overBudgetBy(pick.map((c) => c.assignment), problem.budgetHeadroom));
    if (!(score > base.optimalPlan.score)) return base;
    return solveFamilyScheduleConflicts(problem, { ...opts, seedPlan: pick });
  } catch {
    return base;
  }
}

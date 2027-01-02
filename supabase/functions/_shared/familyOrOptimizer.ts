// familyOrOptimizer.ts — Deterministic Household Multi-Agent Operations Research (OR)
// Conflict & Priority Optimizer (connected to familyAgentMesh.ts, flag ZAD_FAMILY_MESH, default OFF).
//
// Zero I/O, zero randomness, zero PII logged.
// Solves multi-member time, escort/driver, and budget collisions via exact constraint-satisfaction
// & weighted priority search, ranks optimal + alternative plans with clear Arabic reasoning ("الأولى والأصح"),
// and converts the winning plan into isolated per-member `zad_agent_handoffs` payloads requiring
// One Door approval for any write or spend.

import { normalizeAr } from "./amazonNeeds.ts";
import {
  buildMemberAgentHandoff,
  familyMeshEnabled,
  formatMemberHandoffCopy,
  resolveMemberLifeProfile,
  type AgentHandoffRecord,
  type FormattedMemberHandoffCopy,
  type HandoffDeliveryPlan,
  type MemberLifeProfile,
  type MeshMember,
} from "./familyAgentMesh.ts";

export type PriorityTier =
  | "emergency_health"
  | "fixed_critical"
  | "work_commitment"
  | "routine_outing";

export const PRIORITY_WEIGHTS: Readonly<Record<PriorityTier, number>> = {
  emergency_health: 1000,
  fixed_critical: 500,
  work_commitment: 200,
  routine_outing: 60,
};

const TIER_LABEL_AR: Readonly<Record<PriorityTier, string>> = {
  emergency_health: "طوارئ صحية",
  fixed_critical: "موعد حرج ثابت",
  work_commitment: "التزام شغل",
  routine_outing: "مشوار عادي",
};

export interface TimeWindow {
  /** Minutes since midnight (0..1440). */
  startMin: number;
  /** Minutes since midnight (0..1440), strictly greater than startMin. */
  endMin: number;
}

export interface FamilyOrTask {
  id: string;
  title: string;
  ownerUserId: string;
  subjectPersonId?: string | null;
  subjectName: string;
  /** True for a parents' meeting where an adult attends without the child. */
  subjectNotPresent?: boolean;
  startMin: number;
  endMin: number;
  priorityTier: PriorityTier;
  reschedulable: boolean;
  needsDriver?: boolean;
  needsEscort?: boolean;
  needsMedicalEscort?: boolean;
  preferredEscortIds?: readonly string[];
  /** Base monetary cost for this task (e.g., doctor visit fee, outing spend). */
  estimatedCost?: number;
  /** Extra transport cost if delegated (e.g., ride-hailing instead of family driver). */
  delegateTransportCost?: number;
  /** Candidate reschedule offsets in minutes (when reschedulable = true). */
  shiftOptionsMin?: readonly number[];
  /** Latest minute the task may end (e.g. medicine before 18:00): no move goes past it. */
  deadlineMin?: number;
  /** Optional domain override for resulting handoff. */
  domain?: "schedule" | "medical" | "child_schedule" | "child_driver_trip" | "general";
  /** Optional interest/activity tags used by scoreFamilyHarmony() (e.g., ["حديقة", "قراءة", "كرة"]). */
  tags?: readonly string[];
  /** Optional list of family member userIds participating in a shared task/outing. */
  participantUserIds?: readonly string[];
}

export interface FamilyOrResource {
  id: string;
  /** Associated Zad userId if this escort/driver is a registered household member. */
  userId?: string | null;
  name: string;
  kind: "driver" | "escort" | "parent";
  availableWindows: readonly TimeWindow[];
  canDrive?: boolean;
  canEscortMedical?: boolean;
  maxAssignments?: number;
  /** Tasks this person already said no to: they are not asked for them again today. */
  declinedTaskIds?: readonly string[];
}

export interface FamilyOrProblem {
  familyId: string;
  coordinatorUserId: string;
  members: readonly MeshMember[];
  tasks: readonly FamilyOrTask[];
  resources: readonly FamilyOrResource[];
  /** Maximum total spend allowed across the optimized plan (>= 0). */
  budgetHeadroom: number;
  currency?: string;
}

export type CollisionKind =
  | "time_collision"
  | "resource_collision"
  | "budget_collision"
  | "energy_or_need_collision";

export interface DetectedCollision {
  kind: CollisionKind;
  taskIds: string[];
  detailAr: string;
}

export interface FamilyHarmonyScore {
  /** Overall 0..100 family harmony index. */
  score: number;
  /** Number of distinct family members whose interests are satisfied by active plans. */
  satisfiedMemberCount: number;
  /** Total matched interest hits across active tasks. */
  matchedInterestHits: number;
  /** True when zero elder rest/meds or teen study blocks are violated. */
  protectedBlocksRespected: boolean;
  /** True when totalCost <= budgetHeadroom. */
  withinBudget: boolean;
  summaryAr: string;
}

export type AssignmentAction = "keep" | "shift" | "delegate_transport" | "defer";

export interface TaskAssignment {
  taskId: string;
  taskTitle: string;
  ownerUserId: string;
  subjectPersonId: string | null;
  subjectName: string;
  subjectNotPresent?: boolean;
  priorityTier: PriorityTier;
  action: AssignmentAction;
  assignedStartMin: number;
  assignedEndMin: number;
  driverId: string | null;
  driverName: string | null;
  escortId: string | null;
  escortName: string | null;
  totalCost: number;
  /** Any write, reschedule, assignment, or spend requires explicit One Door approval. */
  requiresOneDoorApproval: boolean;
}

/** Health and fixed critical dates: the budget is never a reason to drop them. */
export const isCriticalTier = (t: PriorityTier): boolean => t === "emergency_health" || t === "fixed_critical";

/** Over its tier's other tasks, less than the gap to the next tier. */
export const MEDICAL_BONUS = 100;
export const isMedicalTask = (t: Pick<FamilyOrTask, "domain" | "needsMedicalEscort">): boolean =>
  t.domain === "medical" || t.needsMedicalEscort === true;

/** What one unit of money over «المتاح» weighs: enough to prefer the cheaper way, never enough to drop a critical task for a normal price. */
export const OVER_BUDGET_PENALTY = 0.1;

/** How far critical spending goes over the budget. Other spending never may. */
export function overBudgetBy(assignments: readonly TaskAssignment[], budgetHeadroom: number): number {
  const critical = assignments.reduce((n, a) => n + (a.action !== "defer" && isCriticalTier(a.priorityTier) ? a.totalCost : 0), 0);
  return Math.max(0, Math.round((critical - budgetHeadroom) * 100) / 100);
}

export interface FamilyOrPlan {
  rank: number;
  score: number;
  harmonyScore: FamilyHarmonyScore;
  totalCost: number;
  remainingBudget: number;
  /** Critical spending above the budget: the plan shows it and asks before spending it. */
  overBudgetBy: number;
  assignments: TaskAssignment[];
  summaryAr: string;
}

export interface MemberPlanHandoff {
  recipientUserId: string;
  recipientName: string;
  taskId: string;
  action: AssignmentAction;
  requiresOneDoorApproval: boolean;
  oneDoorReason: "spend" | "reschedule" | "escort_or_driver_assign" | "confirm_reminder";
  deliveryPlan: HandoffDeliveryPlan;
  handoff: AgentHandoffRecord;
  /** Isolated Arabic message containing ONLY this member's own action. */
  memberActionAr: string;
  /** Age-, interest-, and needs-adapted copy for the recipient's own Zad agent. */
  formattedCopy: FormattedMemberHandoffCopy;
}

export type FamilyOrSolveResult =
  | {
    ok: true;
    collisions: DetectedCollision[];
    optimalPlan: FamilyOrPlan;
    alternativePlans: FamilyOrPlan[];
    reasoningAr: string;
    memberHandoffs: MemberPlanHandoff[];
  }
  | {
    ok: false;
    reason: "flag_disabled" | "invalid_input" | "no_feasible_plan";
    messageAr: string;
  };

// ── Time & Resource Helpers ─────────────────────────────────────────────────────────────────

function overlaps(aStart: number, aEnd: number, bStart: number, bEnd: number): boolean {
  return aStart < bEnd && bStart < aEnd;
}

function windowCovers(windows: readonly TimeWindow[], startMin: number, endMin: number): boolean {
  return windows.some((w) => w.startMin <= startMin && w.endMin >= endMin);
}

function formatTimeAr(totalMin: number): string {
  const clamped = Math.max(0, Math.min(1439, Math.floor(totalMin)));
  const h24 = Math.floor(clamped / 60);
  const m = clamped % 60;
  const period = h24 < 12 ? "ص" : "م";
  const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
  const hh = String(h12);
  const mm = String(m).padStart(2, "0");
  return `${hh}:${mm} ${period}`.replace(/[0-9]/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);
}

function safeCost(n: number | undefined): number {
  if (typeof n !== "number" || !Number.isFinite(n) || n < 0) return 0;
  return Math.round(n * 100) / 100;
}

function compatibleDrivers(
  resources: readonly FamilyOrResource[],
  startMin: number,
  endMin: number,
  taskId?: string,
): FamilyOrResource[] {
  return resources.filter(
    (r) =>
      (r.kind === "driver" || (r.kind === "parent" && r.canDrive === true)) &&
      !(taskId && r.declinedTaskIds?.includes(taskId)) &&
      windowCovers(r.availableWindows, startMin, endMin),
  );
}

function compatibleEscorts(
  resources: readonly FamilyOrResource[],
  task: FamilyOrTask,
  startMin: number,
  endMin: number,
): FamilyOrResource[] {
  const list = resources.filter((r) => {
    if (r.kind !== "escort" && r.kind !== "parent") return false;
    if (task.needsMedicalEscort && r.canEscortMedical === false) return false;
    if (r.declinedTaskIds?.includes(task.id)) return false;
    return windowCovers(r.availableWindows, startMin, endMin);
  });
  const pref = new Set(task.preferredEscortIds ?? []);
  return list.sort((a, b) => {
    const aPref = pref.has(a.id) ? 0 : 1;
    const bPref = pref.has(b.id) ? 0 : 1;
    if (aPref !== bPref) return aPref - bPref;
    return a.id.localeCompare(b.id);
  });
}

function getTaskParticipants(task: FamilyOrTask, members: readonly MeshMember[]): MeshMember[] {
  // participantUserIds متحدد = هما بس (فاضي = ولا حد)؛ مش متحدد = صاحب المهمة.
  const ids = new Set<string>(task.participantUserIds ?? [task.ownerUserId]);
  return members.filter((m) => ids.has(m.userId));
}

function violatesProtectedLifeBlock(
  task: FamilyOrTask,
  startMin: number,
  endMin: number,
  participants: readonly MeshMember[],
): { violated: boolean; reasonAr: string | null } {
  // Emergencies and fixed medical appointments win over rest/study blocks: a nap never postpones the doctor.
  if (task.priorityTier === "emergency_health" || task.priorityTier === "fixed_critical") return { violated: false, reasonAr: null };
  for (const m of participants) {
    const profile: MemberLifeProfile = resolveMemberLifeProfile(m);
    const blocks = profile.energyWindow?.protectedBlocks ?? [];
    for (const b of blocks) {
      if (!overlaps(startMin, endMin, b.startMin, b.endMin)) continue;
      // Never schedule routine outings during elder rest/meds or teen exam study blocks
      if (
        (profile.ageGroup === "elder" && (b.reason === "rest" || b.reason === "meds")) ||
        (profile.ageGroup === "teen" && b.reason === "study") ||
        (task.priorityTier === "routine_outing" && (b.reason === "rest" || b.reason === "meds" || b.reason === "study"))
      ) {
        const who = m.alias || m.label || "فرد العيلة";
        const why = b.reason === "meds"
          ? "ميعاد الدوا"
          : b.reason === "study"
            ? "وقت المذاكرة"
            : "وقت الراحة";
        return {
          violated: true,
          reasonAr: `تعارض «${task.title}» مع ${why} بتاع ${who} (${formatTimeAr(b.startMin)}).`,
        };
      }
    }
  }
  return { violated: false, reasonAr: null };
}

function energyPeakMatches(peak: "morning" | "afternoon" | "evening" | undefined, startMin: number): boolean {
  if (!peak) return false;
  if (peak === "morning") return startMin >= 360 && startMin < 720;
  if (peak === "afternoon") return startMin >= 720 && startMin < 1020;
  return startMin >= 1020 && startMin < 1380;
}

function taskInterestBonus(task: FamilyOrTask, members: readonly MeshMember[]): { hits: number; memberIds: string[] } {
  const haystackTokens = [
    normalizeAr(task.title),
    ...(task.tags ?? []).map((t) => normalizeAr(t)),
  ].filter(Boolean);
  if (haystackTokens.length === 0) return { hits: 0, memberIds: [] };

  const participants = task.participantUserIds && task.participantUserIds.length > 0
    ? members.filter((m) => task.participantUserIds!.includes(m.userId))
    : members;

  let hits = 0;
  const memberIds: string[] = [];
  for (const m of participants) {
    const profile = resolveMemberLifeProfile(m);
    let memberMatched = false;
    for (const interest of profile.interests) {
      const key = normalizeAr(interest);
      if (!key) continue;
      if (haystackTokens.some((tok) => tok.includes(key) || key.includes(tok))) {
        hits++;
        memberMatched = true;
      }
    }
    if (memberMatched) memberIds.push(m.userId);
  }
  return { hits, memberIds };
}

/**
 * Scores how well a candidate family plan achieves age-, interest-, and needs-aware harmony
 * within budget headroom (0..100). Shared plans that satisfy multiple members' interests
 * while respecting elder rest/meds and teen study blocks score strictly higher.
 */
export function scoreFamilyHarmony(
  assignments: readonly TaskAssignment[],
  problem: Pick<FamilyOrProblem, "tasks" | "members" | "budgetHeadroom">,
): FamilyHarmonyScore {
  const taskById = new Map(problem.tasks.map((t) => [t.id, t]));
  const satisfiedMembers = new Set<string>();
  let matchedInterestHits = 0;
  let protectedBlocksRespected = true;
  let peakAlignments = 0;
  let activeCount = 0;
  let totalCost = 0;

  for (const a of assignments) {
    if (a.action === "defer") continue;
    activeCount++;
    totalCost += a.totalCost;
    const task = taskById.get(a.taskId);
    if (!task) continue;

    const participants = getTaskParticipants(task, problem.members);
    if (violatesProtectedLifeBlock(task, a.assignedStartMin, a.assignedEndMin, participants).violated) {
      protectedBlocksRespected = false;
    }

    for (const p of participants) {
      const profile = resolveMemberLifeProfile(p);
      if (profile.energyWindow && energyPeakMatches(profile.energyWindow.peak, a.assignedStartMin)) {
        peakAlignments++;
      }
    }

    const interest = taskInterestBonus(task, problem.members);
    matchedInterestHits += interest.hits;
    for (const uid of interest.memberIds) satisfiedMembers.add(uid);
  }

  const withinBudget = totalCost <= problem.budgetHeadroom + 1e-9;
  const memberPool = Math.max(1, problem.members.length);
  const interestCoverageRatio = satisfiedMembers.size / memberPool;

  // Deterministic 0..100 harmony index:
  // - Base 35 if protected blocks respected (0 otherwise)
  // - Budget compliance +15
  // - Multi-member interest satisfaction up to +35 (breadth + hits)
  // - Energy window alignment up to +15
  let rawScore = 0;
  if (protectedBlocksRespected) rawScore += 35;
  if (withinBudget) rawScore += 15;
  rawScore += Math.min(35, Math.round(interestCoverageRatio * 25 + Math.min(10, matchedInterestHits * 2.5)));
  rawScore += Math.min(15, activeCount > 0 ? Math.round((peakAlignments / activeCount) * 10) : 0);

  const score = Math.max(0, Math.min(100, rawScore));
  const summaryAr = protectedBlocksRespected
    ? `توافق عائلي ${score}/١٠٠ — يلبّي اهتمامات ${satisfiedMembers.size} من أفراد العيلة مع احترام أوقات الراحة والمذاكرة والميزانية.`
    : `توافق عائلي منخفض (${score}/١٠٠) — يوجد تعارض مع أوقات الراحة أو الدوا أو المذاكرة.`;

  return {
    score,
    satisfiedMemberCount: satisfiedMembers.size,
    matchedInterestHits,
    protectedBlocksRespected,
    withinBudget,
    summaryAr,
  };
}

// ── 1. Deterministic Collision Detection ────────────────────────────────────────────────────

export function detectFamilyCollisions(problem: FamilyOrProblem): DetectedCollision[] {
  const collisions: DetectedCollision[] = [];
  const tasks = [...problem.tasks].sort((a, b) => a.startMin - b.startMin || a.id.localeCompare(b.id));
  const currency = problem.currency ?? "جنيه";

  // 1) Owner / subject time collisions
  for (let i = 0; i < tasks.length; i++) {
    for (let j = i + 1; j < tasks.length; j++) {
      const a = tasks[i], b = tasks[j];
      if (!overlaps(a.startMin, a.endMin, b.startMin, b.endMin)) continue;
      const sameOwner = a.ownerUserId === b.ownerUserId;
      const sameSubject = !a.subjectNotPresent && !b.subjectNotPresent && (
        a.subjectPersonId && b.subjectPersonId
          ? a.subjectPersonId === b.subjectPersonId
          : a.subjectName.trim() !== "" && a.subjectName.trim() === b.subjectName.trim()
      );
      if (sameOwner || sameSubject) {
        collisions.push({
          kind: "time_collision",
          taskIds: [a.id, b.id],
          detailAr: `تعارض وقت بين «${a.title}» و«${b.title}» (${formatTimeAr(a.startMin)}).`,
        });
      }
    }
  }

  // 2) Driver & Escort capacity collisions
  const driverTasks = tasks.filter((t) => t.needsDriver);
  for (let i = 0; i < driverTasks.length; i++) {
    const a = driverTasks[i];
    const overlapping = driverTasks.filter((b) => overlaps(a.startMin, a.endMin, b.startMin, b.endMin));
    const availableDrivers = compatibleDrivers(problem.resources, a.startMin, a.endMin, a.id);
    if (overlapping.length > availableDrivers.length) {
      const ids = overlapping.map((t) => t.id).sort();
      const key = ids.join(",");
      if (!collisions.some((c) => c.kind === "resource_collision" && c.taskIds.join(",") === key)) {
        collisions.push({
          kind: "resource_collision",
          taskIds: ids,
          detailAr: `تعارض على السواق/التوصيل بين: ${overlapping.map((t) => `«${t.title}»`).join(" و")}.`,
        });
      }
    }
  }

  const escortTasks = tasks.filter((t) => t.needsEscort || t.needsMedicalEscort);
  for (let i = 0; i < escortTasks.length; i++) {
    const a = escortTasks[i];
    const overlapping = escortTasks.filter((b) => overlaps(a.startMin, a.endMin, b.startMin, b.endMin));
    const availableEscorts = compatibleEscorts(problem.resources, a, a.startMin, a.endMin);
    if (overlapping.length > availableEscorts.length) {
      const ids = overlapping.map((t) => t.id).sort();
      const key = ids.join(",");
      if (!collisions.some((c) => c.kind === "resource_collision" && c.taskIds.join(",") === key)) {
        collisions.push({
          kind: "resource_collision",
          taskIds: ids,
          detailAr: `تعارض على المرافق بين: ${overlapping.map((t) => `«${t.title}»`).join(" و")}.`,
        });
      }
    }
  }

  // 3) Budget headroom collision
  const totalBaseCost = tasks.reduce((sum, t) => sum + safeCost(t.estimatedCost), 0);
  if (totalBaseCost > problem.budgetHeadroom) {
    collisions.push({
      kind: "budget_collision",
      taskIds: tasks.filter((t) => safeCost(t.estimatedCost) > 0).map((t) => t.id),
      detailAr: `إجمالي التكلفة (${totalBaseCost} ${currency}) أعلى من المتاح في الميزانية (${problem.budgetHeadroom} ${currency}).`,
    });
  }

  // 4) Member energyWindow / protected life-block collisions (elder rest/meds, teen study)
  for (const t of tasks) {
    const participants = getTaskParticipants(t, problem.members);
    const check = violatesProtectedLifeBlock(t, t.startMin, t.endMin, participants);
    if (check.violated && check.reasonAr) {
      collisions.push({
        kind: "energy_or_need_collision",
        taskIds: [t.id],
        detailAr: check.reasonAr,
      });
    }
  }

  return collisions;
}

// ── 2. Candidate Generation & Exact Deterministic OR Search ─────────────────────────────────

export interface CandidateOption {
  assignment: TaskAssignment;
  scoreDelta: number;
  resourceIds: string[];
}

/** What an outside ride weighs against moving or dropping something. */
export const outsideRidePenalty = (price: number): number => 15 + Math.min(20, price * 0.05);

function generateCandidatesForTask(
  task: FamilyOrTask,
  resources: readonly FamilyOrResource[],
  members: readonly MeshMember[],
): CandidateOption[] {
  const options: CandidateOption[] = [];
  // Between two critical tasks, health goes first: a cheaper one never pushes the doctor or the medicine out.
  const baseWeight = PRIORITY_WEIGHTS[task.priorityTier] + (isMedicalTask(task) ? MEDICAL_BONUS : 0);
  const baseCost = safeCost(task.estimatedCost);
  const needsDriver = Boolean(task.needsDriver);
  const needsEscort = Boolean(task.needsEscort || task.needsMedicalEscort);
  const participants = getTaskParticipants(task, members);
  const interest = taskInterestBonus(task, members);
  // Multi-member interest harmony bonus (strictly smaller than tier gaps, breaks ties & picks family-wide outings)
  const harmonyBonus = interest.memberIds.length * 12 + Math.min(10, interest.hits * 3);

  const pushTimeOptions = (
    action: "keep" | "shift",
    startMin: number,
    endMin: number,
    penalty: number,
  ) => {
    if (startMin < 0 || endMin > 1440 || endMin <= startMin) return;
    if (action === "shift" && task.deadlineMin !== undefined && endMin > task.deadlineMin) return;
    // Hard constraint: never schedule non-emergency tasks inside elder rest/meds or teen study blocks
    if (violatesProtectedLifeBlock(task, startMin, endMin, participants).violated) return;

    const energyBonus = participants.some((p) => {
      const ew = resolveMemberLifeProfile(p).energyWindow;
      return ew ? energyPeakMatches(ew.peak, startMin) : false;
    })
      ? 4
      : 0;

    const drivers = needsDriver ? compatibleDrivers(resources, startMin, endMin, task.id) : [null];
    const escorts = needsEscort ? compatibleEscorts(resources, task, startMin, endMin) : [null];

    for (const drv of drivers) {
      for (const esc of escorts) {
        // Same person cannot simultaneously be a separate driver & escort unless they are a parent driving & escorting
        if (drv && esc && drv.id === esc.id && drv.kind !== "parent") continue;
        const usedIds = Array.from(new Set([drv?.id, esc?.id].filter((x): x is string => Boolean(x))));
        const prefBonus = esc && task.preferredEscortIds?.includes(esc.id) ? 5 : 0;
        // Prefer dedicated driver over parent driving when both are free
        const driverKindBonus = drv?.kind === "driver" ? 3 : 0;
        options.push({
          assignment: {
            taskId: task.id,
            taskTitle: task.title,
            ownerUserId: task.ownerUserId,
            subjectPersonId: task.subjectPersonId ?? null,
            subjectName: task.subjectName,
            ...(task.subjectNotPresent ? { subjectNotPresent: true } : {}),
            priorityTier: task.priorityTier,
            action,
            assignedStartMin: startMin,
            assignedEndMin: endMin,
            driverId: drv?.id ?? null,
            driverName: drv?.name ?? null,
            escortId: esc?.id ?? null,
            escortName: esc?.name ?? null,
            totalCost: baseCost,
            requiresOneDoorApproval: action === "shift" || baseCost > 0 || Boolean(drv) || Boolean(esc),
          },
          scoreDelta: baseWeight - penalty + prefBonus + driverKindBonus + harmonyBonus + energyBonus,
          resourceIds: usedIds,
        });
      }
    }
  };

  // Option A: Keep at original time using household driver/escort
  pushTimeOptions("keep", task.startMin, task.endMin, 0);

  // Option B: Delegate transport (e.g., ride-hailing) when driver is needed and delegateTransportCost is provided
  if (
    needsDriver &&
    typeof task.delegateTransportCost === "number" &&
    Number.isFinite(task.delegateTransportCost) &&
    task.delegateTransportCost >= 0 &&
    !violatesProtectedLifeBlock(task, task.startMin, task.endMin, participants).violated
  ) {
    const escorts = needsEscort ? compatibleEscorts(resources, task, task.startMin, task.endMin) : [null];
    const totalCost = safeCost(baseCost + task.delegateTransportCost);
    for (const esc of escorts) {
      const usedIds = esc ? [esc.id] : [];
      options.push({
        assignment: {
          taskId: task.id,
          taskTitle: task.title,
          ownerUserId: task.ownerUserId,
          subjectPersonId: task.subjectPersonId ?? null,
          subjectName: task.subjectName,
          priorityTier: task.priorityTier,
          action: "delegate_transport",
          assignedStartMin: task.startMin,
          assignedEndMin: task.endMin,
          driverId: null,
          driverName: "توصيلة خارجية (أوبر/كريم)",
          escortId: esc?.id ?? null,
          escortName: esc?.name ?? null,
          totalCost,
          requiresOneDoorApproval: true,
        },
        scoreDelta: baseWeight - outsideRidePenalty(task.delegateTransportCost) + harmonyBonus,
        resourceIds: usedIds,
      });
    }
  }

  // Option C: Shift / reschedule when allowed
  if (task.reschedulable) {
    const shifts = task.shiftOptionsMin && task.shiftOptionsMin.length > 0
      ? task.shiftOptionsMin
      : [60, 120, -60];
    for (const offset of shifts) {
      if (offset === 0) continue;
      pushTimeOptions("shift", task.startMin + offset, task.endMin + offset, 25 + Math.abs(offset) * 0.05);
    }
  }

  // Option D: Defer (drop/postpone) — always valid fallback so solver never fails completely
  options.push({
    assignment: {
      taskId: task.id,
      taskTitle: task.title,
      ownerUserId: task.ownerUserId,
      subjectPersonId: task.subjectPersonId ?? null,
      subjectName: task.subjectName,
      priorityTier: task.priorityTier,
      action: "defer",
      assignedStartMin: task.startMin,
      assignedEndMin: task.endMin,
      driverId: null,
      driverName: null,
      escortId: null,
      escortName: null,
      totalCost: 0,
      requiresOneDoorApproval: true,
    },
    scoreDelta: 0,
    resourceIds: [],
  });

  // Sort candidates deterministically by highest scoreDelta first
  options.sort((a, b) =>
    b.scoreDelta - a.scoreDelta ||
    a.assignment.totalCost - b.assignment.totalCost ||
    a.assignment.action.localeCompare(b.assignment.action)
  );
  return options;
}

function isCompatibleWithChosen(
  candidate: CandidateOption,
  chosen: readonly CandidateOption[],
  resourceMap: ReadonlyMap<string, FamilyOrResource>,
  remainingBudget: number,
): boolean {
  const a = candidate.assignment;
  // Critical tasks come first and may go over (shown, asked); everything else fits in what is left.
  if (!isCriticalTier(a.priorityTier) && a.totalCost > 0 && a.totalCost > remainingBudget + 1e-9) return false;
  if (a.action === "defer") return true;

  for (const prev of chosen) {
    const b = prev.assignment;
    if (b.action === "defer") continue;
    if (!overlaps(a.assignedStartMin, a.assignedEndMin, b.assignedStartMin, b.assignedEndMin)) continue;

    // Owner or subject cannot be in two places at once (parents' meeting does not require the child present)
    if (a.ownerUserId === b.ownerUserId) return false;
    if (!a.subjectNotPresent && !b.subjectNotPresent) {
      if (a.subjectPersonId && b.subjectPersonId && a.subjectPersonId === b.subjectPersonId) return false;
      if (a.subjectName && b.subjectName && a.subjectName === b.subjectName) return false;
    }

    // Resource (driver / escort) cannot be double-booked
    for (const rid of candidate.resourceIds) {
      if (prev.resourceIds.includes(rid)) return false;
    }
  }

  // Enforce per-resource maxAssignments cap
  for (const rid of candidate.resourceIds) {
    const res = resourceMap.get(rid);
    if (res?.maxAssignments !== undefined) {
      const count = chosen.filter((c) => c.resourceIds.includes(rid)).length;
      if (count + 1 > res.maxAssignments) return false;
    }
  }

  return true;
}

/** المهام مترتبة والمرشحين لكل مهمة، بنفس ترتيب الحل الدقيق (يستعملها مسار MILP). */
export function buildFamilyCandidates(problem: FamilyOrProblem): { tasks: FamilyOrTask[]; candidates: CandidateOption[][] } {
  const tasks: FamilyOrTask[] = [...problem.tasks].sort(
    (a: FamilyOrTask, b: FamilyOrTask) =>
      PRIORITY_WEIGHTS[b.priorityTier] - PRIORITY_WEIGHTS[a.priorityTier] ||
      a.startMin - b.startMin ||
      a.id.localeCompare(b.id),
  );
  return { tasks, candidates: tasks.map((t) => generateCandidatesForTask(t, problem.resources, problem.members)) };
}

/** فحص القيود الصلبة للمحرك نفسه على خطة كاملة: تعارض زوجي، حد الموارد، والمصروف غير الحرج جوه اللي فاضل بعد الحرج. */
export function isFamilyPlanFeasible(problem: FamilyOrProblem, plan: readonly CandidateOption[]): boolean {
  const resourceMap = new Map(problem.resources.map((r) => [r.id, r]));
  const chosen: CandidateOption[] = [];
  for (const c of plan) {
    if (!isCompatibleWithChosen(c, chosen, resourceMap, Infinity)) return false;
    chosen.push(c);
  }
  const spend = (critical: boolean) => plan.reduce((n, c) => n + (c.assignment.action !== "defer" && isCriticalTier(c.assignment.priorityTier) === critical ? c.assignment.totalCost : 0), 0);
  return spend(false) <= Math.max(0, problem.budgetHeadroom - spend(true)) + 1e-9;
}

function planSignature(assignments: readonly TaskAssignment[]): string {
  return [...assignments]
    .sort((a, b) => a.taskId.localeCompare(b.taskId))
    .map((a) => `${a.taskId}:${a.action}:${a.assignedStartMin}:${a.driverId ?? "-"}:${a.escortId ?? "-"}`)
    .join("|");
}

function buildPlanSummaryAr(assignments: readonly TaskAssignment[], totalCost: number, currency: string): string {
  const parts = assignments.map((a) => {
    const who = a.subjectName;
    if (a.action === "defer") {
      return `تأجيل «${a.taskTitle}» (${who})`;
    }
    const via: string[] = [];
    if (a.escortName) via.push(`مرافق: ${a.escortName}`);
    if (a.driverName) via.push(`توصيل: ${a.driverName}`);
    const viaTxt = via.length > 0 ? ` (${via.join("، ")})` : "";
    if (a.action === "shift") {
      return `ترحيل «${a.taskTitle}» لـ ${formatTimeAr(a.assignedStartMin)}${viaTxt}`;
    }
    if (a.action === "delegate_transport") {
      return `«${a.taskTitle}» في ميعاده بـ ${a.driverName}${a.escortName ? ` مع ${a.escortName}` : ""}`;
    }
    return `«${a.taskTitle}» في ميعاده ${formatTimeAr(a.assignedStartMin)}${viaTxt}`;
  });
  return `${parts.join(" • ")} | التكلفة: ${totalCost} ${currency}`;
}

function buildArabicReasoning(
  collisions: readonly DetectedCollision[],
  optimal: FamilyOrPlan,
  alternative: FamilyOrPlan | undefined,
  budgetHeadroom: number,
  currency: string,
): string {
  const keptHigh = optimal.assignments.filter(
    (a) => a.action !== "defer" && (a.priorityTier === "emergency_health" || a.priorityTier === "fixed_critical"),
  );
  const shifted = optimal.assignments.filter((a) => a.action === "shift");
  const delegated = optimal.assignments.filter((a) => a.action === "delegate_transport");
  const deferred = optimal.assignments.filter((a) => a.action === "defer");

  const bullets: string[] = [];
  if (collisions.length === 0) {
    bullets.push("مفيش تعارضات بين مواعيد العيلة — كل حاجة ماشية في ميعادها ضمن الميزانية.");
  } else {
    bullets.push(`تم رصد ${collisions.length} تعارض وتطبيق قاعدة «الأولى والأصح»:`);
  }
  if (keptHigh.length > 0) {
    const names = keptHigh.map((a) => `«${a.taskTitle}» (${TIER_LABEL_AR[a.priorityTier]})`).join(" و");
    bullets.push(`الأولوية العليا لـ ${names} بدون أي تعارض مرافق أو سواق.`);
  }
  if (delegated.length > 0) {
    bullets.push(`تغطية التوصيل لـ ${delegated.map((a) => `«${a.taskTitle}»`).join(" و")} بتوصيلة خارجية عشان نمنع تعارض السواق.`);
  }
  if (shifted.length > 0) {
    bullets.push(
      `ترحيل ${shifted.map((a) => `«${a.taskTitle}» إلى ${formatTimeAr(a.assignedStartMin)}`).join(" و")} لأنه مرن وممكن يتأجل.`,
    );
  }
  if (deferred.length > 0) {
    bullets.push(`تأجيل ${deferred.map((a) => `«${a.taskTitle}»`).join(" و")} حفاظاً على الأولويات وسقف الميزانية.`);
  }
  const lateCritical = deferred.filter((a) => isCriticalTier(a.priorityTier));
  if (lateCritical.length > 0) {
    bullets.push(`${lateCritical.map((a) => `«${a.taskTitle}»`).join(" و")} مهم ومش لاقيين له طريقة النهارده — مش هنأجّله من غير ما تقرر إنت.`);
  }
  if (optimal.overBudgetBy > 0) {
    bullets.push(`المهم للصحة والمواعيد الثابتة بيعدّي المتاح بـ${optimal.overBudgetBy} ${currency} — محتاج موافقتك قبل الصرف، وباقي المصاريف مستنية.`);
  }
  bullets.push(`التكلفة الإجمالية ${optimal.totalCost} ${currency} من أصل ${budgetHeadroom} ${currency} متاح.`);
  if (alternative) {
    bullets.push(`البديل التاني متاح (نقاط ${alternative.score} مقابل ${optimal.score}): ${alternative.summaryAr}`);
  }
  return bullets.join(" ");
}

// ── 3. Plan -> Isolated Per-Member Handoffs (One Door Approval) ─────────────────────────────

export function planToMemberHandoffs(
  problem: FamilyOrProblem,
  plan: FamilyOrPlan,
  opts: { enabled?: boolean } = {},
): MemberPlanHandoff[] {
  const sender = problem.members.find((m) => m.userId === problem.coordinatorUserId) ?? problem.members[0];
  if (!sender) return [];

  const memberById = new Map(problem.members.map((m) => [m.userId, m]));
  const resourceById = new Map(problem.resources.map((r) => [r.id, r]));
  const taskById = new Map(problem.tasks.map((t) => [t.id, t]));
  const handoffs: MemberPlanHandoff[] = [];

  const pushIsolatedHandoff = (
    recipientUserId: string,
    task: FamilyOrTask,
    assignment: TaskAssignment,
    memberActionAr: string,
    oneDoorReason: MemberPlanHandoff["oneDoorReason"],
  ) => {
    const recipient = memberById.get(recipientUserId);
    if (!recipient) return;

    // Self-coordinator reminder stays local (no self-handoff row in zad_agent_handoffs),
    // while every other member receives a validated handoff via buildMemberAgentHandoff.
    if (recipient.userId === sender.userId) {
      const localRecord: AgentHandoffRecord = {
        family_id: problem.familyId,
        from_user_id: sender.userId,
        to_user_id: recipient.userId,
        subject_person_id: assignment.subjectPersonId,
        handoff_kind: "appointment_bind",
        payload: {
          domain: task.domain ?? "schedule",
          task_id: task.id,
          action: assignment.action,
          message: memberActionAr,
          requires_one_door_approval: assignment.requiresOneDoorApproval,
          one_door_reason: oneDoorReason,
          ...(assignment.totalCost > 0 ? { estimated_cost: assignment.totalCost } : {}),
        },
        mediation_suggested_text: null,
        status: "pending",
        cross_home_child_only: false,
        respects_quiet_hours: true,
      };
      const formattedCopy = formatMemberHandoffCopy(resolveMemberLifeProfile(recipient), localRecord);
      handoffs.push({
        recipientUserId: recipient.userId,
        recipientName: recipient.alias || recipient.label || "المنسّق",
        taskId: task.id,
        action: assignment.action,
        requiresOneDoorApproval: assignment.requiresOneDoorApproval,
        oneDoorReason,
        deliveryPlan: recipient.inQuietHours ? "queue_after_quiet_hours" : "deliver_now",
        handoff: localRecord,
        memberActionAr,
        formattedCopy,
      });
      return;
    }

    const built = buildMemberAgentHandoff(
      {
        sender,
        members: problem.members,
        targetHint: recipient.alias || recipient.label || recipient.role || recipient.userId,
        message: memberActionAr,
        handoffKind: "appointment_bind",
        domain: task.domain ?? "schedule",
        subjectPersonId: assignment.subjectPersonId,
        priority: assignment.priorityTier === "emergency_health" || assignment.priorityTier === "fixed_critical"
          ? "high"
          : "normal",
        critical: assignment.priorityTier === "emergency_health",
        respectsQuietHours: true,
        enableCalmMediation: false,
        extraPayload: {
          task_id: task.id,
          action: assignment.action,
          requires_one_door_approval: assignment.requiresOneDoorApproval,
          one_door_reason: oneDoorReason,
          ...(assignment.totalCost > 0 ? { estimated_cost: assignment.totalCost } : {}),
        },
      },
      { enabled: opts.enabled ?? true },
    );

    if (built.ok) {
      const formattedCopy = formatMemberHandoffCopy(resolveMemberLifeProfile(recipient), built.handoff);
      handoffs.push({
        recipientUserId: recipient.userId,
        recipientName: recipient.alias || recipient.label || "فرد العيلة",
        taskId: task.id,
        action: assignment.action,
        requiresOneDoorApproval: assignment.requiresOneDoorApproval,
        oneDoorReason,
        deliveryPlan: built.deliveryPlan,
        handoff: built.handoff,
        memberActionAr,
        formattedCopy,
      });
    }
  };

  for (const a of plan.assignments) {
    const task = taskById.get(a.taskId);
    if (!task) continue;

    // 1) Notify the task owner ONLY about their own task outcome
    const ownerMsg = a.action === "defer"
      ? `اقتراح تأجيل «${a.taskTitle}» عشان تعارض المواعيد أو الميزانية — تحب نأكّد التأجيل؟`
      : a.action === "shift"
        ? `اقتراح نقل «${a.taskTitle}» للساعة ${formatTimeAr(a.assignedStartMin)} — تحب نثبّت التعديل؟`
        : a.action === "delegate_transport"
          ? `«${a.taskTitle}» في ميعاده ${formatTimeAr(a.assignedStartMin)} بتوصيلة خارجية (${a.totalCost} ${problem.currency ?? "جنيه"}) — تحب نأكّد؟`
          : `تأكيد «${a.taskTitle}» الساعة ${formatTimeAr(a.assignedStartMin)}${a.driverName ? ` (${a.driverName})` : ""}.`;

    const ownerReason: MemberPlanHandoff["oneDoorReason"] = a.totalCost > 0
      ? "spend"
      : a.action === "shift" || a.action === "defer"
        ? "reschedule"
        : "confirm_reminder";

    pushIsolatedHandoff(a.ownerUserId, task, a, ownerMsg, ownerReason);

    // 2) Notify assigned escort (if distinct registered member) ONLY about their escort duty
    if (a.escortId) {
      const escRes = resourceById.get(a.escortId);
      if (escRes?.userId && escRes.userId !== a.ownerUserId) {
        const escMsg = `مطلوب مرافقة ${a.subjectName} في «${a.taskTitle}» الساعة ${formatTimeAr(a.assignedStartMin)} — تحب تأكّد؟`;
        pushIsolatedHandoff(escRes.userId, task, a, escMsg, "escort_or_driver_assign");
      }
    }

    // 3) Notify assigned driver (if registered member and distinct from owner & escort)
    if (a.driverId) {
      const drvRes = resourceById.get(a.driverId);
      const escortUserId = a.escortId ? resourceById.get(a.escortId)?.userId : null;
      if (drvRes?.userId && drvRes.userId !== a.ownerUserId && drvRes.userId !== escortUserId) {
        const drvMsg = `توصيلة «${a.taskTitle}» لـ ${a.subjectName} الساعة ${formatTimeAr(a.assignedStartMin)} — تحب تأكّد؟`;
        pushIsolatedHandoff(drvRes.userId, task, a, drvMsg, "escort_or_driver_assign");
      }
    }
  }

  return handoffs;
}

// ── 4. Main Entry Point ─────────────────────────────────────────────────────────────────────

/**
 * Deterministic Household Multi-Agent OR Optimizer (behind ZAD_FAMILY_MESH, default OFF).
 * Detects time, driver/escort, and budget collisions; solves via exact constraint satisfaction +
 * priority weighting; returns optimal plan + ranked alternative(s) with Arabic reasoning ("الأولى والأصح")
 * and isolated per-member `zad_agent_handoffs` payloads requiring One Door approval.
 */
export function solveFamilyScheduleConflicts(
  problem: FamilyOrProblem,
  opts: { enabled?: boolean; maxAlternatives?: number; seedPlan?: readonly CandidateOption[] } = {},
): FamilyOrSolveResult {
  const enabled = opts.enabled ?? familyMeshEnabled();
  if (!enabled) {
    return {
      ok: false,
      reason: "flag_disabled",
      messageAr: "ميزة منسّق تعارضات العيلة مش مفعّلة دلوقتي (ZAD_FAMILY_MESH=0).",
    };
  }

  if (!problem.familyId || !Array.isArray(problem.tasks) || problem.budgetHeadroom < 0) {
    return {
      ok: false,
      reason: "invalid_input",
      messageAr: "بيانات المسألة غير مكتملة أو سقف الميزانية غير صحيح.",
    };
  }

  for (const t of problem.tasks) {
    if (t.startMin < 0 || t.endMin > 1440 || t.endMin <= t.startMin) {
      return {
        ok: false,
        reason: "invalid_input",
        messageAr: `وقت غير صحيح للمهمة «${t.title}».`,
      };
    }
  }

  const currency = problem.currency ?? "جنيه";
  const collisions = detectFamilyCollisions(problem);
  const { tasks: orderedTasks, candidates: candidatesByTask } = buildFamilyCandidates(problem);
  const resourceMap = new Map(problem.resources.map((r) => [r.id, r]));

  const maxPlansToKeep = 1 + (opts.maxAlternatives ?? 2);
  const foundPlans: Array<{ score: number; totalCost: number; sig: string; assignments: TaskAssignment[] }> = [];
  const seenSigs = new Set<string>();

  const recordPlan = (chosen: readonly CandidateOption[], score: number, totalCost: number) => {
    const assignments = chosen.map((c) => c.assignment);
    const sig = planSignature(assignments);
    if (seenSigs.has(sig)) return;
    seenSigs.add(sig);
    foundPlans.push({
      score: Math.round(score * 100) / 100,
      totalCost: Math.round(totalCost * 100) / 100,
      sig,
      assignments,
    });
  };

  // Exact branch-and-bound DFS for typical household sizes (<= 10 tasks), deterministic greedy fallback above.
  const MAX_EXACT_TASKS = 10;
  const MAX_NODES = 12_000;
  let visitedNodes = 0;

  if (orderedTasks.length <= MAX_EXACT_TASKS) {
    const maxRemainingScore: number[] = new Array(orderedTasks.length + 1).fill(0);
    for (let i = orderedTasks.length - 1; i >= 0; i--) {
      const bestForTask = candidatesByTask[i][0]?.scoreDelta ?? 0;
      maxRemainingScore[i] = maxRemainingScore[i + 1] + bestForTask;
    }

    const chosen: CandidateOption[] = [];
    let bestCutoff = -Infinity;

    const over = (cost: number) => OVER_BUDGET_PENALTY * Math.max(0, cost - problem.budgetHeadroom);
    const dfs = (idx: number, curScore: number, curCost: number) => {
      if (++visitedNodes > MAX_NODES) return;
      if (idx === orderedTasks.length) {
        recordPlan(chosen, curScore - over(curCost), curCost);
        if (foundPlans.length >= maxPlansToKeep * 4) {
          foundPlans.sort((a, b) => b.score - a.score || a.totalCost - b.totalCost || a.sig.localeCompare(b.sig));
          bestCutoff = foundPlans[Math.min(foundPlans.length - 1, maxPlansToKeep - 1)].score;
        }
        return;
      }
      // Critical tasks come first, so the money over the budget only grows from here: still an upper bound.
      if (curScore - over(curCost) + maxRemainingScore[idx] < bestCutoff) return;

      for (const cand of candidatesByTask[idx]) {
        if (!isCompatibleWithChosen(cand, chosen, resourceMap, problem.budgetHeadroom - curCost)) {
          continue;
        }
        chosen.push(cand);
        dfs(idx + 1, curScore + cand.scoreDelta, curCost + cand.assignment.totalCost);
        chosen.pop();
      }
    };

    dfs(0, 0, 0);
  } else {
    // Deterministic greedy pass for large schedules (> 10 tasks)
    const chosen: CandidateOption[] = [];
    let curScore = 0;
    let curCost = 0;
    for (let i = 0; i < orderedTasks.length; i++) {
      const pick = candidatesByTask[i].find((cand) =>
        isCompatibleWithChosen(cand, chosen, resourceMap, problem.budgetHeadroom - curCost)
      );
      if (pick) {
        chosen.push(pick);
        curScore += pick.scoreDelta;
        curCost += pick.assignment.totalCost;
      }
    }
    recordPlan(chosen, curScore - OVER_BUDGET_PENALTY * overBudgetBy(chosen.map((c) => c.assignment), problem.budgetHeadroom), curCost);
  }

  // خطة MILP المثبتة (بعد فحص القيود الصلبة) بتدخل الترتيب مع باقي الخطط.
  if (opts.seedPlan) {
    recordPlan(
      opts.seedPlan,
      opts.seedPlan.reduce((n, c) => n + c.scoreDelta, 0) -
        OVER_BUDGET_PENALTY * overBudgetBy(opts.seedPlan.map((c) => c.assignment), problem.budgetHeadroom),
      opts.seedPlan.reduce((n, c) => n + c.assignment.totalCost, 0),
    );
  }

  if (foundPlans.length === 0) {
    return {
      ok: false,
      reason: "no_feasible_plan",
      messageAr: "مفيش خطة ممكنة بدون تعارض ضمن القيود الحالية.",
    };
  }

  // Deterministic ranking: highest score -> lowest cost -> lexicographic signature
  foundPlans.sort((a, b) => b.score - a.score || a.totalCost - b.totalCost || a.sig.localeCompare(b.sig));

  const ranked: FamilyOrPlan[] = foundPlans.slice(0, maxPlansToKeep).map((p, idx) => ({
    rank: idx + 1,
    score: p.score,
    harmonyScore: scoreFamilyHarmony(p.assignments, problem),
    totalCost: p.totalCost,
    remainingBudget: Math.round((problem.budgetHeadroom - p.totalCost) * 100) / 100,
    overBudgetBy: overBudgetBy(p.assignments, problem.budgetHeadroom),
    assignments: p.assignments,
    summaryAr: buildPlanSummaryAr(p.assignments, p.totalCost, currency),
  }));

  const optimalPlan = ranked[0];
  const alternativePlans = ranked.slice(1);
  const reasoningAr = buildArabicReasoning(
    collisions,
    optimalPlan,
    alternativePlans[0],
    problem.budgetHeadroom,
    currency,
  );
  const memberHandoffs = planToMemberHandoffs(problem, optimalPlan, { enabled: true });

  return {
    ok: true,
    collisions,
    optimalPlan,
    alternativePlans,
    reasoningAr,
    memberHandoffs,
  };
}

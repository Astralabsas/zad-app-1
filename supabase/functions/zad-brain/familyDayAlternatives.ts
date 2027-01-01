// Ranks up to 3 distinct, non-dominated, conflict-free family day plans with cost, time span, and real risks (Row 7).
// Recomputes each plan's own errand and checks every person's schedule so nobody is in two places.
// External institution dates stay locked first; plans that move one always rank after plans that do not.
import type { FamilyOrPlan, FamilyOrTask, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import type { WeeklyLoad } from "./familyDayFairness.ts";
import type { Outcomes } from "./familyDayOutcome.ts";
import { isExternallyFixed } from "./familyDayImpact.ts";
import { closedName, type DayNeeds, type Errand, type Home, type Money, planErrand, type Ride, type Times } from "./familyDayNeeds.ts";

export interface GivenSummary {
  /** The customer said who: every plan keeps it. */
  named?: true;
  task: FamilyOrTask;
  who: { userId: string; alias: string };
}

export interface RankedOption {
  rank: number;
  summary: string;
  cost: number;
  costText: string;
  timeSpan: string;
  risk: string;
  recommended: boolean;
  assignments: readonly TaskAssignment[];
  rides: readonly Ride[];
  errand: Errand | null;
  given: readonly GivenSummary[];
}

export interface RankedInput {
  day: string;
  me: string;
  tasks: readonly FamilyOrTask[];
  needs: DayNeeds;
  money: Money;
  costs?: ReadonlyMap<string, number | null | undefined>;
  home?: Home | null;
  times?: Times;
  refused?: ReadonlySet<string>;
  nowMin?: number;
  load?: WeeklyLoad;
  outcomes?: Outcomes;
  ridesFor?: (tasks: readonly FamilyOrTask[], assignments: readonly TaskAssignment[]) => Ride[];
  best: {
    tasks?: readonly FamilyOrTask[];
    assignments: readonly TaskAssignment[];
    rides: readonly Ride[];
    errand: Errand | null;
    given: readonly GivenSummary[];
  };
  solverAlternatives: readonly FamilyOrPlan[];
  asIsFallback?: {
    tasks?: readonly FamilyOrTask[];
    assignments: readonly TaskAssignment[];
    rides: readonly Ride[];
    alternatives?: readonly FamilyOrPlan[];
  } | null;
}

const ERRAND_MIN = 45;
const num = (n: number) => String(Math.round(n * 100) / 100);
const sum = (xs: readonly number[]) => xs.reduce((a, b) => a + b, 0);
const safeTitle = (t: string) => isSurprise(t) ? "ميعاد" : `«${t}»`;
const overlaps = (aS: number, aE: number, bS: number, bE: number) => aS < bE && bS < aE;
const onPerson = (who: { userId: string; alias: string | null }, me: string) =>
  who.userId === me ? "عليك إنت" : `على ${who.alias ?? "فرد من البيت"}`;

function errandSummary(errand: Errand | null, me: string): string | null {
  if (!errand) return null;
  if (!errand.who) return "المشوار توصيل للبيت";
  const who = onPerson(errand.who, me);
  return errand.after
    ? `المشوار ${who} في السكة (${clock(errand.startMin)})`
    : `المشوار ${who} الساعة ${clock(errand.startMin)}`;
}

function summarizeAssignments(
  assignments: readonly TaskAssignment[],
  given: readonly GivenSummary[],
  errand: Errand | null,
  me: string,
): string {
  const parts: string[] = [];
  for (const g of given) {
    if (!isSurprise(g.task.title)) parts.push(`«${g.task.title}» مع ${g.who.alias}`);
  }
  for (const a of assignments) {
    if (a.action === "shift") parts.push(`نقل ${safeTitle(a.taskTitle)} لـ${clock(a.assignedStartMin)}`);
    else if (a.action === "defer") parts.push(`تأجيل ${safeTitle(a.taskTitle)}`);
    else if (a.action === "delegate_transport") parts.push(`${safeTitle(a.taskTitle)} بتوصيلة خارجية`);
  }
  const head = parts.slice(0, 2);
  const err = errandSummary(errand, me);
  if (err) {
    return head.length > 0 ? `${head.join("، ")}، و${err}` : err;
  }
  return head.length > 0 ? head.join("، ") : "كل المواعيد في مكانها";
}

function timeSpanOf(
  assignments: readonly TaskAssignment[],
  errand: { who: unknown; startMin: number } | null,
): string {
  const starts: number[] = [];
  const ends: number[] = [];
  for (const a of assignments) {
    if (a.action === "defer") continue;
    starts.push(a.assignedStartMin);
    ends.push(a.assignedEndMin);
  }
  if (errand?.who) {
    starts.push(errand.startMin);
    ends.push(errand.startMin + ERRAND_MIN);
  }
  if (starts.length === 0) return "من غير مواعيد";
  const minS = Math.min(...starts);
  const maxE = Math.max(...ends);
  return maxE - minS <= 60 ? `الساعة ${clock(minS)}` : `من ${clock(minS)} لـ${clock(maxE)}`;
}

function costDetails(
  assignments: readonly TaskAssignment[],
  needs: DayNeeds,
  rides: readonly Ride[],
  currency: string,
  costs?: ReadonlyMap<string, number | null | undefined>,
): { cost: number; costText: string; unknownCount: number } {
  const apptCost = sum(assignments.map((a) => a.totalCost));
  const needsCost = sum(needs.needs.map((n) => n.price ?? 0));
  const outsideCount = rides.filter((r) => !r.who).length;
  const rideCost = outsideCount * (needs.ride ?? 0);
  const cost = Math.round((apptCost + needsCost + rideCost) * 100) / 100;
  const cur = currency ? ` ${currency}` : "";

  const unknown: string[] = [];
  for (const n of needs.needs) {
    if (n.price === null) unknown.push(closedName(n) ?? `«${n.name}»`);
  }
  if (costs) {
    for (const a of assignments) {
      if (a.action === "defer") continue;
      if (a.priorityTier === "fixed_critical" && costs.get(a.taskId) == null && a.totalCost === 0) {
        unknown.push(safeTitle(a.taskTitle));
      }
    }
  }
  if ((outsideCount > 0 || assignments.some((a) => a.action === "delegate_transport")) && needs.ride === null) {
    unknown.push("التوصيلة الخارجية");
  }
  const uniq = [...new Set(unknown)];
  const costText = uniq.length === 0
    ? `${num(cost)}${cur}`
    : cost === 0
    ? "مش معروفة"
    : `${num(cost)}${cur} من غير سعر ${uniq.join(" و")}`;
  return { cost, costText, unknownCount: uniq.length };
}

function missesDose(errand: Errand | null, day: string): boolean {
  if (!errand) return false;
  return errand.needs.some((n) =>
    n.kind === "medicine" &&
    (n.endsOn < day || (n.firstMissing !== null && (!errand.who || errand.startMin > n.firstMissing)))
  );
}

/** Verifies nobody (adults, children, rides, or errand) is double-booked or placed in a blocked hour. */
export function hasOverlapInPlan(i: {
  tasks: readonly FamilyOrTask[];
  assignments: readonly TaskAssignment[];
  rides: readonly Ride[];
  errand: Errand | null;
  home: Home | null;
  times: Times;
  me: string;
}): boolean {
  const byPerson = new Map<string, Array<{ key: string; startMin: number; endMin: number }>>();
  const add = (person: string, key: string, startMin: number, endMin: number) => {
    const list = byPerson.get(person) ?? [];
    if (!list.some((x) => x.key === key)) list.push({ key, startMin, endMin });
    byPerson.set(person, list);
  };

  for (const a of i.assignments) {
    if (a.action === "defer") continue;
    const t = i.tasks.find((x) => x.id === a.taskId);
    const owner = t?.ownerUserId ?? a.ownerUserId;
    if (owner) {
      add(owner, a.taskId, a.assignedStartMin, a.assignedEndMin);
      if (a.priorityTier !== "work_commitment") {
        const quiet = (i.times.get(owner) ?? []).filter((b) => b.reason === "quiet");
        if (quiet.some((b) => overlaps(b.startMin, b.endMin, a.assignedStartMin, a.assignedEndMin))) return true;
      }
    }
    if (!t?.subjectNotPresent && !a.subjectNotPresent) {
      for (const pid of t?.participantUserIds ?? []) {
        add(pid, a.taskId, a.assignedStartMin, a.assignedEndMin);
      }
      if (!t?.participantUserIds?.length && a.subjectName.trim()) {
        add(`subj:${a.subjectName.trim()}`, a.taskId, a.assignedStartMin, a.assignedEndMin);
      }
    }
  }

  for (const r of i.rides) {
    if (!r.who) continue;
    add(r.who.userId, r.task.id, r.task.startMin, r.task.endMin);
  }

  if (i.errand?.who) {
    const uid = i.errand.who.userId;
    const eStart = i.errand.startMin;
    const eEnd = eStart + ERRAND_MIN;
    add(uid, "errand", eStart, eEnd);
    const blocked = (i.times.get(uid) ?? []).filter((b) => b.reason !== "meds");
    if (blocked.some((b) => overlaps(b.startMin, b.endMin, eStart, eEnd))) return true;
  }

  for (const list of byPerson.values()) {
    for (let x = 0; x < list.length; x++) {
      for (let y = x + 1; y < list.length; y++) {
        if (overlaps(list[x].startMin, list[x].endMin, list[y].startMin, list[y].endMin)) return true;
      }
    }
  }
  return false;
}

function risksOf(i: {
  day: string;
  cost: number;
  money: Money;
  assignments: readonly TaskAssignment[];
  rides: readonly Ride[];
  errand: Errand | null;
  given: readonly GivenSummary[];
}): { risk: string; riskCodes: Set<string> } {
  const risks: string[] = [];
  const riskCodes = new Set<string>();
  if (i.money.available !== null && i.cost > i.money.available) {
    risks.push(`عجز ${num(i.cost - i.money.available)} عن المتاح`);
    riskCodes.add(`short:${Math.round(i.cost - i.money.available)}`);
  }
  if (missesDose(i.errand, i.day)) {
    risks.push("الدوا ممكن يتأخر عن ميعاد جرعته");
    riskCodes.add("dose_late");
  }
  const deferred = i.assignments.filter((a) => a.action === "defer");
  if (deferred.length > 0) {
    risks.push(`تأجيل ${safeTitle(deferred[0].taskTitle)}`);
    for (const d of deferred) riskCodes.add(`defer:${d.taskId}`);
  }
  const shifted = i.assignments.filter((a) => a.action === "shift");
  if (shifted.length > 0) {
    risks.push(`نقل ميعاد ${safeTitle(shifted[0].taskTitle)}`);
    for (const s of shifted) riskCodes.add(`shift:${s.taskId}`);
  }
  if (i.rides.some((r) => !r.who) || i.assignments.some((a) => a.action === "delegate_transport")) {
    risks.push("اعتماد على توصيلة خارجية");
    riskCodes.add("outside_ride");
  }
  if (i.given.length > 0) {
    const names = [...new Set(i.given.map((g) => g.who.alias))].join(" و");
    risks.push(`مستنية موافقة ${names}`);
    for (const g of i.given) riskCodes.add(`wait:${g.who.userId}`);
  }
  return { risk: risks.length > 0 ? risks.slice(0, 2).join("، ") : "قليلة", riskCodes };
}

function changeSetOf(
  assignments: readonly TaskAssignment[],
  rides: readonly Ride[],
  errand: Errand | null,
  given: readonly GivenSummary[],
  me: string,
): Set<string> {
  const set = new Set<string>();
  for (const a of assignments) {
    if (a.action !== "keep") set.add(`task:${a.taskId}:${a.action}`);
  }
  for (const g of given) set.add(`give:${g.task.id}:${g.who.userId}`);
  for (const r of rides) {
    if (!r.who) set.add(`ride:${r.task.id}:outside`);
    else if (r.who.userId !== me) set.add(`ride:${r.task.id}:${r.who.userId}`);
  }
  if (errand) set.add(`errand:${errand.who ? errand.who.userId : "delivery"}`);
  return set;
}

interface Candidate {
  order: number;
  recommended: boolean;
  movesExternal: boolean;
  missesDose: boolean;
  cost: number;
  costText: string;
  unknownCount: number;
  summary: string;
  timeSpan: string;
  risk: string;
  riskCodes: Set<string>;
  changeSet: Set<string>;
  choiceKey: string;
  assignments: readonly TaskAssignment[];
  rides: readonly Ride[];
  errand: Errand | null;
  given: readonly GivenSummary[];
}

const isStrictSubset = (a: ReadonlySet<string>, b: ReadonlySet<string>): boolean => {
  if (a.size >= b.size) return false;
  for (const x of a) if (!b.has(x)) return false;
  return true;
};

const isSubset = (a: ReadonlySet<string>, b: ReadonlySet<string>): boolean => {
  for (const x of a) if (!b.has(x)) return false;
  return true;
};

/** Builds up to 3 distinct, non-dominated, conflict-free ranked day plans with cost, time span, and real risks. */
export function buildRankedOptions(i: RankedInput): RankedOption[] {
  const bestTasks = i.best.tasks ?? i.tasks;
  const times = i.times ?? new Map();
  const refused = i.refused ?? new Set<string>();
  const nowMin = i.nowMin ?? 0;
  const activeNeeds = i.needs.needs.some((n) => !n.inCharge);

  const candidates: Candidate[] = [];
  let seq = 0;

  const addCandidate = (
    planTasks: readonly FamilyOrTask[],
    assignments: readonly TaskAssignment[],
    rides: readonly Ride[],
    given: readonly GivenSummary[],
    errandOverride: Errand | null | undefined,
    recommended: boolean,
  ): Candidate | null => {
    const touchesCritical = assignments.some((a) =>
      (a.priorityTier === "fixed_critical" || a.priorityTier === "emergency_health") &&
      (a.action === "defer" || a.action === "shift")
    );
    if (touchesCritical && !recommended) return null;

    const errand = errandOverride !== undefined
      ? errandOverride
      : activeNeeds
      ? planErrand({
        needs: i.needs.needs,
        tasks: planTasks,
        assignments,
        me: i.me,
        home: i.home ?? null,
        times,
        refused,
        nowMin,
        load: i.load,
        outcomes: i.outcomes,
      })
      : null;

    if (!recommended && hasOverlapInPlan({ tasks: planTasks, assignments, rides, errand, home: i.home ?? null, times, me: i.me })) {
      return null;
    }

    const { cost, costText, unknownCount } = costDetails(assignments, i.needs, rides, i.money.currency, i.costs);
    const { risk, riskCodes } = risksOf({ day: i.day, cost, money: i.money, assignments, rides, errand, given });
    const changeSet = changeSetOf(assignments, rides, errand, given, i.me);
    const choiceKey = [...changeSet].sort().join("|");
    const movesExternal = assignments.some((a) => (a.action === "shift" || a.action === "defer") && isExternallyFixed(a.taskTitle));
    const cand: Candidate = {
      order: seq++,
      recommended,
      movesExternal,
      missesDose: missesDose(errand, i.day),
      cost,
      costText,
      unknownCount,
      summary: summarizeAssignments(assignments, given, errand, i.me),
      timeSpan: timeSpanOf(assignments, errand),
      risk,
      riskCodes,
      changeSet,
      choiceKey,
      assignments,
      rides,
      errand,
      given,
    };
    candidates.push(cand);
    return cand;
  };

  // 1. Recommended best plan.
  const bestCand = addCandidate(bestTasks, i.best.assignments, i.best.rides, i.best.given, i.best.errand, true);

  // 2. Caller-kept fallback when another adult took a child's event (recomputes errand with caller's ownership).
  if (i.best.given.length > 0 && i.asIsFallback) {
    const fbTasks = i.asIsFallback.tasks ?? i.tasks;
    const named = i.best.given.filter((g) => g.named);
    addCandidate(fbTasks, i.asIsFallback.assignments, i.asIsFallback.rides, named, undefined, false);
    for (const alt of i.asIsFallback.alternatives ?? []) {
      const altRides = i.ridesFor ? i.ridesFor(fbTasks, alt.assignments) : i.asIsFallback.rides;
      addCandidate(fbTasks, alt.assignments, altRides, named, undefined, false);
    }
  }

  // 3. Solver alternatives for the primary ownership.
  for (const alt of i.solverAlternatives) {
    const altRides = i.ridesFor ? i.ridesFor(bestTasks, alt.assignments) : i.best.rides;
    const altGiven = i.best.given.filter((g) => alt.assignments.some((a) => a.taskId === g.task.id && a.action === "keep"));
    addCandidate(bestTasks, alt.assignments, altRides, altGiven, undefined, false);
  }

  // 4. Alternative errand adult on top of the best plan.
  if (i.best.errand?.other) {
    const altErrand: Errand = {
      ...i.best.errand,
      who: i.best.errand.other.who,
      after: null,
      startMin: i.best.errand.other.startMin,
    };
    addCandidate(bestTasks, i.best.assignments, i.best.rides, i.best.given, altErrand, false);
  }

  // Drop any plan that misses a medicine dose the first plan covers.
  const doseOk = bestCand && !bestCand.missesDose
    ? candidates.filter((c) => c === bestCand || !c.missesDose)
    : candidates;

  // Collapse plans that change the same things for the same people (whatever the hours are): keep the better one.
  const byChoice = new Map<string, Candidate>();
  const better = (a: Candidate, b: Candidate): boolean => {
    if (a.recommended !== b.recommended) return a.recommended;
    if (a.movesExternal !== b.movesExternal) return !a.movesExternal;
    if (a.cost !== b.cost) return a.cost < b.cost;
    if (a.riskCodes.size !== b.riskCodes.size) return a.riskCodes.size < b.riskCodes.size;
    return a.order < b.order;
  };
  for (const c of doseOk) {
    const prev = byChoice.get(c.choiceKey);
    if (!prev || better(c, prev)) byChoice.set(c.choiceKey, c);
  }
  const distinct = [...byChoice.values()];

  // Drop any plan dominated by another listed plan (strict subset of changes, no higher cost, no extra risk).
  const dominated = (b: Candidate): boolean =>
    distinct.some((a) =>
      a !== b &&
      isStrictSubset(a.changeSet, b.changeSet) &&
      a.cost <= b.cost &&
      a.unknownCount <= b.unknownCount &&
      isSubset(a.riskCodes, b.riskCodes)
    );
  const kept = distinct.filter((c) => c === bestCand || !dominated(c));

  // Rank: every plan that keeps external institution dates comes before every plan that moves one.
  kept.sort((a, b) =>
    (a.movesExternal ? 1 : 0) - (b.movesExternal ? 1 : 0) ||
    (a.recommended ? 0 : 1) - (b.recommended ? 0 : 1) ||
    a.order - b.order
  );

  return kept.slice(0, 3).map((c, idx) => ({
    rank: idx + 1,
    summary: c.summary,
    cost: c.cost,
    costText: c.costText,
    timeSpan: c.timeSpan,
    risk: c.risk,
    recommended: idx === 0,
    assignments: c.assignments,
    rides: c.rides,
    errand: c.errand,
    given: c.given,
  }));
}

const formatOption = (o: RankedOption): string =>
  `${o.rank}. ${o.summary}${o.recommended ? " (الأرشح)" : ""} — التكلفة: ${o.costText} · الوقت: ${o.timeSpan} · المخاطرة: ${o.risk}`;

/** Formats ranked plans for the plan reply; stays honest when only 1 plan is feasible. */
export function rankedOptionsLines(options: readonly RankedOption[], _currency: string, hasDecision: boolean): string[] {
  if (!hasDecision || options.length === 0) return [];
  if (options.length === 1) {
    return [`الخطط بالترتيب: مفيش غير حل واحد متاح — ${formatOption(options[0])}`];
  }
  return ["الخطط بالترتيب:", ...options.map((o) => formatOption(o))];
}

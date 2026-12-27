// Ranks up to 3 feasible family day plans with cost, time span, and real risks (Decision Engine Row 7).
// Uses only plans the solver actually produced, the caller-kept fallback when an adult took a child's
// event, and an alternative errand adult when one exists. Never invents costs or leaks surprises.
import type { FamilyOrPlan, FamilyOrTask, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import type { DayNeeds, Errand, Money, Ride } from "./familyDayNeeds.ts";

export interface RankedOption {
  rank: number;
  summary: string;
  cost: number;
  timeSpan: string;
  risk: string;
  recommended: boolean;
}

interface GivenSummary {
  task: FamilyOrTask;
  who: { userId: string; alias: string };
}

export interface RankedInput {
  day: string;
  me: string;
  tasks: readonly FamilyOrTask[];
  needs: DayNeeds;
  money: Money;
  best: {
    assignments: readonly TaskAssignment[];
    rides: readonly Ride[];
    errand: Errand | null;
    given: readonly GivenSummary[];
  };
  solverAlternatives: readonly FamilyOrPlan[];
  asIsFallback?: {
    assignments: readonly TaskAssignment[];
    rides: readonly Ride[];
  } | null;
}

const num = (n: number) => String(Math.round(n * 100) / 100);
const sum = (xs: readonly number[]) => xs.reduce((a, b) => a + b, 0);
const safeTitle = (t: string) => isSurprise(t) ? "ميعاد" : `«${t}»`;

function assignmentSig(assignments: readonly TaskAssignment[]): string {
  return [...assignments]
    .sort((a, b) => a.taskId.localeCompare(b.taskId))
    .map((a) => `${a.taskId}:${a.action}:${a.assignedStartMin}`)
    .join("|");
}

function summarizeAssignments(
  assignments: readonly TaskAssignment[],
  given: readonly GivenSummary[],
  errand: { who: { userId: string; alias: string | null } | null; startMin: number } | null,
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
  if (parts.length === 0 && errand?.who) {
    const who = errand.who.userId === me ? "إنت" : errand.who.alias ?? "فرد من البيت";
    parts.push(`المشوار على ${who} الساعة ${clock(errand.startMin)}`);
  }
  return parts.length > 0 ? parts.slice(0, 2).join("، ") : "كل المواعيد في مكانها";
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
    ends.push(errand.startMin + 45);
  }
  if (starts.length === 0) return "من غير مواعيد";
  const minS = Math.min(...starts);
  const maxE = Math.max(...ends);
  return maxE - minS <= 60 ? `الساعة ${clock(minS)}` : `من ${clock(minS)} لـ${clock(maxE)}`;
}

function costOf(
  assignments: readonly TaskAssignment[],
  needs: DayNeeds,
  rides: readonly Ride[],
): number {
  const apptCost = sum(assignments.map((a) => a.totalCost));
  const needsCost = sum(needs.needs.map((n) => n.price ?? 0));
  const outsideCount = rides.filter((r) => !r.who).length;
  const rideCost = outsideCount * (needs.ride ?? 0);
  return Math.round((apptCost + needsCost + rideCost) * 100) / 100;
}

function risksOf(i: {
  day: string;
  cost: number;
  money: Money;
  needs: DayNeeds;
  assignments: readonly TaskAssignment[];
  rides: readonly Ride[];
  errand: { who: { userId: string; alias: string | null } | null; startMin: number; needs: DayNeeds["needs"] } | null;
  given: readonly GivenSummary[];
}): string {
  const risks: string[] = [];
  if (i.money.available !== null && i.cost > i.money.available) {
    risks.push(`عجز ${num(i.cost - i.money.available)} عن المتاح`);
  }
  if (i.needs.needs.some((n) => n.price === null)) risks.push("في أسعار ناقصة");
  if (
    i.errand?.who &&
    i.errand.needs.some((n) => n.kind === "medicine" && (n.endsOn < i.day || (n.firstMissing ?? 1440) < i.errand!.startMin))
  ) {
    risks.push("الدوا ممكن يتأخر عن ميعاد جرعته");
  }
  const deferred = i.assignments.filter((a) => a.action === "defer");
  if (deferred.length > 0) risks.push(`تأجيل ${safeTitle(deferred[0].taskTitle)}`);
  const shifted = i.assignments.filter((a) => a.action === "shift");
  if (shifted.length > 0) risks.push(`نقل ميعاد ${safeTitle(shifted[0].taskTitle)}`);
  if (i.rides.some((r) => !r.who) || i.assignments.some((a) => a.action === "delegate_transport")) {
    risks.push("اعتماد على توصيلة خارجية");
  }
  if (i.given.length > 0) {
    const names = [...new Set(i.given.map((g) => g.who.alias))].join(" و");
    risks.push(`مستنية موافقة ${names}`);
  }
  return risks.length > 0 ? risks.slice(0, 2).join("، ") : "مخاطرة قليلة";
}

/** Builds up to 3 distinct ranked day plans with cost, time span, and real risks. */
export function buildRankedOptions(i: RankedInput): RankedOption[] {
  const options: RankedOption[] = [];
  const seen = new Set<string>();

  const push = (
    sig: string,
    assignments: readonly TaskAssignment[],
    rides: readonly Ride[],
    errand: Errand | null,
    given: readonly GivenSummary[],
    recommended: boolean,
  ) => {
    if (options.length >= 3 || seen.has(sig)) return;
    seen.add(sig);
    const cost = costOf(assignments, i.needs, rides);
    options.push({
      rank: options.length + 1,
      summary: summarizeAssignments(assignments, given, errand, i.me),
      cost,
      timeSpan: timeSpanOf(assignments, errand),
      risk: risksOf({ day: i.day, cost, money: i.money, needs: i.needs, assignments, rides, errand, given }),
      recommended,
    });
  };

  // 1. Recommended best plan.
  const bestSig = `best:${assignmentSig(i.best.assignments)}:g=${i.best.given.map((g) => g.who.userId).join(",")}`;
  push(bestSig, i.best.assignments, i.best.rides, i.best.errand, i.best.given, true);
  seen.add(assignmentSig(i.best.assignments));

  // 2. Caller-kept fallback when another adult took a child's event.
  if (i.best.given.length > 0 && i.asIsFallback) {
    push(assignmentSig(i.asIsFallback.assignments), i.asIsFallback.assignments, i.asIsFallback.rides, i.best.errand, [], false);
  }

  // 3. Distinct solver alternatives (never offer a plan that moves or defers medicine/doctors).
  for (const alt of i.solverAlternatives) {
    if (options.length >= 3) break;
    const touchesCritical = alt.assignments.some((a) =>
      (a.priorityTier === "fixed_critical" || a.priorityTier === "emergency_health") &&
      (a.action === "defer" || a.action === "shift")
    );
    if (touchesCritical) continue;
    push(assignmentSig(alt.assignments), alt.assignments, i.best.rides, i.best.errand, i.best.given, false);
  }

  // 4. Alternative errand adult if one exists and we still have fewer than 3 plans.
  if (options.length < 3 && i.best.errand?.other) {
    const altErrand: Errand = {
      ...i.best.errand,
      who: i.best.errand.other.who,
      after: null,
      startMin: i.best.errand.other.startMin,
    };
    const sig = `errand:${altErrand.who!.userId}:${altErrand.startMin}`;
    if (!seen.has(sig)) {
      seen.add(sig);
      const cost = costOf(i.best.assignments, i.needs, i.best.rides);
      const who = altErrand.who!.userId === i.me ? "إنت" : altErrand.who!.alias ?? "فرد من البيت";
      options.push({
        rank: options.length + 1,
        summary: `المشوار على ${who} الساعة ${clock(altErrand.startMin)}`,
        cost,
        timeSpan: timeSpanOf(i.best.assignments, altErrand),
        risk: risksOf({
          day: i.day,
          cost,
          money: i.money,
          needs: i.needs,
          assignments: i.best.assignments,
          rides: i.best.rides,
          errand: altErrand,
          given: i.best.given,
        }),
        recommended: false,
      });
    }
  }

  return options;
}

const formatOption = (o: RankedOption, currency: string): string => {
  const cur = currency ? ` ${currency}` : "";
  return `${o.rank}. ${o.summary}${o.recommended ? " (الأرشح)" : ""} — التكلفة: ${num(o.cost)}${cur} · الوقت: ${o.timeSpan} · المخاطرة: ${o.risk}`;
};

/** Formats ranked plans for the plan reply; stays honest when only 1 plan is feasible. */
export function rankedOptionsLines(options: readonly RankedOption[], currency: string, hasDecision: boolean): string[] {
  if (!hasDecision || options.length === 0) return [];
  if (options.length === 1) {
    return [`الخطط بالترتيب: مفيش غير حل واحد متاح — ${formatOption(options[0], currency)}`];
  }
  return ["الخطط بالترتيب:", ...options.map((o) => formatOption(o, currency))];
}

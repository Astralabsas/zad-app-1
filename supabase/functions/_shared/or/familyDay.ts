import type { FamilyOrProblem, FamilyOrTask, PriorityTier } from "../familyOrOptimizer.ts";
import type { MeshMember } from "../familyAgentMesh.ts";

export interface DayAppt {
  id: string;
  title: string;
  kind: string | null;
  starts_at: string;
  for_person: string | null;
  expected_cost: number | null;
}

export interface DayTrip {
  id: string;
  title: string;
  at: string;
  staff_id: string;
}

export interface DayDriver {
  id: string;
  label: string | null;
}

export interface DayInput {
  familyId: string;
  me: string;
  day: string; /* YYYY-MM-DD local */
  timeZone: string;
  appts: readonly DayAppt[];
  trips: readonly DayTrip[];
  drivers: readonly DayDriver[];
  available: number | null;
  currency: string;
  /** أفراد البيت اللي اتقرا ملفهم المخزّن (العمر والنوع). فاضي/مش موجود = زي الأول بالظبط. */
  members?: readonly MeshMember[];
}

function parseLocalDateAndMinutes(
  dateStr: string,
  timeZone: string,
): { localDay: string; minutes: number } | null {
  try {
    const d = new Date(dateStr);
    if (isNaN(d.getTime())) return null;
    const dtf = new Intl.DateTimeFormat("en-CA", {
      timeZone,
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
    });
    const parts = dtf.formatToParts(d);
    let year = "";
    let month = "";
    let day = "";
    let hour = "";
    let minute = "";
    for (const p of parts) {
      if (p.type === "year") year = p.value;
      else if (p.type === "month") month = p.value;
      else if (p.type === "day") day = p.value;
      else if (p.type === "hour") hour = p.value;
      else if (p.type === "minute") minute = p.value;
    }
    if (!year || !month || !day || hour === "" || minute === "") return null;
    const localDay = `${year}-${month.padStart(2, "0")}-${day.padStart(2, "0")}`;
    const h = parseInt(hour, 10);
    const m = parseInt(minute, 10);
    if (isNaN(h) || isNaN(m)) return null;
    const minutes = (h % 24) * 60 + m;
    return { localDay, minutes };
  } catch {
    return null;
  }
}

export function buildFamilyDay(input: DayInput): FamilyOrProblem {
  const tasks: FamilyOrTask[] = [];

  for (const appt of input.appts) {
    const parsed = parseLocalDateAndMinutes(appt.starts_at, input.timeZone);
    if (!parsed || parsed.localDay !== input.day) continue;
    if (parsed.minutes >= 1439) continue;

    const startMin = parsed.minutes;
    const duration = 60;
    const endMin = Math.min(1440, startMin + duration);
    const cost =
      typeof appt.expected_cost === "number" &&
      Number.isFinite(appt.expected_cost) &&
      appt.expected_cost > 0
        ? appt.expected_cost
        : 0;

    let priorityTier: PriorityTier;
    let reschedulable: boolean;
    let shiftOptionsMin: number[] | undefined;

    if (appt.kind === "medical") {
      priorityTier = "fixed_critical";
      reschedulable = false;
    } else if (appt.kind === "work") {
      priorityTier = "work_commitment";
      reschedulable = false;
    } else {
      priorityTier = "routine_outing";
      reschedulable = true;
      shiftOptionsMin = [60, 120, -60];
    }

    const task: FamilyOrTask = {
      id: "appt:" + appt.id,
      title: appt.title,
      ownerUserId: input.me,
      subjectName: (appt.for_person ?? "").trim(),
      startMin,
      endMin,
      priorityTier,
      reschedulable,
      estimatedCost: cost,
      ...(shiftOptionsMin ? { shiftOptionsMin } : {}),
      ...(appt.kind === "medical" ? { domain: "medical" as const } : {}),
    };

    tasks.push(task);
  }

  for (const trip of input.trips) {
    const parsed = parseLocalDateAndMinutes(trip.at, input.timeZone);
    if (!parsed || parsed.localDay !== input.day) continue;
    if (parsed.minutes >= 1439) continue;

    const startMin = parsed.minutes;
    const duration = 45;
    const endMin = Math.min(1440, startMin + duration);

    const task: FamilyOrTask = {
      id: "trip:" + trip.id,
      title: trip.title,
      ownerUserId: "trip:" + trip.id,
      subjectName: "",
      startMin,
      endMin,
      priorityTier: "routine_outing",
      reschedulable: true,
      shiftOptionsMin: [45, 90, -45],
      needsDriver: true,
      estimatedCost: 0,
    };

    tasks.push(task);
  }

  tasks.sort((a, b) => {
    if (a.startMin !== b.startMin) {
      return a.startMin - b.startMin;
    }
    return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
  });

  const resources = input.drivers.map((driver) => ({
    id: driver.id,
    name: (driver.label ?? "").trim() || "السواق",
    kind: "driver" as const,
    availableWindows: [{ startMin: 0, endMin: 1440 }],
    canDrive: true as const,
  }));

  let budgetHeadroom: number;
  if (typeof input.available === "number" && Number.isFinite(input.available)) {
    budgetHeadroom = Math.max(0, input.available);
  } else {
    budgetHeadroom = tasks.reduce(
      (sum, task) => sum + (task.estimatedCost ?? 0),
      0,
    );
  }

  return {
    familyId: input.familyId,
    coordinatorUserId: input.me,
    members: [...(input.members ?? [])],
    tasks,
    resources,
    budgetHeadroom,
    currency: input.currency,
  };
}

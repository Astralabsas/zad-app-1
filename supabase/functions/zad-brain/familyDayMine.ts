// The caller's own part of an approved family day. A yes used to send the others their parts and leave the caller's own
// appointments, words and shopping undone. Every step goes through the chat's own tools, so their rules and undo hold.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { householdFilter } from "../_shared/household.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import type { DayNeed } from "./familyDayNeeds.ts";
import { isMedical } from "./familyDaySaid.ts";
import { isExternallyFixed } from "./familyDayImpact.ts";

export interface OwnStep { tool: "update_appointment" | "add_appointment" | "add_shopping_item"; input: Record<string, unknown>; line: string }
/** Runs one chat tool and returns its reply. */
export type Act = (tool: OwnStep["tool"], input: Record<string, unknown>) => Promise<string>;

const plain = (s: string) => s.trim().toLowerCase();

export async function ownSteps(sb: SupabaseClient, i: {
  userId: string; familyId: string; day: string; today: string; nowMin: number; timeZone: string;
  assignments: readonly TaskAssignment[]; needs: readonly DayNeed[];
  /** What the customer said an appointment costs, by task id. */
  costs: ReadonlyMap<string, number | null | undefined>;
  /** Another adult with an account decides on their own appointment. */
  isOthers: (subject: string | null) => boolean;
  /** Needs two adults' approval, so one yes does not do it. */
  waits: (name: string) => boolean;
}): Promise<OwnStep[]> {
  if (i.day < i.today) return [];
  const at = (min: number) => {
    const local = Date.parse(`${i.day}T00:00:00Z`) + min * 60_000;
    return new Date(local - tzOffsetMin(new Date(local), i.timeZone) * 60_000).toISOString();
  };
  const steps: OwnStep[] = [], added: OwnStep[] = [];
  for (const a of i.assignments) {
    // A postponed one has no new day yet, so there is nothing to write.
    if (!a.taskId.startsWith("appt:") || a.action === "defer" || a.assignedStartMin <= i.nowMin) continue;
    if (i.isOthers(a.subjectName ?? null) || i.waits(a.taskTitle)) continue;
    const id = a.taskId.slice(5), title = `«${a.taskTitle}»`, hour = clock(a.assignedStartMin);
    if (/^said\d+$/.test(id)) {
      const cost = i.costs.get(a.taskId);
      added.push({
        tool: "add_appointment", line: `يتسجّل ${title}${a.subjectName ? ` (${a.subjectName})` : ""} الساعة ${hour}`,
        input: {
          title: a.taskTitle, starts_at: at(a.assignedStartMin), kind: isMedical(a.taskTitle) ? "medical" : "personal",
          ...(a.subjectName && { for_person: a.subjectName }), ...(cost ? { expected_cost: cost } : {}), confirm_conflict: true,
        },
      });
    } else if (a.action === "shift" && !isExternallyFixed(a.taskTitle)) {
      steps.push({
        tool: "update_appointment", line: `يتنقل ${title} للساعة ${hour}`,
        input: { appointment_id: id, starts_at: at(a.assignedStartMin), confirm_conflict: true },
      });
    }
  }
  // Moves first: the hour a new one needs is free by then.
  steps.push(...added);
  const buy = i.needs.filter((n) => n.kind === "grocery" && !n.inCharge && !i.waits(n.name));
  if (buy.length) {
    const { data, error } = await sb.from("zad_shopping_list").select("item_name").or(householdFilter(i.userId, i.familyId || null)).eq("is_purchased", false);
    // The list tool adds to the quantity of a line already there, so an unread list is left alone.
    const listed = new Set(((data ?? []) as Array<{ item_name: string }>).map((r) => plain(r.item_name)));
    for (const n of error ? [] : buy) {
      if (!listed.has(plain(n.name))) steps.push({ tool: "add_shopping_item", line: `«${n.name}» على قايمة الشرا`, input: { item_name: n.name, quantity: 1 } });
    }
  }
  return steps;
}

/** Runs the steps in order. A refused one is said with its reason and does not stop the rest. */
export async function runOwnSteps(steps: readonly OwnStep[], act: Act): Promise<string[]> {
  const done: string[] = [], failed: string[] = [];
  for (const s of steps) {
    const reply = await act(s.tool, s.input).catch((e) => `مرفوض: ${e instanceof Error ? e.message : "خطأ"}`);
    if (reply.startsWith("مرفوض")) failed.push(`${s.line} (${reply.replace(/^مرفوض:?\s*/, "").slice(0, 120)})`);
    else done.push(s.line);
  }
  return [
    ...(done.length ? [`نصيب العميل اتنفّذ: ${done.join("، ")}.`] : []),
    ...(failed.length ? [`من نصيب العميل مااتنفّذش: ${failed.join("، ")}. ماتقولش إنه تم.`] : []),
  ];
}

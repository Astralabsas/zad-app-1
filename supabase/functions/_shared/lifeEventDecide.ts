// The decision on a life event card (ZAD_PLAN ٢.٨): one place for both doors — the app's card (zad-brain
// life_event_decide) and the Telegram buttons (zad-telegram-bot). «أيوة» makes a reminded appointment in
// zad_appointments; «لأ», a past date or a result makes it dismissed. One answer per event.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AuditScope } from "../zad-brain/audit.ts";
import { commitIntent } from "../zad-brain/commitIntent.ts";
import { bookingCheck } from "../zad-brain/bookingCheck.ts";

export type LifeKind = "appointment" | "government" | "result_ready" | "shipment";

const MEDICAL = /مستشف|عياد|معمل|مختبر|تحليل|تحاليل|أشع|اشع|سونار|رنين|أسنان|اسنان|دكتور|طبيب|صحتي|موعد طبي|hospital|clinic|lab|radiology|dental/i;

/** Medical or an errand, as zad_appointments.kind has it. */
export function appointmentKindFor(ev: { kind: LifeKind; title: string; place: string | null }): "medical" | "errand" {
  return ev.kind === "appointment" && MEDICAL.test(`${ev.title} ${ev.place ?? ""}`) ? "medical" : "errand";
}

/** التذكير قبلها بكام دقيقة: موعد ساعتين، حكومي (موعد نهائي) يوم، استلام شحنة ساعة. */
export function remindMinutesFor(kind: LifeKind): number {
  return kind === "government" ? 1440 : kind === "shipment" ? 60 : 120;
}

/** «أيوة/لأ» على كارت حدث حياة: أيوة ⇐ ميعاد بتذكير في zad_appointments (والمتابعة بعده من تحية الصبح). */
export interface LifeDecision {
  ok: boolean;
  status: string;
  appointment_id?: string;
  /** status "conflict": the guard's own `say` lines, the same ones the appointments page asks with. */
  conflicts?: Array<{ kind: string; say: string }>;
}

/** `confirmConflict` = «احجز برضه»: the same write, the guard already answered. */
export async function decideLifeEvent(
  sb: SupabaseClient,
  userId: string,
  id: string,
  yes: boolean,
  scope: AuditScope = { source: "confirm" },
  confirmConflict = false,
): Promise<LifeDecision> {
  const { data: ev } = await sb.from("zad_life_events")
    .select("id,kind,title,event_at,place,action_hint,link,status,appointment_id")
    .eq("id", id).eq("user_id", userId).maybeSingle();
  const row = ev as {
    id: string; kind: LifeKind; title: string; event_at: string | null;
    place: string | null; action_hint: string | null; link: string | null; status: string; appointment_id: string | null;
  } | null;
  if (!row) return { ok: false, status: "not_found" };
  if (row.status !== "proposed") return { ok: true, status: row.status, ...(row.appointment_id ? { appointment_id: row.appointment_id } : {}) };
  const decidedAt = new Date().toISOString();
  if (!yes || !row.event_at || Date.parse(row.event_at) <= Date.now() || row.kind === "result_ready") {
    await sb.from("zad_life_events").update({ status: "dismissed", decided_at: decidedAt }).eq("id", id).eq("user_id", userId).eq("status", "proposed");
    return { ok: true, status: "dismissed" };
  }
  const notes = [row.action_hint, row.link].filter(Boolean).join(" — ").slice(0, 500) || null;
  if (!confirmConflict) {
    const conflicts = await bookingCheck(sb, userId, {
      title: row.title, starts_at: row.event_at, kind: appointmentKindFor(row), recurrence: "once",
    }).catch(() => null); // a failed read never blocks the booking, like the brain's guard
    if (conflicts?.length) return { ok: false, status: "conflict", conflicts: conflicts.map(({ kind, say }) => ({ kind, say })) };
  }
  const w = await commitIntent(
    sb,
    userId,
    { ...scope, eventKey: scope.eventKey ?? id },
    "life_event_decide",
    { id },
    "appointment.added",
    {
      title: row.title.trim().slice(0, 160),
      kind: appointmentKindFor(row),
      starts_at: row.event_at,
      place_label: row.place ? row.place.trim().slice(0, 120) : null,
      remind_minutes_before: remindMinutesFor(row.kind),
      recurrence: "once",
      source: "notification",
      ...(notes ? { notes } : {}),
    },
  );
  if (!w.ok || !w.rowId) {
    console.error("[life_event_decide] appointment commit failed:", w.ok ? "no row_id" : w.reason);
    return { ok: false, status: "appointment_failed" };
  }
  const apptId = w.rowId;
  await sb.from("zad_life_events").update({ status: "confirmed", appointment_id: apptId, decided_at: decidedAt })
    .eq("id", id).eq("user_id", userId).eq("status", "proposed");
  return { ok: true, status: "confirmed", appointment_id: apptId };
}

/** The app's door. Only an app that sends `ask_conflict` gets the clash question (as a 200 `say`); an older app books as before. */
export async function decideLifeEventForApp(
  sb: SupabaseClient,
  userId: string,
  id: string,
  body: { yes?: unknown; ask_conflict?: unknown; confirm_conflict?: unknown },
): Promise<{ http: number; out: { ok: boolean; status: string; appointment_id?: string; say?: string[] } }> {
  const skipCheck = body.confirm_conflict === true || body.ask_conflict !== true;
  const out = await decideLifeEvent(sb, userId, id, body.yes === true, { source: "confirm" }, skipCheck);
  if (out.status === "conflict") return { http: 200, out: { ok: false, status: "conflict", say: (out.conflicts ?? []).map((c) => c.say) } };
  return { http: out.ok ? 200 : out.status === "not_found" ? 404 : 500, out };
}

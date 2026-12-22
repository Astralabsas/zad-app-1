// L3: plan how the phone's calendar events (next 14 days) map onto zad_appointments rows
// with source 'calendar'. Pure: no I/O, the action in index.ts applies the plan.

export interface CalendarEvent { ref: string; id?: string; title: string; starts_at: number; location: string | null }
export interface ExistingCalendarRow { id: string; title: string; starts_at: string; place_label: string | null }
export interface CalendarPlan {
  inserts: CalendarEvent[];
  updates: Array<{ id: string; patch: { title?: string; starts_at?: string; place_label?: string | null } }>;
  cancels: string[];
}

const DAY = 86_400_000;
export const MAX_CALENDAR_EVENTS = 200;

/** Drops what is not usable, trims and truncates the rest; first event per ref wins. */
export function validateCalendarEvents(raw: unknown, nowMs: number): CalendarEvent[] {
  if (!Array.isArray(raw)) return [];
  const seen = new Set<string>();
  const out: CalendarEvent[] = [];
  for (const e of raw.slice(0, MAX_CALENDAR_EVENTS)) {
    const ref = typeof e?.ref === "string" ? e.ref.trim() : "";
    const title = typeof e?.title === "string" ? e.title.trim().slice(0, 160).trim() : "";
    const at = Number(e?.starts_at);
    if (!ref || ref.length > 200 || title.length < 2 || seen.has(ref)) continue;
    if (!Number.isFinite(at) || at < nowMs - DAY || at > nowMs + 15 * DAY) continue;
    const loc = typeof e?.location === "string" ? e.location.trim().slice(0, 120) : "";
    seen.add(ref);
    out.push({ ref, title, starts_at: Math.round(at), location: loc || null });
  }
  return out;
}

/** The row id of a calendar event: sha-256 of "user|ref" shaped as a v4 UUID, so a re-sync finds the same row. */
export async function calendarRowId(userId: string, ref: string): Promise<string> {
  const h = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`${userId}|${ref}`))).slice(0, 16);
  h[6] = (h[6] & 0x0f) | 0x40;
  h[8] = (h[8] & 0x3f) | 0x80;
  const x = Array.from(h, (b) => b.toString(16).padStart(2, "0")).join("");
  return `${x.slice(0, 8)}-${x.slice(8, 12)}-${x.slice(12, 16)}-${x.slice(16, 20)}-${x.slice(20)}`;
}

/** Incoming events must carry `id` (calendarRowId); existing rows are matched by it. */
export function planCalendarSync(existing: ExistingCalendarRow[], incoming: CalendarEvent[], nowMs: number): CalendarPlan {
  const byRef = new Map(existing.map((r) => [r.id, r]));
  const inRefs = new Set(incoming.map((e) => e.id));
  const plan: CalendarPlan = { inserts: [], updates: [], cancels: [] };
  for (const e of incoming) {
    const row = byRef.get(e.id ?? "");
    if (!row) { plan.inserts.push(e); continue; }
    const patch: CalendarPlan["updates"][number]["patch"] = {};
    if (row.title !== e.title) patch.title = e.title;
    if (new Date(row.starts_at).getTime() !== e.starts_at) patch.starts_at = new Date(e.starts_at).toISOString();
    if ((row.place_label ?? null) !== e.location) patch.place_label = e.location;
    if (Object.keys(patch).length) plan.updates.push({ id: row.id, patch });
  }
  for (const r of existing) {
    // Past rows are history: never cancelled.
    if (!inRefs.has(r.id) && new Date(r.starts_at).getTime() >= nowMs) plan.cancels.push(r.id);
  }
  return plan;
}

const hex12 = async (t: string) =>
  Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(t))).slice(0, 6), (x) => x.toString(16).padStart(2, "0")).join("");

/** A valid switch-on time (ISO string) or null. */
export function parseEpoch(v: unknown): string | null {
  return typeof v === "string" && v.length <= 40 && Number.isFinite(Date.parse(v)) ? v : null;
}

/** Intent key of one change: a new epoch (switch turned on again) gives new keys, so re-adding works after a forget. */
export async function calendarIntentKey(id: string, epoch: string, change: unknown): Promise<string> {
  return `${id}:${await hex12(epoch)}:${await hex12(JSON.stringify(change))}`;
}

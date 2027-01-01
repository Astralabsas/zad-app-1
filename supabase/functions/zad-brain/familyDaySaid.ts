// Facts of a family day that the customer just said and nobody recorded (`said` on plan_family_day). The model only moves them
// from the sentence into fields; this file checks them. A number the customer did not say never reaches the plan.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { customerWords } from "../_shared/conversationLog.ts";
import { appointmentKindFor } from "../_shared/lifeEventDecide.ts";
import type { DayAppt } from "../_shared/or/familyDay.ts";
import { extractNumbers } from "../_shared/or/numberGuard.ts";

export interface SaidNeed { name: string; kind: "medicine" | "grocery"; forPerson: string | null; price: number | null }
export interface Said {
  appointments: Array<{ title: string; at: string; forPerson: string | null; cost: number | null; takenBy: string | null }>;
  needs: SaidNeed[];
  /** The money they say they have. */
  available: number | null;
  busy: Array<{ who: string; from: string; to: string }>;
  carWith: string | null;
}

export const minutes = (t: unknown): number | null => {
  const m = /^([01]\d|2[0-3]):([0-5]\d)/.exec(String(t ?? "").trim());
  return m ? Number(m[1]) * 60 + Number(m[2]) : null;
};

const MAX_ROWS = 5, MAX_TEXT = 120;
/** One line without our own quotes: a title or a name can reach another member's part. */
const oneLine = (v: unknown) => String(v ?? "").replace(/[\s\p{C}«»]+/gu, " ").trim();

/** The tool's `said`, or why it is refused. Nothing said is an empty one. */
export function readSaid(raw: unknown): Said | string {
  const r = (raw || {}) as Record<string, unknown>, bad: string[] = [];
  if (typeof r !== "object" || Array.isArray(r)) return "said لازم object";
  const rows = (key: string) => {
    const v = r[key] ?? [];
    if (Array.isArray(v) && v.length <= MAX_ROWS) return v.map((x) => (x ?? {}) as Record<string, unknown>);
    bad.push(`said.${key} لازم قايمة لحد ${MAX_ROWS}`);
    return [];
  };
  const text = (v: unknown, field: string) => {
    const s = oneLine(v);
    if (!s || s.length > MAX_TEXT) bad.push(`said.${field} لازم نص لحد ${MAX_TEXT} حرف`);
    return s;
  };
  const maybe = (v: unknown, field: string) => oneLine(v) ? text(v, field) : null;
  const time = (v: unknown, field: string) => {
    if (minutes(v) === null) bad.push(`said.${field} لازم HH:MM بنظام ٢٤ ساعة`);
    return String(v ?? "").trim().slice(0, 5);
  };
  const number = (v: unknown, field: string) => {
    if (v === undefined || v === null || v === "") return null;
    if (!(Number(v) >= 0 && Number(v) < Infinity)) bad.push(`said.${field} لازم رقم`);
    return Number(v);
  };
  const said: Said = {
    appointments: rows("appointments").map((a) => ({
      title: text(a.title, "appointments.title"), at: time(a.at, "appointments.at"), forPerson: maybe(a.for_person, "appointments.for_person"),
      cost: number(a.cost, "appointments.cost"), takenBy: maybe(a.taken_by, "appointments.taken_by"),
    })),
    needs: rows("needs").map((n) => {
      if (n.kind !== "medicine" && n.kind !== "grocery") bad.push("said.needs.kind لازم medicine أو grocery");
      return {
        name: text(n.name, "needs.name"), kind: n.kind === "medicine" ? "medicine" : "grocery", forPerson: maybe(n.for_person, "needs.for_person"),
        price: number(n.price, "needs.price"),
      };
    }),
    available: number(r.available, "available"),
    busy: rows("busy").map((b) => {
      const from = time(b.from, "busy.from"), to = time(b.to, "busy.to");
      if (from === to) bad.push("said.busy.from و said.busy.to لازم يختلفوا");
      return { who: text(b.who, "busy.who"), from, to };
    }),
    carWith: maybe(r.car_with, "car_with"),
  };
  return bad.length ? [...new Set(bad)].join("، ") : said;
}

/** The numbers of [said] that are not in the customer's own words, by field, so the model asks instead of filling them. */
export async function unsaidNumbers(sb: SupabaseClient, userId: string, said: Said, message: string): Promise<string[]> {
  const given: Array<[field: string, n: number | null]> = [
    ["المتاح", said.available],
    ...said.appointments.map((a): [string, number | null] => [`تكلفة «${a.title}»`, a.cost]),
    ...said.needs.map((n): [string, number | null] => [`سعر «${n.name}»`, n.price]),
  ];
  const unsaid = (words: string) => {
    // «5:00» and «الساعة 5» are hours, not amounts. People write «800ج», and extractNumbers reads a number glued to a letter as a name.
    const heard = extractNumbers(words.replace(/(?:ساع[ةه]\s+)?[0-9٠-٩]{1,2}:[0-9٠-٩]{2}|ساع[ةه]\s+[0-9٠-٩]{1,2}(?![0-9٠-٩])/g, " ").replace(/[0-9٠-٩](?=\p{L})/gu, "$& "));
    return given.filter(([, n]) => n !== null && !heard.includes(n));
  };
  if (!unsaid(message).length) return [];
  // Money said days ago has been spent since: only this talk counts.
  return unsaid(`${message} ${await customerWords(sb, userId, new Date(Date.now() - 6 * 3_600_000).toISOString())}`).map(([field]) => field);
}

/** A doctor by its title, so it is never moved or postponed. */
export const isMedical = (title: string) =>
  appointmentKindFor({ kind: "appointment", title, place: null }) === "medical" || /كشف|تطعيم|doctor|dentist/i.test(title);

/** The said appointments as the rows buildFamilyDay reads. Their hour is the home's own, so that day is built in UTC. */
export const saidRows = (said: Said, day: string): DayAppt[] =>
  said.appointments.map((a, i) => ({
    id: `said${i}`, title: a.title, kind: isMedical(a.title) ? "medical" : /شغل|دوام|اجتماع|work|meeting/i.test(a.title) ? "work" : "personal",
    starts_at: `${day}T${a.at}:00Z`, for_person: a.forPerson, expected_cost: a.cost,
  }));

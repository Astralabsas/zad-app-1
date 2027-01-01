// bookingCheck.ts — the schedule guard's reads (appointments, work, sleep, pharmacy) before a booking.
// Shared by the brain's booking_check page, the life-event decision and the Telegram bot.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { APPOINTMENT_RECURRENCES } from "./validators.ts";
import { normalizeForPerson } from "./shared.ts";
import { type BookingConflict, bookingConflicts, CLASH_WINDOW_MINUTES, type ScheduledLike } from "./scheduleGuard.ts";

/**
 * ٨ج.٥ من صفحة المواعيد (`booking_check`): نفس `bookingConflicts` اللي add_appointment بيشغّلها، على نفس المصادر —
 * المواعيد، `work_schedule`، النوم، وأدوية الصيدلية — من غير snapshot كامل. الصفحة بتعرض `say` وتسأل قبل الحفظ.
 * فشل أي قراية = الجزء ده بيتشال (الحارس مابيوقفش الحفظ).
 */
export async function bookingCheck(sb: SupabaseClient, userId: string, body: Record<string, unknown>): Promise<BookingConflict[] | null> {
  const title = String(body.title ?? "").trim();
  const startsAt = String(body.starts_at ?? "");
  if (title.length < 2 || !Number.isFinite(Date.parse(startsAt))) return null;
  const [{ data: u }, { data: prof }, { data: meds }, existing] = await Promise.all([
    sb.from("zad_users").select("country,sleep_bed,sleep_wake").eq("id", userId).maybeSingle(),
    sb.from("zad_customer_profile").select("work_schedule").eq("user_id", userId).maybeSingle(),
    sb.from("zad_pharmacy_items").select("name,for_person,dose_times").eq("user_id", userId),
    clashCandidates(sb, userId, startsAt),
  ]);
  const user = u as { country?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } | null;
  const { data: tz } = await sb.rpc("zad_market_timezone", { p_country: user?.country ?? null });
  return bookingConflicts({
    title, startsAt,
    kind: typeof body.kind === "string" ? body.kind : null,
    recurrence: APPOINTMENT_RECURRENCES.includes(String(body.recurrence)) ? String(body.recurrence) : "once",
    forPerson: normalizeForPerson(body.for_person),
    timeZone: typeof tz === "string" && tz ? tz : "UTC",
    existing,
    excludeId: typeof body.appointment_id === "string" ? body.appointment_id : null,
    workSchedule: (prof as { work_schedule?: string | null } | null)?.work_schedule ?? null,
    sleep: user?.sleep_bed && user?.sleep_wake
      ? { bed: String(user.sleep_bed).slice(0, 5), wake: String(user.sleep_wake).slice(0, 5) }
      : null,
    medicines: ((meds ?? []) as Array<{ name: string; for_person: string | null; dose_times: string | null }>)
      .map((m) => ({ name: m.name, for: m.for_person, times: m.dose_times })),
  });
}

/** المرة الواحدة اللي في نفس الساعة والمتكرر كله — اللي scheduleClashes بتقارن بيه. فشل القراية = [] (الحارس مابيوقفش الحفظ). */
export async function clashCandidates(sb: SupabaseClient, userId: string, startsAt: string): Promise<ScheduledLike[]> {
  const at = Date.parse(startsAt);
  if (!Number.isFinite(at)) return [];
  const lo = new Date(at - CLASH_WINDOW_MINUTES * 60_000).toISOString();
  const hi = new Date(at + CLASH_WINDOW_MINUTES * 60_000).toISOString();
  const { data, error } = await sb.from("zad_appointments").select("id,title,starts_at,recurrence,for_person,place_label,status")
    .eq("user_id", userId).eq("status", "upcoming")
    .or(`recurrence.in.(daily,weekly,monthly),and(starts_at.gte."${lo}",starts_at.lte."${hi}")`)
    .limit(200);
  if (error) {
    console.error("[schedule guard] read failed:", error.message);
    return [];
  }
  return (data ?? []) as ScheduledLike[];
}

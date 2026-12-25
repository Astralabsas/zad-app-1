// 4.7: منبّه حي. بنحسب وقت صحيان بكرة من أول ميعاد والطريق والجرعة الصبحية، وقبل النوم بساعة نقترحه (مرة) على
// طريق ١.١٤ (SET_NATIVE_ALARM). خلف ZAD_WAKE_SUGGEST (مقفول). بيكتب صف واحد بس في zad_job_sends: اقتراح واحد في اليوم.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { attentionTake } from "../_shared/attentionCap.ts";
import { claimSend } from "../_shared/jobSends.ts";
import { type AlarmSender, fcmAlarmSender, setNativeAlarm } from "./nativeAlarm.ts";
import { isQuietHourIn, localNowContext, quietWindowOf, resolveLocalIso } from "./shared.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";
import { allPages } from "../_shared/allPages.ts";

export const WAKE_SUGGEST_FLAG = "ZAD_WAKE_SUGGEST";
export const wakeSuggestEnabled = (): boolean => Deno.env.get(WAKE_SUGGEST_FLAG) === "1";

/** shortcut: الطريق ثابت ٣٠ دقيقة (مفيش تقدير مسافة في الكود لسه)، لما يتوفر تقدير حقيقي حطه في routeMin. */
export const DEFAULT_ROUTE_MIN = 30;
export const GET_READY_MIN = 45;
export const DOSE_BUFFER_MIN = 10;
export const MIN_GAIN_MIN = 20;
const EARLIEST_MIN = 4 * 60; // مانصحّيش قبل ٤ الفجر

export interface WakeDay {
  /** صحيانه المعتاد، دقايق من منتصف الليل (محلي). */
  usualWake: number;
  /** بداية أول ميعاد بكرة، دقايق محلية. */
  firstAppt?: number;
  routeMin?: number;
  /** مواعيد الجرعات، دقايق محلية. */
  doses?: number[];
}
export interface WakeResult { minutes: number; reason: "appointment" | "dose" | "usual" }

/** الأبكر من (الميعاد − الطريق − التجهيز) و(أول جرعة قبل الصحيان)، ومش أبعد من المعتاد. من غير سبب ⇒ المعتاد. */
export function wakeTime(d: WakeDay): WakeResult {
  let best: WakeResult = { minutes: d.usualWake, reason: "usual" };
  if (d.firstAppt !== undefined) {
    const m = Math.max(EARLIEST_MIN, d.firstAppt - (d.routeMin ?? DEFAULT_ROUTE_MIN) - GET_READY_MIN);
    if (m < best.minutes) best = { minutes: m, reason: "appointment" };
  }
  for (const t of d.doses ?? []) {
    const m = Math.max(EARLIEST_MIN, t - DOSE_BUFFER_MIN);
    if (t >= EARLIEST_MIN && m < best.minutes) best = { minutes: m, reason: "dose" };
  }
  return best;
}

const hm = (s: string | null | undefined): number | null => {
  const m = /^(\d{1,2}):(\d{2})/.exec(String(s ?? "").trim());
  return m && Number(m[1]) < 24 && Number(m[2]) < 60 ? Number(m[1]) * 60 + Number(m[2]) : null;
};

export interface WakeUserRow { id: string; country?: string | null; timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null }
export interface WakeSummary { checked: number; sent: number; skipped: number }

export async function runWakeSuggestions(
  sb: SupabaseClient, nowMs = Date.now(), sender: AlarmSender = fcmAlarmSender, run: RunPart = {},
): Promise<WakeSummary> {
  const out: WakeSummary = { checked: 0, sent: 0, skipped: 0 };
  const { data } = await allPages<WakeUserRow>((from, to) =>
    sb.from("zad_users").select("id,country,timezone,sleep_bed,sleep_wake")
      .not("sleep_bed", "is", null).not("sleep_wake", "is", null).order("id").range(from, to)
  );
  const users = data ?? [];
  const mine = new Set(accountsOfPart(users.map((u) => u.id), run.part, run.parts));
  for (const u of users.filter((u) => mine.has(u.id))) {
    out.checked++;
    try {
      const bed = hm(u.sleep_bed), usual = hm(u.sleep_wake);
      if (bed === null || usual === null) { out.skipped++; continue; }
      let tz = u.timezone || "";
      if (!tz) tz = String((await sb.rpc("zad_market_timezone", { p_country: u.country ?? null })).data ?? "") || "Africa/Cairo";
      const now = localNowContext(tz, new Date(nowMs));
      const nowHour = Number(now.time.slice(0, 2));
      // ساعة قبل النوم بالظبط (الكرون كل ساعة ⇒ مرة في اليوم).
      if (nowHour !== (Math.floor(bed / 60) + 23) % 24 || isQuietHourIn(nowHour, quietWindowOf(u.sleep_bed, u.sleep_wake))) { out.skipped++; continue; }
      const wake = await tomorrowWake(sb, u.id, tz, now, usual);
      if (wake.result.reason === "usual" || usual - wake.result.minutes < MIN_GAIN_MIN) { out.skipped++; continue; }
      // The hourly job sees each account twice an hour.
      if (!await claimSend(sb, "wake_suggest", u.id, "", now.date)) { out.skipped++; continue; }
      if (!await attentionTake(sb, u.id, "push", false)) { out.skipped++; continue; }
      const m = wake.result.minutes;
      const label = wake.result.reason === "appointment" ? `عشان ${wake.title}` : "عشان دواك الصبح";
      const sendAs: AlarmSender = { configured: sender.configured, send: (t, d) => sender.send(t, { ...d, suggest: "1" }) };
      const r = JSON.parse(await setNativeAlarm(sb, u.id, { hour: Math.floor(m / 60), minute: m % 60, label }, sendAs, true));
      if (r.status === "sent") out.sent++; else out.skipped++;
    } catch (e) {
      console.warn("[wake_suggest] user failed:", (e as Error)?.message);
      out.skipped++;
    }
  }
  return out;
}

async function tomorrowWake(
  sb: SupabaseClient, userId: string, tz: string, now: ReturnType<typeof localNowContext>, usual: number,
): Promise<{ result: WakeResult; title: string }> {
  const day = new Date(Date.parse(`${now.date}T00:00:00Z`) + 86_400_000).toISOString().slice(0, 10);
  const start = resolveLocalIso(`${day}T00:00`, now.utc_offset);
  let firstAppt: number | undefined, title = "";
  if (start) {
    const { data } = await sb.from("zad_appointments").select("title,starts_at").eq("user_id", userId).eq("status", "upcoming")
      .gte("starts_at", start).lt("starts_at", new Date(Date.parse(start) + 86_400_000).toISOString())
      .order("starts_at", { ascending: true }).limit(1);
    const a = (data ?? [])[0] as { title: string; starts_at: string } | undefined;
    if (a) {
      firstAppt = hm(localNowContext(tz, new Date(a.starts_at)).time) ?? undefined;
      title = a.title.slice(0, 40);
    }
  }
  const { data: meds } = await sb.from("zad_pharmacy_items").select("dose_times").eq("user_id", userId).not("dose_times", "is", null).limit(200);
  const doses = ((meds ?? []) as { dose_times: string }[]).flatMap((r) => r.dose_times.split(",").map(hm)).filter((n): n is number => n !== null);
  return { result: wakeTime({ usualWake: usual, firstAppt, doses }), title };
}

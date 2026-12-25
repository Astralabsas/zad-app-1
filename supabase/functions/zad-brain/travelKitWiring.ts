// 4.11 + 4.13: لما رحلة تتعرف (إشعار طيران في zad_notification_reads kind=trip)، رسالة واحدة: تعارضات الرحلة (مواعيد، تجديد أدوية)
// وقايمة الأدوية اللي تتجهّز. خلف ZAD_TRAVEL_KIT (مقفول افتراضياً)، على كرون family-morning-digest، من غير ميجريشن. بتعدّي من pushToDevice (سقف الانتباه).
// ماينفعش نقول إن دوا متاح في بلد تانية: الرسالة عن اللي عند المستخدم بس.
// shortcut: الإشعار فيه تاريخ الرحلة بس، فالمدة ٧ أيام ثابتة؛ مفيش جدول امتحانات (الامتحانات خارج التعارض)؛ كل موعد في zad_appointments بيتعامل «طبيب»؛
// مفيش حقل «يتبرد» فـcold=false؛ التكرار متحكم فيه بإن الإشعار اتقرا في آخر ٢٤ ساعة (كرون يومي)، وclaimSend بيمنعه في نفس اليوم.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type Med, travelKit } from "../_shared/travelKit.ts";
import { type LifeEvent, tripClash } from "../_shared/tripClash.ts";
import { allPages } from "../_shared/allPages.ts";
import { claimSend } from "../_shared/jobSends.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";

export function travelKitEnabled(get: (k: string) => string | undefined): boolean {
  const v = (get("ZAD_TRAVEL_KIT") ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

const DAY = 86_400_000;
export const TRIP_DAYS = 7;

type PharmRow = { name: string; for_person: string | null; daily_dose_count: number | null; remaining_quantity: number | null; units_per_dose: number | null };
type ApptRow = { title: string; starts_at: string; for_person: string | null };

/** صفوف الصيدلية → أدوية الشنطة + أحداث «تجديد» (يوم ما الكمية تخلص) */
export function mapPharmacy(rows: PharmRow[], nowMs: number): { meds: Med[]; refills: LifeEvent[] } {
  const meds: Med[] = [], refills: LifeEvent[] = [];
  for (const r of rows) {
    const doses = Number(r.daily_dose_count) || 0;
    if (doses <= 0) continue;
    const perDose = Number(r.units_per_dose) || 1;
    const left = Number(r.remaining_quantity) || 0;
    meds.push({ name: r.name, owner: r.for_person, dosesPerDay: doses * perDose, unitsLeft: left, cold: false });
    refills.push({ date: new Date(nowMs + Math.floor(left / (doses * perDose)) * DAY).toISOString(), title: `تجديد ${r.name}`, person: r.for_person, kind: "refill" });
  }
  return { meds, refills };
}

export function travelMessage(city: string, from: string, meds: Med[], events: LifeEvent[]): string {
  const to = new Date(Date.parse(from) + (TRIP_DAYS - 1) * DAY).toISOString().slice(0, 10);
  const clash = tripClash({ from, to, city }, events);
  const kit = travelKit(meds, TRIP_DAYS);
  const lines = [clash.question, kit.summary];
  for (const l of kit.lines.filter((x) => x.short > 0 || x.note).slice(0, 5)) {
    lines.push(`${l.name}${l.owner ? ` (${l.owner})` : ""}${l.short > 0 ? `: ينقص ${l.short}` : ""}${l.note ? ` - ${l.note}` : ""}`);
  }
  return lines.join("\n");
}

export type TravelPush = (userId: string, title: string, body: string) => Promise<string>;

export async function runTravelKit(sb: SupabaseClient, push: TravelPush, now: Date = new Date(), run: RunPart = {}) {
  const nowMs = now.getTime();
  const { data: all } = await allPages<{ user_id: string; extracted: { date?: string | null; place?: string | null } }>((start, end) =>
    sb.from("zad_notification_reads").select("user_id,extracted")
      .eq("kind", "trip").gte("read_at", new Date(nowMs - DAY).toISOString()).order("id").range(start, end)
  );
  const mine = new Set(accountsOfPart([...new Set((all ?? []).map((r) => r.user_id))], run.part, run.parts));
  const reads = (all ?? []).filter((r) => mine.has(r.user_id));
  let sent = 0, skipped = 0;
  for (const r of reads) {
    const from = r.extracted?.date?.slice(0, 10);
    const ms = from ? Date.parse(from) : NaN;
    // رحلة قادمة خلال ٦٠ يوم بس.
    if (!from || !r.extracted.place || !(ms >= nowMs - DAY) || ms > nowMs + 60 * DAY) { skipped++; continue; }
    const to = new Date(ms + TRIP_DAYS * DAY).toISOString();
    const [{ data: ph }, { data: ap }] = await Promise.all([
      sb.from("zad_pharmacy_items").select("name,for_person,daily_dose_count,remaining_quantity,units_per_dose").eq("user_id", r.user_id),
      sb.from("zad_appointments").select("title,starts_at,for_person").eq("user_id", r.user_id).gte("starts_at", from).lte("starts_at", to),
    ]);
    const { meds, refills } = mapPharmacy((ph ?? []) as PharmRow[], nowMs);
    const appts: LifeEvent[] = ((ap ?? []) as ApptRow[]).map((a) => ({ date: a.starts_at, title: a.title, person: a.for_person, kind: "doctor" }));
    if (!await claimSend(sb, "travel_kit", r.user_id, `${from}:${r.extracted.place}`, now.toISOString().slice(0, 10))) continue;
    try {
      (await push(r.user_id, "رحلتك القادمة", travelMessage(r.extracted.place, from, meds, [...appts, ...refills]))) === "sent" ? sent++ : skipped++;
    } catch (e) { console.error("[travel_kit] push failed:", (e as Error).message); skipped++; }
  }
  return { trips: reads.length, sent, skipped };
}

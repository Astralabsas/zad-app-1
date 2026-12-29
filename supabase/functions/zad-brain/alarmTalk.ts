// An alarm asked for with a reminder: what the phone did is said, and one asked for right after a reminder is for that reminder.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type AlarmSender, setNativeAlarm, setNativeTimer } from "./nativeAlarm.ts";
import { plain } from "./saidTime.ts";

/** Asked to ring, and no phone took it. The Gulf versions are in guardReplies.ts. */
export const NOT_RUNG = "المنبه نفسه ماقدرتش أشغّله على موبايلك: هيوصلك رسالة وصوت في الوقت، ولو محتاج جرس اظبطه من ساعة الموبايل.";
export const CANCEL_WHAT = "ألغي إيه بالظبط؟ قولّي اسمه وأنا ألغيه.";

const ALARM = /^(?:و?(?:ال|بال)?منبه|ب?منبه|ب?تنبيه|و?يرن)$/;
const ASK = /^و?(?:اظبط|ظبط|اضبط|اظبطلي|ظبطلي|اضبطلي|اظبطه|ظبطه|حط|حطلي|شغل|شغللي|عاوز|عايز|عاوزه|عايزه|ابي|ابغي|خليه|خليها)$/;
const FILLER = /^(?:لا|لاء|لأ|انا|بقولك|يا|زاد|طب|طيب|كمان|برضو|عليه|عليها|علي|الموبايل|موبايلي|الجوال|جوالي|لو|سمحت|من|فضلك|بصوت|بس|معاه|معاها)$/;

/** «اظبط المنبه»: an alarm and nothing else. A time, a day, a «مش» or any other word leaves it to the model. */
export function asksOnlyForAlarm(message: string): boolean {
  const words = plain(message).split(" ").filter(Boolean);
  return words.some((w) => /منبه/.test(w)) && words.some((w) => ASK.test(w)) && words.every((w) => ALARM.test(w) || ASK.test(w) || FILLER.test(w));
}

const localParts = (iso: string, tz: string) =>
  new Intl.DateTimeFormat("en-GB", { timeZone: tz, hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(new Date(iso)).split(":").map(Number);

/** true = a phone took the alarm. Only the next 24 hours: the phone's alarm has no date. */
export async function ringAt(sb: SupabaseClient, userId: string, tz: string, startsAt: string, label: string, sender?: AlarmSender, enabled?: boolean): Promise<boolean> {
  const ahead = Date.parse(startsAt) - Date.now();
  if (!(ahead > 0 && ahead <= 86_400_000)) return false;
  // «بعد دقيقة»: a push that lands past the minute would set the clock for tomorrow; a countdown cannot.
  let res: string;
  if (ahead <= 120_000) {
    res = await setNativeTimer(sb, userId, { duration_seconds: Math.max(1, Math.round(ahead / 1000)), label }, sender, enabled);
  } else {
    const [hour, minute] = localParts(startsAt, tz);
    res = await setNativeAlarm(sb, userId, { hour, minute, label }, sender, enabled);
  }
  const sent = res.includes('"status":"sent"');
  if (!sent) console.warn("[alarm] not sent:", /"reason":"(\w+)"/.exec(res)?.[1] ?? "switched off or refused");
  return sent;
}

/** The reminder saved in the last quarter of an hour and still ahead. null = none, and the model answers. */
export async function alarmForLastReminder(
  sb: SupabaseClient, userId: string, message: string, tz: () => Promise<string>, gulf: () => Promise<boolean>, sender?: AlarmSender, enabled?: boolean,
): Promise<string | null> {
  if (!asksOnlyForAlarm(message)) return null;
  const { data, error } = await sb.from("zad_appointments").select("title,starts_at").eq("user_id", userId).eq("status", "upcoming")
    .gt("created_at", new Date(Date.now() - 15 * 60_000).toISOString()).gt("starts_at", new Date().toISOString())
    .order("created_at", { ascending: false }).limit(1);
  const row = error ? null : (data as Array<{ title: string; starts_at: string }> | null)?.[0];
  if (!row) return null;
  const zone = await tz(), g = await gulf();
  const at = new Date(row.starts_at).toLocaleString("ar-EG", { timeZone: zone, hour: "numeric", minute: "2-digit" });
  if (await ringAt(sb, userId, zone, row.starts_at, row.title, sender, enabled)) {
    return g ? `تم، أرسلت المنبه لجوالك على «${row.title}» الساعة ${at}.` : `تمام، بعتّ المنبه لموبايلك على «${row.title}» الساعة ${at}.`;
  }
  return g ? `«${row.title}» مسجل الساعة ${at}. ${NOT_RUNG}` : `«${row.title}» متسجل الساعة ${at}. ${NOT_RUNG}`;
}

/** «الغي» alone, after a message of Zad that asked nothing: what to cancel is not known. */
export const bareCancel = (message: string, asked: string | undefined): boolean =>
  /^(?:الغي|الغيه|الغيها|الغاء|كنسل|كنسله|امسحه|امسحها)$/.test(plain(message)) && !/[؟?]/.test(asked ?? "");

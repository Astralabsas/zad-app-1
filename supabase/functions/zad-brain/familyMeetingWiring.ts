// 4.10: اجتماع العيلة الأسبوعي. كل جمعة رسالة واحدة هادية بملخص الأسبوع (المنجَز، المتأخر، القادم) من family_chores.
// خلف ZAD_FAMILY_MEETING (مقفول افتراضياً). بيركب على كرون family-morning-digest (05:10 UTC = صباح الجمعة في مصر والخليج) فمفيش ميجريشن.
// الرسالة بتعدّي من pushToDevice فسقف الانتباه (4.2) بيتطبق عليها (اللحظة family_meeting = normal).
// shortcut: الجمعة بتوقيت UTC وقت الكرون، ومفيش سجل إرسال (الكرون مرة في اليوم)؛ لو اتكرر الكرون هتتبعت تاني.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type Chore, familyMeeting } from "../_shared/familyMeeting.ts";
import { allPages } from "../_shared/allPages.ts";
import { inChunks } from "../_shared/inChunks.ts";
import { claimSend } from "../_shared/jobSends.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";

export function familyMeetingEnabled(get: (k: string) => string | undefined): boolean {
  const v = (get("ZAD_FAMILY_MEETING") ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

export const isFriday = (now: Date): boolean => now.getUTCDay() === 5;

/** هل الكرون ده يبعت اجتماع؟ (فلاج مفتوح + جمعة) */
export function shouldRunMeeting(get: (k: string) => string | undefined, now: Date): boolean {
  return familyMeetingEnabled(get) && isFriday(now);
}

type MemberRow = { id: string; family_id: string; user_id: string | null; role: string | null; alias: string | null };
type ChoreRow = { assigned_to: string | null; title: string; due_date: string | null; is_completed: boolean; completed_at: string | null; family_id: string };

export function meetingBody(c: ReturnType<typeof familyMeeting>): string {
  const lines = [c.headline];
  if (c.done.length > 1) lines.push(`شالوا البيت الأسبوع ده: ${c.done.map((d) => `${d.owner} (${d.count})`).join("، ")}`);
  if (c.late.length) lines.push(`متأخرة: ${c.late.map((l) => l.title).join("، ")}`);
  if (c.nextWeek.length) lines.push(`الأسبوع القادم: ${c.nextWeek.map((n) => `${n.owner} (${n.titles.length})`).join("، ")}`);
  return lines.join("\n");
}

export type MeetingPush = (userId: string, title: string, body: string) => Promise<string>;

export async function runFamilyMeeting(sb: SupabaseClient, push: MeetingPush, now: Date = new Date(), run: RunPart = {}) {
  const today = now.toISOString().slice(0, 10);
  const weekStart = new Date(now.getTime() - 7 * 86_400_000).toISOString();
  const { data: mrows } = await allPages<MemberRow>((from, to) =>
    sb.from("family_members").select("id,family_id,user_id,role,alias").not("family_id", "is", null).order("id").range(from, to)
  );
  const members = (mrows ?? []) as MemberRow[];
  const byFamily = new Map<string, MemberRow[]>();
  for (const m of members) byFamily.set(m.family_id, [...(byFamily.get(m.family_id) ?? []), m]);
  // عيلة فيها فرد واحد مالهاش اجتماع.
  const mine = new Set(accountsOfPart([...byFamily.keys()], run.part, run.parts));
  const families = [...byFamily.entries()].filter(([f, ms]) => ms.length > 1 && mine.has(f));
  if (!families.length) return { families: 0, sent: 0, skipped: 0 };
  const chores = await inChunks<ChoreRow>(families.map(([f]) => f), (ids, from, to) =>
    sb.from("family_chores").select("family_id,assigned_to,title,due_date,is_completed,completed_at")
      .in("family_id", ids).or(`is_completed.eq.false,completed_at.gte.${weekStart}`).order("id").range(from, to));
  let sent = 0, skipped = 0;
  for (const [fam, ms] of families) {
    const alias = new Map(ms.map((m) => [m.id, (m.alias ?? "").trim() || "البيت"] as const));
    const list: Chore[] = chores.filter((c) => c.family_id === fam).map((c) => ({
      title: c.title, owner: c.assigned_to ? alias.get(c.assigned_to) ?? null : null,
      due: c.due_date, doneAt: c.is_completed ? c.completed_at : null,
    }));
    if (!list.length) { skipped++; continue; }
    const body = meetingBody(familyMeeting(list, today));
    // القاصرين مابيستلموش (زي الموجز): role=child بره.
    for (const m of ms) {
      if (!m.user_id || m.role === "child") continue;
      if (!await claimSend(sb, "family_meeting", m.user_id, fam, today)) continue;
      try { (await push(m.user_id, "اجتماع العيلة الأسبوعي", body)) === "sent" ? sent++ : skipped++; } catch (e) {
        console.error("[family_meeting] push failed:", (e as Error).message); skipped++;
      }
    }
  }
  return { families: families.length, sent, skipped };
}

// زرار «أيوه رحت» تحت سؤال «رحت الموعد؟» (20261202220000). الميعاد من صف اللحظة بملكية العميل، والكتابة «done» من
// الباب الوحيد: appointment.updated «done» للمرة الواحدة، و appointment.occurrence_confirmed للمتكرر. ميعاد مش 'upcoming' مابيتغيرش.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AuditScope } from "../zad-brain/audit.ts";
import { isDoseAppointment } from "../zad-brain/scheduleGuard.ts";
import { commitIntent, refusalText } from "../zad-brain/commitIntent.ts";

export async function confirmAppointmentAttended(
  sb: SupabaseClient, userId: string, momentId: string, scope: AuditScope = { source: "telegram" },
): Promise<string> {
  const { data: momentRow } = await sb.from("zad_voice_moments").select("moment,facts")
    .eq("id", momentId).eq("user_id", userId).maybeSingle();
  const moment = momentRow as { moment: string; facts: Record<string, unknown> } | null;
  // ميعاد قاصر (E29-3): الصف مش بتاع البالغ، ومين مسموح له بيقرره الباب في القاعدة. صف تأكيد بس.
  if (moment?.moment === "child_appointment_check") {
    const c = await commitIntent(sb, userId, scope, "confirm_appointment_attended", { momentId }, "appointment.occurrence_confirmed", {
      item_id: String(moment.facts?.appointment_id ?? ""), occurrence_at: String(moment.facts?.starts_at ?? ""),
    });
    if (!c.ok) return `مرفوض: ${refusalText(c.reason).replace(/^مرفوض:\s*/, "")}`;
    return `تمام، سجلت إن ${String(moment.facts?.child_name ?? "الصغير")} راح ميعاد «${String(moment.facts?.title ?? "")}».`;
  }
  const id = moment?.moment === "appointment_went_check" ? String(moment.facts?.appointment_id ?? "") : "";
  const { data: row } = id
    ? await sb.from("zad_appointments").select("title,status,recurrence").eq("id", id).eq("user_id", userId).maybeSingle()
    : { data: null };
  const appt = row as { title: string; status: string; recurrence?: string } | null;
  if (!appt) return "مرفوض: الميعاد ده مش موجود عندي — راجع مواعيدك في التطبيق.";
  if (appt.status === "done") return `ميعاد «${appt.title}» متسجل إنه تم قبل كده.`;
  if (appt.status !== "upcoming") return `مرفوض: ميعاد «${appt.title}» اتلغى، فماغيرتش حاجة.`;
  // المتكرر: تأكيد للمرة اللي اتسأل عنها بس (حتى لو الصف اتنقل للي بعدها)، والسلسلة زي ما هي.
  if (appt.recurrence && appt.recurrence !== "once") {
    const { data: facts } = await sb.from("zad_voice_moments").select("facts").eq("id", momentId).eq("user_id", userId).maybeSingle();
    const occurrence = String((facts as { facts?: Record<string, unknown> } | null)?.facts?.starts_at ?? "");
    if (!occurrence) return "مرفوض: مش عارف أنهي مرة من الميعاد — أكدها من «مواعيدي».";
    const c = await commitIntent(sb, userId, scope, "confirm_appointment_attended", { momentId }, "appointment.occurrence_confirmed", {
      item_id: id, occurrence_at: occurrence,
    });
    if (!c.ok) return `مرفوض: ${refusalText(c.reason).replace(/^مرفوض:\s*/, "")}`;
    if (await isDoseAppointment(sb, userId, appt.title).catch(() => false)) return `تمام، سجلت إنك خدت «${appt.title}» المرة دي.`;
    return `تمام، سجلت إنك رحت ميعاد «${appt.title}» المرة دي. الميعاد لسه متكرر.`;
  }
  const w = await commitIntent(sb, userId, scope, "confirm_appointment_attended", { momentId }, "appointment.updated", {
    item_id: id, patch: { status: "done" },
  });
  if (!w.ok) return `مرفوض: ${refusalText(w.reason).replace(/^مرفوض:\s*/, "")}`;
  return `تمام، سجلت إن ميعاد «${appt.title}» تم.`;
}

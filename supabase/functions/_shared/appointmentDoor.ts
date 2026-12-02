// زرار «أيوه رحت» تحت سؤال «رحت الموعد؟» (20261202220000). الميعاد من صف اللحظة بملكية العميل، والكتابة «done» من
// الباب الوحيد (appointment.updated) زي زرار «تم». ميعاد مش 'upcoming' مابيتغيرش.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AuditScope } from "../zad-brain/audit.ts";
import { commitIntent, refusalText } from "../zad-brain/commitIntent.ts";

export async function confirmAppointmentAttended(
  sb: SupabaseClient, userId: string, momentId: string, scope: AuditScope = { source: "telegram" },
): Promise<string> {
  const { data: momentRow } = await sb.from("zad_voice_moments").select("moment,facts")
    .eq("id", momentId).eq("user_id", userId).maybeSingle();
  const moment = momentRow as { moment: string; facts: Record<string, unknown> } | null;
  const id = moment?.moment === "appointment_went_check" ? String(moment.facts?.appointment_id ?? "") : "";
  const { data: row } = id
    ? await sb.from("zad_appointments").select("title,status").eq("id", id).eq("user_id", userId).maybeSingle()
    : { data: null };
  const appt = row as { title: string; status: string } | null;
  if (!appt) return "مرفوض: الميعاد ده مش موجود عندي — راجع مواعيدك في التطبيق.";
  if (appt.status === "done") return `ميعاد «${appt.title}» متسجل إنه تم قبل كده.`;
  if (appt.status !== "upcoming") return `مرفوض: ميعاد «${appt.title}» اتلغى، فماغيرتش حاجة.`;
  const w = await commitIntent(sb, userId, scope, "confirm_appointment_attended", { momentId }, "appointment.updated", {
    item_id: id, patch: { status: "done" },
  });
  if (!w.ok) return `مرفوض: ${refusalText(w.reason).replace(/^مرفوض:\s*/, "")}`;
  return `تمام، سجلت إن ميعاد «${appt.title}» تم.`;
}

// التاريخ المرضي: الأدوية اللي اتشالت من الصيدلية (zad_medicine_history). قراءة بس، ونفس شرط الموافقة بتاع الدوا.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { medicineHolder } from "./familyMedicine.ts";

const REASONS: Record<string, string> = { course_ended: "الكورس خلص", stopped: "اتوقف", deleted_by_user: "اتمسح" };

export async function medicineHistory(sb: SupabaseClient, userId: string, input: { for_person?: unknown; for_member_id?: unknown }): Promise<string> {
  const holder = await medicineHolder(sb, userId, input);
  if ("refused" in holder) return `مرفوض: ${holder.refused}`;
  const { data, error } = await sb.from("zad_medicine_history").select("name,stopped_at,stop_reason,row_data")
    .eq("user_id", holder.ownerId).order("stopped_at", { ascending: false }).limit(200);
  if (error) return `مقدرتش أقرا التاريخ دلوقتي: ${error.message}`;
  const rows = ((data ?? []) as Array<{ name: string; stopped_at: string; stop_reason: string; row_data: { for_person?: string | null; is_private?: boolean | null; dosage?: string | null } }>)
    .filter((r) => holder.ownerId === userId ? !holder.forPerson || r.row_data.for_person === holder.forPerson
      // صيدلية فرد تاني: دواه هو بس، والمقفول مابيظهرش.
      : !r.row_data.for_person && !r.row_data.is_private);
  if (rows.length === 0) return "مفيش أدوية قديمة متسجلة.";
  return JSON.stringify(rows.map((r) => ({
    name: r.name, dosage: r.row_data.dosage ?? null, for_person: r.row_data.for_person ?? holder.memberName,
    stopped_on: r.stopped_at.slice(0, 10), reason: REASONS[r.stop_reason] ?? r.stop_reason,
  })));
}

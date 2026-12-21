// أدوية البيت اللي السائل من حقه يشوفها، لخطة الصرف: اللي بيشتري غير اللي بياخد الدوا.
// القراية بـservice role فمفيش RLS؛ القرار من مصفوفة الرؤية (_shared/or/visibilityMatrix.ts). أي قراية فشلت
// = أدوية السائل بس، والقاصر مالوش صيدلية خالص.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import type { RunOutRow } from "../_shared/or/medicineRunOut.ts";

type Row = RunOutRow & { user_id: string; is_private?: boolean | null };

export async function householdMedicines(
  sb: SupabaseClient, userId: string, familyId: string | null,
): Promise<{ rows: RunOutRow[]; failed: boolean }> {
  const scope = await loadFamilyScope(sb, userId, familyId);
  // مش متأكدين مين القاصر ⇒ مانقراش لحد. والقاصر مالوش صيدلية.
  if (scope.degraded) return { rows: [], failed: true };
  if (!scope.can(userId, "medicines")) return { rows: [], failed: false };
  const ids = [...new Set([userId, ...scope.members.map((m) => m.id)])];
  const medRes = await sb.from("zad_pharmacy_items")
    .select("user_id,name,remaining_quantity,daily_dose_count,units_per_dose,is_private").in("user_id", ids).limit(200);
  if (medRes.error) return { rows: [], failed: true };
  const rows = ((medRes.data ?? []) as Row[]).filter((r) => scope.can(r.user_id, "medicines", { medicinePrivate: r.is_private === true }));
  return { rows, failed: false };
}

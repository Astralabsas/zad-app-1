// أدوية البيت اللي السائل من حقه يشوفها، لخطة الصرف: اللي بيشتري غير اللي بياخد الدوا.
// القراية بـservice role فمفيش RLS؛ القرار من مصفوفة الرؤية (_shared/or/visibilityMatrix.ts). أي قراية فشلت
// = أدوية السائل بس، والقاصر مالوش صيدلية خالص.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { canSee, type Person } from "../_shared/or/visibilityMatrix.ts";
import type { RunOutRow } from "../_shared/or/medicineRunOut.ts";

type Member = { user_id: string | null; role: string | null; family_id: string | null };
type Row = RunOutRow & { user_id: string; is_private?: boolean | null };

export async function householdMedicines(
  sb: SupabaseClient, userId: string, familyId: string | null,
): Promise<{ rows: RunOutRow[]; failed: boolean }> {
  let members: Member[] = [];
  const minors = new Set<string>();
  const consented = new Set<string>();
  if (familyId) {
    const memberRes = await sb.from("family_members").select("user_id,role,family_id").eq("family_id", familyId).limit(30);
    members = memberRes.error ? [] : (memberRes.data ?? []) as Member[];
  }
  const ids = [...new Set([userId, ...members.map((m) => m.user_id).filter((x): x is string => !!x)])];
  const [childRes, shareRes] = await Promise.all([
    sb.from("zad_household_members").select("linked_user_id").eq("kind", "child").is("archived_at", null)
      .in("linked_user_id", ids),
    sb.from("zad_family_shares").select("owner_id").eq("viewer_id", userId).eq("scope", "medicines").eq("status", "granted"),
  ]);
  for (const r of (childRes.data ?? []) as Array<{ linked_user_id: string | null }>) minors.add(r.linked_user_id ?? "");
  for (const r of (shareRes.data ?? []) as Array<{ owner_id: string }>) consented.add(r.owner_id);

  const person = (id: string): Person => {
    const m = members.find((x) => x.user_id === id);
    return { id, minor: m?.role === "child" || minors.has(id), guardian: m?.role === "admin", familyId: m?.family_id ?? null };
  };
  const me = person(userId);
  // مش متأكدين مين القاصر ⇒ مانقراش لحد.
  if (childRes.error || me.minor) return { rows: [], failed: !!childRes.error };

  const medRes = await sb.from("zad_pharmacy_items")
    .select("user_id,name,remaining_quantity,daily_dose_count,units_per_dose,is_private").in("user_id", ids).limit(200);
  if (medRes.error) return { rows: [], failed: true };
  const rows = ((medRes.data ?? []) as Row[]).filter((r) =>
    canSee(me, { ...person(r.user_id), medicinePrivate: r.is_private === true }, "medicines", { medicines: consented.has(r.user_id) })
  );
  return { rows, failed: false };
}

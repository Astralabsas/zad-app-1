// familyMembers.ts — أفراد عيلة العميل اللي ممكن الدوا يروح صيدليتهم (قرار المالك ١٣/١١/٢٠٢٦).
// مشترك بين العقل (add_pharmacy_item، zad-brain/familyMedicine.ts) والبوت (أزرار «لمين؟» تحت فاتورة الصيدلية).
// الشرط الوحيد للكتابة في صيدلية حد تاني: zad_family_share_granted(viewer = اللي بيسجّل، owner = الفرد،
// 'medicines') — نفس الدالة اللي بتفتح الرؤية، وبتتأكد إن الاتنين لسه في نفس العيلة.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { resolveKin } from "./kinship.ts";

/** صلة القرابة (بعد normalizeForPerson في zad-brain/shared.ts) ⇐ household_role في ملف الفرد. */
export const KIN_ROLES: Record<string, readonly string[]> = {
  "ماما": ["mother"],
  "بابا": ["father"],
  // بالظبط، من غير «أم البيت»: ابن بيقول «مراتي» وأمه دورها mother ⇒ الدوا كان هيروح حساب أمه.
  "مراتي": ["wife"],
  "جوزي": ["husband"],
};

export interface FamilyCandidate {
  userId: string;
  role: string | null;
  name: string;
  /** وافق إن اللي بيسجّل يتابع أدويته. */
  granted: boolean;
  /** الصلة المحفوظة (zad_member_relations) واللقب، ودور اللي بيسجّل في البيت (لاستنتاج «أخويا»). */
  relation?: string | null;
  label?: string | null;
  viewerRole?: string | null;
}

const asKin = (c: FamilyCandidate) => ({
  userId: c.userId, name: c.name, relation: c.relation ?? null, label: c.label ?? null, householdRole: c.role,
});

/** الصلات اللي [ownerId] حفظها لأفراد عيلته: userId ⇒ {relation,label}. فشل القراية = فاضية. */
export async function loadRelations(sb: SupabaseClient, ownerId: string): Promise<Map<string, { relation: string; label: string | null }>> {
  const { data } = await sb.from("zad_member_relations").select("member_id,relation,label").eq("owner_id", ownerId);
  return new Map(((data ?? []) as Array<{ member_id: string; relation: string; label: string | null }>)
    .map((r) => [r.member_id, { relation: r.relation, label: r.label }]));
}

/**
 * الفرد اللي صلة القرابة دي بتشاور عليه: واحد بس في العيلة بالدور ده وموافق. اتنين بنفس الدور (أو
 * مفيش موافقة) ⇒ null، والدوا يفضل على حساب اللي بيسجّل — التخمين هنا معناه دوا في حساب غلط.
 */
export function pickKinMember(forPerson: string | null, candidates: readonly FamilyCandidate[]): FamilyCandidate | null {
  if (!forPerson) return null;
  const r = resolveKin(forPerson, candidates.map(asKin), candidates[0]?.viewerRole);
  if (r.kind !== "ok") return null;
  const m = candidates.find((c) => c.userId === r.candidate.userId) ?? null;
  return m?.granted ? m : null;
}

/** أفراد عيلة اللي بيسجّل (غيره)، بدورهم واسمهم وهل وافقوا على متابعة الأدوية. */
export async function familyMedicineCandidates(sb: SupabaseClient, senderId: string): Promise<FamilyCandidate[]> {
  const { data: mine } = await sb.from("family_members").select("family_id").eq("user_id", senderId);
  const families = ((mine ?? []) as Array<{ family_id: string }>).map((m) => m.family_id);
  if (families.length === 0) return [];
  const { data: members } = await sb.from("family_members").select("user_id,alias").in("family_id", families)
    .neq("user_id", senderId);
  const rows = (members ?? []) as Array<{ user_id: string; alias: string | null }>;
  if (rows.length === 0) return [];
  const ids = [...new Set(rows.map((r) => r.user_id))];
  const { data: profiles } = await sb.from("zad_customer_profile").select("user_id,household_role,preferred_name")
    .in("user_id", ids);
  const [relations, mine2] = await Promise.all([
    loadRelations(sb, senderId).catch(() => new Map<string, { relation: string; label: string | null }>()),
    sb.from("zad_customer_profile").select("household_role").eq("user_id", senderId).maybeSingle(),
  ]);
  const viewerRole = ((mine2.data as { household_role?: string | null } | null)?.household_role) ?? null;
  const profileOf = new Map(((profiles ?? []) as Array<{ user_id: string; household_role: string | null; preferred_name: string | null }>)
    .map((p) => [p.user_id, p]));
  const out: FamilyCandidate[] = [];
  for (const id of ids) {
    const { data: granted } = await sb.rpc("zad_family_share_granted", { p_viewer: senderId, p_owner: id, p_scope: "medicines" });
    const p = profileOf.get(id);
    const alias = rows.find((r) => r.user_id === id)?.alias ?? "";
    out.push({
      userId: id,
      role: p?.household_role ?? null,
      name: (p?.preferred_name ?? "").trim() || alias.trim() || "فرد من العيلة",
      granted: granted === true,
      relation: relations.get(id)?.relation ?? null,
      label: relations.get(id)?.label ?? null,
      viewerRole,
    });
  }
  return out;
}


// ── «لمين الدوا؟» (طلب المالك ٢٠٢٦-١٢-٠٣) ────────────────────────────────────────────────────────

/** حد غير العميل ممكن الدوا يكون ليه. userId = فرد موافق (صيدليته هو)، وإلا اسم على حساب اللي بيسجّل. */
export interface WhoOption {
  name: string;
  userId?: string;
}

const alias = (s: string) => s.trim().toLowerCase();

/**
 * أفراد العيلة (حتى اللي ماوافقش: بالاسم) والأسماء اللي العميل سجّل لها قبل كده (دوا، ميعاد، أو مسؤول).
 * قايمة فاضية = مفيش غير العميل، فمفيش سؤال. القاصر: فاضية (مايشوفش غيره).
 */
export async function medicineWhoOptions(sb: SupabaseClient, senderId: string): Promise<WhoOption[]> {
  const { data: me } = await sb.from("family_members").select("role").eq("user_id", senderId);
  if (((me ?? []) as Array<{ role: string | null }>).some((m) => m.role === "child")) return [];
  const members = await familyMedicineCandidates(sb, senderId);
  const out: WhoOption[] = members
    .filter((m) => m.granted || m.name !== "فرد من العيلة")
    .map((m) => (m.granted ? { name: m.name, userId: m.userId } : { name: m.name }));
  const seen = new Set(out.map((o) => alias(o.name)));
  for (const [table, column, ownerColumn] of [
    ["zad_pharmacy_items", "for_person", "user_id"],
    ["zad_appointments", "for_person", "user_id"],
    ["zad_relative_care", "person", "owner_id"],
  ]) {
    const { data } = await sb.from(table).select(column).eq(ownerColumn, senderId).limit(200);
    for (const row of (data ?? []) as unknown as Array<Record<string, string | null>>) {
      const name = String(row[column] ?? "").trim();
      // «ماما» المسجّلة وماما فرد موافق = نفس الشخص.
      if (!name || seen.has(alias(name)) || pickKinMember(name, members)) continue;
      seen.add(alias(name));
      out.push({ name });
    }
  }
  return out;
}

/** الاسم اللي اتقال بيشاور على أكتر من فرد (بنتين بدور واحد، اسمين متطابقين) ⇒ نسأل. */
export function ambiguousPerson(label: string, candidates: readonly FamilyCandidate[]): boolean {
  return resolveKin(label, candidates.map(asKin), candidates[0]?.viewerRole).kind === "ambiguous";
}

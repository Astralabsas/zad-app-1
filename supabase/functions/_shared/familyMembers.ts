// familyMembers.ts — أفراد عيلة العميل اللي ممكن الدوا يروح صيدليتهم (قرار المالك ١٣/١١/٢٠٢٦).
// مشترك بين العقل (add_pharmacy_item، zad-brain/familyMedicine.ts) والبوت (أزرار «لمين؟» تحت فاتورة الصيدلية).
// الشرط الوحيد للكتابة في صيدلية حد تاني: zad_family_share_granted(viewer = اللي بيسجّل، owner = الفرد،
// 'medicines') — نفس الدالة اللي بتفتح الرؤية، وبتتأكد إن الاتنين لسه في نفس العيلة.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { resolveKin } from "./kinship.ts";
import { type FamilyScope, loadFamilyScope } from "./familyScope.ts";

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
  memberId?: string | null;
  role: string | null;
  name: string;
  /** وافق إن اللي بيسجّل يتابع أدويته. */
  granted: boolean;
  /** الصلة المحفوظة (zad_member_relations / zad_person_relations) واللقب، ودور اللي بيسجّل في البيت (لاستنتاج «أخويا»). */
  relation?: string | null;
  label?: string | null;
  aliases?: readonly string[];
  viewerRole?: string | null;
}

const asKin = (c: FamilyCandidate) => ({
  userId: c.userId,
  name: c.name,
  relation: c.relation ?? null,
  label: c.label ?? null,
  aliases: c.aliases,
  householdRole: c.role,
});

type RelEntry = { relation: string; label: string | null };

/** الصلات اللي [ownerId] حفظها لأفراد عيلته من zad_member_relations وzad_person_relations: userId ⇒ {relation,label}. */
export async function loadRelations(
  sb: SupabaseClient,
  ownerId: string,
  familyIds?: readonly string[],
): Promise<Map<string, RelEntry>> {
  const out = new Map<string, RelEntry>();
  try {
    let families = familyIds ? [...familyIds] : [];
    if (!familyIds) {
      const { data: mine } = await sb.from("family_members").select("family_id").eq("user_id", ownerId);
      families = ((mine ?? []) as Array<{ family_id: string }>).map((m) => m.family_id).filter(Boolean);
    }
    const [mrRes, personsRes] = await Promise.all([
      sb.from("zad_member_relations").select("member_id,relation,label").eq("owner_id", ownerId),
      families.length > 0
        ? sb.from("zad_persons").select("id,display_name,linked_user_id").in("household_id", families).is("archived_at", null)
        : Promise.resolve({ data: [] }),
    ]);
    const persons = ((personsRes as { data?: unknown[] | null })?.data ?? []) as Array<{
      id: string; display_name?: string | null; linked_user_id?: string | null;
    }>;
    const viewer = persons.find((p) => p.linked_user_id === ownerId);
    if (viewer) {
      const { data: prRows } = await sb.from("zad_person_relations")
        .select("person_id,relation,label").eq("viewer_person_id", viewer.id);
      const personById = new Map(persons.map((p) => [p.id, p]));
      for (const pr of ((prRows ?? []) as Array<{ person_id: string; relation: string; label?: string | null }>)) {
        const target = personById.get(pr.person_id);
        if (!target?.linked_user_id || target.linked_user_id === ownerId) continue;
        out.set(target.linked_user_id, {
          relation: pr.relation,
          label: pr.label ?? target.display_name ?? null,
        });
      }
    }
    for (const mr of ((mrRes.data ?? []) as Array<{ member_id: string; relation: string; label: string | null }>)) {
      const prev = out.get(mr.member_id);
      out.set(mr.member_id, { relation: mr.relation, label: mr.label ?? prev?.label ?? null });
    }
  } catch { /* فشل القراية = الصلات المتاحة بس */ }
  return out;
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
export async function familyMedicineCandidates(sb: SupabaseClient, senderId: string, scopeIn?: FamilyScope): Promise<FamilyCandidate[]> {
  const { data: mine } = await sb.from("family_members").select("family_id").eq("user_id", senderId);
  const families = ((mine ?? []) as Array<{ family_id: string }>).map((m) => m.family_id);
  if (families.length === 0) return [];
  const { data: members } = await sb.from("family_members").select("id,user_id,alias").in("family_id", families)
    .neq("user_id", senderId);
  const rows = (members ?? []) as Array<{ id?: string; user_id: string; alias: string | null }>;
  if (rows.length === 0) return [];
  const ids = [...new Set(rows.map((r) => r.user_id).filter(Boolean))];
  if (ids.length === 0) return [];
  const [profilesRes, relations, mine2, hhRes, personsRes] = await Promise.all([
    sb.from("zad_customer_profile").select("user_id,household_role,preferred_name").in("user_id", ids),
    loadRelations(sb, senderId, families).catch(() => new Map<string, RelEntry>()),
    sb.from("zad_customer_profile").select("household_role").eq("user_id", senderId).maybeSingle(),
    sb.from("zad_household_members").select("id,display_name,relation,linked_user_id,family_member_id,person_id")
      .eq("user_id", senderId).is("archived_at", null),
    sb.from("zad_persons").select("id,display_name,linked_user_id").in("household_id", families).is("archived_at", null),
  ]);
  const profiles = (profilesRes as { data?: unknown[] | null })?.data;
  const viewerRole = ((mine2.data as { household_role?: string | null } | null)?.household_role) ?? null;
  const profileOf = new Map(((profiles ?? []) as Array<{ user_id: string; household_role: string | null; preferred_name: string | null }>)
    .map((p) => [p.user_id, p]));
  const persons = ((personsRes as { data?: unknown[] | null })?.data ?? []) as Array<{
    id: string; display_name?: string | null; linked_user_id?: string | null;
  }>;
  const personUserById = new Map(persons.filter((p) => p.linked_user_id).map((p) => [p.id, p.linked_user_id as string]));
  const personByUserId = new Map(persons.filter((p) => p.linked_user_id).map((p) => [p.linked_user_id as string, p]));
  const memberUserById = new Map(rows.filter((r) => r.id).map((r) => [r.id as string, r.user_id]));
  const householdByUser = new Map<string, Array<{ display_name?: string | null; relation?: string | null }>>();
  for (const h of ((hhRes as { data?: unknown[] | null })?.data ?? []) as Array<{
    display_name?: string | null; relation?: string | null;
    linked_user_id?: string | null; family_member_id?: string | null; person_id?: string | null;
  }>) {
    const uid = h.linked_user_id ??
      (h.family_member_id ? memberUserById.get(h.family_member_id) : undefined) ??
      (h.person_id ? personUserById.get(h.person_id) : undefined);
    if (!uid || uid === senderId) continue;
    const list = householdByUser.get(uid) ?? [];
    list.push(h);
    householdByUser.set(uid, list);
  }
  // الموافقة من بوابة القراية الواحدة (مرة واحدة للطلب)؛ فرد برا عيلة البيت الأساسية = غير موافق (fail closed).
  const scope = scopeIn ?? await loadFamilyScope(sb, senderId);
  const out: FamilyCandidate[] = [];
  for (const id of ids) {
    const granted = scope.grants(id, "medicines");
    const p = profileOf.get(id);
    const memberRow = rows.find((r) => r.user_id === id);
    const alias = memberRow?.alias ?? "";
    const person = personByUserId.get(id);
    const hhList = householdByUser.get(id) ?? [];
    const rel = relations.get(id);
    const hhRel = hhList.find((h) => h.relation)?.relation ?? null;
    const hhName = hhList.map((h) => (h.display_name ?? "").trim()).find(Boolean) ?? "";
    const primaryName = (p?.preferred_name ?? "").trim() || (person?.display_name ?? "").trim() || hhName || alias.trim() || "فرد من العيلة";
    const aliases = [...new Set(
      [p?.preferred_name, person?.display_name, ...hhList.map((h) => h.display_name), alias, rel?.label]
        .map((x) => (x ?? "").trim())
        .filter((x) => x && x !== "فرد من العيلة" && x !== primaryName),
    )];
    out.push({
      userId: id,
      memberId: memberRow?.id ?? null,
      role: p?.household_role ?? null,
      name: primaryName,
      granted,
      relation: rel?.relation ?? hhRel ?? null,
      label: rel?.label ?? null,
      ...(aliases.length ? { aliases } : {}),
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
export async function medicineWhoOptions(sb: SupabaseClient, senderId: string, scope?: FamilyScope): Promise<WhoOption[]> {
  const { data: me } = await sb.from("family_members").select("role").eq("user_id", senderId);
  if (((me ?? []) as Array<{ role: string | null }>).some((m) => m.role === "child")) return [];
  const members = await familyMedicineCandidates(sb, senderId, scope);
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

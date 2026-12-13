// execKinship.ts — set_family_relation: العميل بيقول «أحمد أخويا» ⇒ نحفظ الصلة بالنسبة له هو (zad_member_relations).
// الكتابة بسطر واحد خاص بصاحبه (RLS على الجدول؛ هنا service_role فبنتأكد بنفسنا إن الفرد في نفس عيلته).
// مش بتعدّي من commitIntent: ده مش صف مخزن/فلوس، ومفيش حدث في الدفتر لها.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { normalizeAr } from "../_shared/amazonNeeds.ts";
import { type Relation, RELATIONS, resolveKin } from "../_shared/kinship.ts";

export async function execSetFamilyRelation(sb: SupabaseClient, userId: string, input: any): Promise<string> {
  const member = typeof input?.member === "string" ? input.member.trim() : "";
  const relation = typeof input?.relation === "string" ? input.relation.trim() : "";
  const label = typeof input?.label === "string" && input.label.trim() ? input.label.trim().slice(0, 40) : null;
  if (!member) return "مرفوض: member ناقص.";
  if (!(RELATIONS as readonly string[]).includes(relation)) return "مرفوض: relation مش من القايمة.";

  const { data } = await sb.rpc("zad_family_partners", { p_user: userId });
  const partners = ((data ?? []) as Array<{ user_id: string; alias: string | null }>);
  if (partners.length === 0) return "not_found: العميل مش في عيلة على زاد، أو مفيش فرد تاني فيها.";
  const ids = partners.map((p) => p.user_id);
  const { data: profiles } = await sb.from("zad_customer_profile").select("user_id,preferred_name").in("user_id", ids);
  const pref = new Map(((profiles ?? []) as Array<{ user_id: string; preferred_name: string | null }>).map((p) => [p.user_id, p.preferred_name]));
  const names = partners.map((p) => ({ userId: p.user_id, name: (p.alias ?? "").trim() || (pref.get(p.user_id) ?? "").trim() }));
  // الاسم بس (alias أو الاسم المفضّل): الصلة ما بتتحل هنا، دي اللي بنحفظها.
  const h = normalizeAr(member);
  const hits = [
    ...names.filter((n) => normalizeAr(n.name) === h),
    ...partners.filter((p) => normalizeAr(pref.get(p.user_id) ?? "") === h && normalizeAr(p.alias ?? "") !== h)
      .map((p) => ({ userId: p.user_id, name: pref.get(p.user_id) ?? "" })),
  ];
  const unique = [...new Map(hits.map((x) => [x.userId, x])).values()];
  if (unique.length === 0) {
    // «ماما» (دور) كاسم: بنسمح بس لو resolveKin لقى واحد بالدور.
    const k = resolveKin(member, names.map((n) => ({ ...n, householdRole: null })));
    if (k.kind !== "ok") return "not_found: ماعرفتش الفرد ده في عيلة العميل — اسأله يقصد مين.";
    unique.push(k.candidate);
  }
  if (unique.length > 1) return "ambiguous: أكتر من فرد بنفس الاسم — اسأل العميل يقصد مين.";
  const target = unique[0];
  if (target.userId === userId) return "مرفوض: ده العميل نفسه.";
  const { error } = await sb.from("zad_member_relations").upsert({
    owner_id: userId, member_id: target.userId, relation: relation as Relation, label, source: "user", updated_at: new Date().toISOString(),
  }, { onConflict: "owner_id,member_id" });
  if (error) return `مقدرتش أحفظ الصلة: ${error.message}`;
  return `saved: ${target.name || member} = ${relation}${label ? ` («${label}»)` : ""}`;
}

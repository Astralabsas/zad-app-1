// بوابة القراية الواحدة للعيلة (M2.1): «إيه اللي viewer يقدر يقراه عن subject». كل قارئ على مستوى العيلة بيعدّي من هنا
// بدل ما يعيد شروط الخصوصية بنفسه. القرار نفسه في _shared/or/visibilityMatrix.ts (canSee)، وده بس بيحمّل الداتا مرة واحدة.
// فشل أي قراية = أضيق (fail closed): الأعضاء مايتعرفوش ⇒ viewer يشوف نفسه بس، والقاصر مش مضمون ⇒ degraded.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type Consent, canSee, type Domain, type Person } from "./or/visibilityMatrix.ts";

export interface ScopeMember extends Person {
  alias: string;
  /** موافقات صاحبه لـviewer (zad_family_shares granted + share_rest_times للجدول). */
  consent: Consent;
}

export interface FamilyScope {
  viewerId: string;
  familyId: string | null;
  members: ScopeMember[];
  /** قراية الأطفال فشلت: مانعرفش مين القاصر، فكل حاجة مقفولة غير نفسك. */
  degraded: boolean;
  can(subjectId: string, domain: Domain, extra?: { medicinePrivate?: boolean }): boolean;
  /** موافقة صريحة من صاحب البيانات (مش بس «مفيش منع»): شرط الكتابة في حساب حد تاني. */
  grants(subjectId: string, domain: Domain): boolean;
}

type Row = Record<string, unknown>;
const rows = (r: { data?: unknown; error?: unknown } | null | undefined): Row[] => (r && !r.error && Array.isArray(r.data) ? r.data as Row[] : []);

export async function loadFamilyScope(sb: SupabaseClient, viewerId: string, familyId?: string | null): Promise<FamilyScope> {
  let fam = familyId ?? null;
  if (!fam) {
    const mine = rows(await sb.from("family_members").select("family_id,is_home").eq("user_id", viewerId));
    fam = String((mine.find((m) => m.is_home === true) ?? mine[0])?.family_id ?? "") || null;
  }
  const memberRes = fam ? await sb.from("family_members").select("user_id,role,alias,family_id,child_mode").eq("family_id", fam).limit(30) : null;
  const memberRows = rows(memberRes);
  const ids = [...new Set([viewerId, ...memberRows.map((m) => String(m.user_id ?? "")).filter(Boolean)])];
  const [childRes, shareRes, restRes] = await Promise.all([
    sb.from("zad_household_members").select("linked_user_id").eq("kind", "child").is("archived_at", null).in("linked_user_id", ids),
    sb.from("zad_family_shares").select("owner_id,scope").eq("viewer_id", viewerId).eq("status", "granted"),
    sb.from("zad_users").select("id").eq("share_rest_times", true).in("id", ids),
  ]);
  const degraded = !!memberRes?.error || !!(childRes as { error?: unknown }).error;
  const minors = new Set(rows(childRes).map((r) => String(r.linked_user_id ?? "")));
  return makeFamilyScope({ viewerId, familyId: fam, memberRows, minorIds: minors, shareRows: rows(shareRes), restIds: rows(restRes).map((r) => String(r.id)), degraded });
}

export interface ScopeInput {
  viewerId: string;
  familyId: string | null;
  memberRows: Row[];
  minorIds: ReadonlySet<string>;
  /** zad_family_shares الـgranted اللي viewer هو المستفيد منها (owner_id,scope). */
  shareRows: Row[];
  restIds: string[];
  degraded: boolean;
}

/** البناء النقي (من غير I/O): نفس القرار للقارئ اللي بيحمّل بنفسه (الكرون) والقارئ اللي بيحمّل بـloadFamilyScope. */
export function makeFamilyScope(i: ScopeInput): FamilyScope {
  const { viewerId, familyId: fam, degraded } = i;
  const consent = new Map<string, Record<string, boolean>>();
  const grant = (owner: string, scope: string) => consent.set(owner, { ...consent.get(owner), [scope]: true });
  for (const r of i.shareRows) grant(String(r.owner_id), String(r.scope));
  for (const id of i.restIds) grant(id, "schedule");

  const members: ScopeMember[] = i.memberRows.filter((m) => m.user_id).map((m) => {
    const id = String(m.user_id);
    return {
      id, alias: String(m.alias ?? "").trim() || "فرد في العيلة", familyId: String(m.family_id ?? fam),
      // Same rule as SQL zad_is_minor_user: Child Mode, or a child of the home.
      minor: m.child_mode === true || m.role === "child" || i.minorIds.has(id), guardian: m.role === "admin", consent: consent.get(id) ?? {},
    };
  });
  const byId = new Map(members.map((m) => [m.id, m]));
  const me = byId.get(viewerId) ?? { id: viewerId, minor: false, guardian: false, familyId: fam };
  const can: FamilyScope["can"] = (subjectId, domain, extra) => {
    if (subjectId === viewerId) return canSee(me, { ...me, medicinePrivate: extra?.medicinePrivate }, domain, {});
    const s = byId.get(subjectId);
    if (!s || degraded) return false;
    return canSee(me, { ...s, medicinePrivate: extra?.medicinePrivate }, domain, s.consent);
  };
  return {
    viewerId, familyId: fam, members, degraded, can,
    grants: (subjectId, domain) => byId.get(subjectId)?.consent[domain] === true && can(subjectId, domain),
  };
}

/** الملاحظات المتشاركة من العيلة اللي viewer مسموح له يقراها، بإسم صاحبها (alias) مصدراً. */
export async function sharedFacts<T extends { user_id?: string | null }>(
  sb: SupabaseClient, scope: FamilyScope, limit = 20,
): Promise<Array<Omit<T, "user_id"> & { shared_by: string }>> {
  if (!scope.familyId) return [];
  const { data, error } = await sb.from("zad_memory").select("id,user_id,scope,note,confidence,evidence_count,last_seen,valid_until")
    .eq("family_id", scope.familyId).neq("user_id", scope.viewerId)
    .is("superseded_by", null).or(`valid_until.is.null,valid_until.gt.${new Date().toISOString()}`).limit(limit);
  if (error) return [];
  const alias = new Map(scope.members.map((m) => [m.id, m.alias]));
  return ((data ?? []) as T[])
    .filter((r) => typeof r.user_id === "string" && scope.can(r.user_id, "memory"))
    .map(({ user_id, ...rest }) => ({ ...rest, shared_by: alias.get(user_id as string) as string }));
}

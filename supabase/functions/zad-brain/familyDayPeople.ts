// The people a home knows who have no account on Zad: the household list, and the close kin the customer names. They join the
// day's members so the same solver counts them. Their ids are not uuids, so they never reach a database filter, and nothing
// is ever sent to them: the caller is told what to tell them.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { MeshMember } from "../_shared/familyAgentMesh.ts";
import { kinRelation, type Relation, RELATIONS, resolveKin } from "../_shared/kinship.ts";
import { normalizeAr } from "../_shared/amazonNeeds.ts";
import type { Home } from "./familyDayNeeds.ts";

export const isVirtual = (userId: string) => userId.startsWith("person:");

/** How Zad says each close kin back to the customer. */
const CLOSE_KIN: Partial<Record<Relation, string>> = {
  wife: "مراتك", husband: "جوزك", son: "ابنك", daughter: "بنتك", mother: "والدتك", father: "والدك",
};

type Row = {
  display_name: string; kind: string; relation: string | null; birth_year: number | null; linked_user_id: string | null;
  family_member_id: string | null; archived_at: string | null;
};

const name = (s: unknown) => normalizeAr(String(s ?? ""));
const relationOf = (word: string) => kinRelation(word) ?? (RELATIONS.includes(word as Relation) ? word as Relation : null);

/** [home] with the household list and the named close kin beside its members. null home: the caller is the only account. */
export async function withPeople(sb: SupabaseClient, userId: string, home: Home | null, named: ReadonlyArray<string | null>): Promise<Home> {
  const sender: MeshMember = home?.sender ??
    { userId, memberId: "", alias: null, role: null, chatId: null, familyId: "", childMode: false };
  const { data } = await sb.from("zad_household_members").select("display_name,kind,relation,birth_year,linked_user_id,family_member_id,archived_at")
    .eq("user_id", userId).limit(60);
  const rows = ((data ?? []) as Row[]).filter((r) => !r.archived_at);
  // A linked row tells what a member with an account is to the caller.
  const members: MeshMember[] = (home?.members ?? [sender]).map((m) => {
    const rel = m.userId !== userId && rows.find((r) => r.linked_user_id === m.userId)?.relation;
    if (!rel) return m;
    return rel === "spouse" ? { ...m, householdRole: m.householdRole ?? "spouse" } : { ...m, relation: m.relation ?? rel };
  });
  const known = () =>
    members.filter((m) => m.userId !== userId).map((m) => ({ ...m, name: m.alias ?? "", householdRole: m.householdRole ?? m.role }));
  const has = (word: string) =>
    members.some((m) => name(m.alias) === name(word)) || resolveKin(word, known(), sender.householdRole ?? sender.role).kind !== "none";
  const add = (alias: string, child: boolean, more: Partial<MeshMember>) => {
    const id = `person:${name(alias)}`;
    members.push({
      userId: id, memberId: id, alias, role: child ? "child" : "member", chatId: null, familyId: sender.familyId, childMode: child, ...more,
    });
  };
  const year = new Date().getUTCFullYear();
  for (const r of rows) {
    if (r.linked_user_id || r.kind === "self" || has(r.display_name)) continue;
    if (members.some((m) => m.memberId === r.family_member_id)) continue;
    add(r.display_name, r.kind === "child" || (r.birth_year !== null && year - r.birth_year < 18), {
      memberKind: r.kind === "elder" ? "elder" : null, birthYear: r.birth_year,
      ...(r.relation === "spouse" ? { householdRole: "spouse" } : { relation: r.relation }),
    });
  }
  for (const word of named) {
    const rel = word ? relationOf(word.trim()) : null, alias = rel && CLOSE_KIN[rel];
    if (!alias || has(word!) || members.some((m) => m.userId !== userId && m.alias === alias)) continue;
    const child = rel === "son" || rel === "daughter";
    // A child account with no known relation may be this very son or daughter: don't make a second one of them.
    if (child && members.some((m) => !isVirtual(m.userId) && m.userId !== userId && m.childMode === true && !m.relation)) continue;
    // No age is known for a son or a daughter, so they are a child: never sent out. A parent goes only when nobody else can.
    add(alias, child, { relation: rel, memberKind: rel === "mother" || rel === "father" ? "elder" : null });
  }
  return { sender, members };
}

// kinMention.ts — «لماما موني» / «أخويا أحمد»: صلة مكتوبة جنب اسم فرد من العيلة لسه مالوش صلة.
// الإمساك بقواعد ثابتة، والحفظ من نفس execSetFamilyRelation، من غير نداء موديل.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { normalizeAr } from "../_shared/amazonNeeds.ts";
import { familyMedicineCandidates } from "../_shared/familyMembers.ts";
import { KIN_WORDS, type Relation } from "../_shared/kinship.ts";
import { execSetFamilyRelation } from "./execKinship.ts";

export interface KinMember {
  userId: string;
  name: string;
  aliases?: readonly string[];
  relation?: string | null;
}

const words = (s: string) => normalizeAr(s).replace(/ـ/g, "").split(/[^\p{L}\p{N}]+/u).filter(Boolean);
/** «لماما» ⇒ «ماما»، «للوالده» ⇒ «الوالده». */
const withoutLam = (w: string) => w.startsWith("لل") ? "ا" + w.slice(1) : w.startsWith("ل") ? w.slice(1) : w;
const kinOf = (w: string | undefined): Relation | null =>
  w ? KIN_WORDS.get(w) ?? KIN_WORDS.get(withoutLam(w)) ?? null : null;
/** صلات مابيشيلهاش غير واحد. */
const ONLY_ONE = new Set<string>(["mother", "father", "husband"]);

export type KinMention =
  | { kind: "save"; member: KinMember; relation: Relation }
  | { kind: "confirm"; member: KinMember; word: string }
  | null;

export function kinMention(message: string, members: readonly KinMember[]): KinMention {
  const t = words(message);
  const open = members.filter((m) => !m.relation);
  const taken = (r: Relation) => ONLY_ONE.has(r) && members.some((m) => m.relation === r);
  const hits: Array<{ member: KinMember; relation: Relation }> = [];
  for (const member of open) {
    for (const name of [member.name, ...(member.aliases ?? [])]) {
      const n = words(name);
      if (n.length === 0 || kinOf(n[0])) continue;
      for (let i = 0; i + n.length <= t.length; i++) {
        if (!n.every((w, k) => t[i + k] === w || (k === 0 && withoutLam(t[i]) === w))) continue;
        // الصلة قبل الاسم؛ وبعده بس لو هي آخر الرسالة («قول لموني ماما جاية» مش صلة).
        const end = i + n.length;
        const relation = kinOf(t[i - 1]) ?? (end === t.length - 1 ? kinOf(t[end]) : null);
        if (relation && !taken(relation)) hits.push({ member, relation });
      }
    }
  }
  if (hits.length) {
    const same = hits.every((h) => h.member.userId === hits[0].member.userId && h.relation === hits[0].relation);
    return same ? { kind: "save", ...hits[0] } : null;
  }
  if (open.length !== 1) return null;
  const word = t.find((w) => {
    const r = kinOf(w);
    return r !== null && !members.some((m) => m.relation === r);
  });
  return word ? { kind: "confirm", member: open[0], word: KIN_WORDS.has(word) ? word : withoutLam(word) } : null;
}

const ASKED_WHO = /مين (ليك|ليكي|بالنسبالك|بالنسبه لك)/;

/** أدوات اللفة وسطر البرومبت. [mayWrite] = false (هزار، رسالة لحد، تأكيد مطلوب) ⇒ مفيش حفظ. */
export async function familyKinTurn(
  sb: SupabaseClient,
  userId: string,
  turn: { message: string; asked: string; mayWrite: boolean },
): Promise<{ tools: string[]; block: string }> {
  const answering = ASKED_WHO.test(normalizeAr(turn.asked));
  const none = { tools: [] as string[], block: "" };
  if (!answering && !words(turn.message).some((w) => kinOf(w))) return none;
  const members = await familyMedicineCandidates(sb, userId);
  if (!members.some((m) => !m.relation)) return none;
  const tools = ["set_family_relation"];
  const found = kinMention(turn.message, members);
  if (found?.kind === "save" && turn.mayWrite) {
    const result = await execSetFamilyRelation(sb, userId, { member: found.member.name, relation: found.relation });
    if (result.startsWith("saved:")) {
      return { tools, block: `\n=== صلة اتسجلت من الرسالة دي ===\n${result} — ماتنادِش set_family_relation ليها تاني، وقول للعميل في نص جملة إنك حفظتها (مثلاً «وحفظت إن موني مامتك»).\n` };
    }
  }
  if (found?.kind === "confirm") {
    return {
      tools,
      block: `\n=== صلة محتاجة تأكيد ===\n«${found.word}» ممكن تكون ${found.member.name} (صلته مش متسجلة). اسأله يأكد، وماتنادِش set_family_relation قبل ما يأكد.\n`,
    };
  }
  return { tools, block: "" };
}

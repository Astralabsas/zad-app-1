// kinship.ts — «ماما» / «أخويا» بالنسبة للمتكلم (طلب المالك ١٣/١٢). منطق خالص، مفيش I/O.
// الترتيب: الاسم أولاً، وبعده الصلة اللي العميل حفظها صراحةً (zad_member_relations)، وبعده الاستنتاج من
// household_role. أكتر من واحد ⇒ ambiguous، ومفيش تخمين أبداً.

import { normalizeAr } from "./amazonNeeds.ts";

export type Relation =
  | "mother" | "father" | "brother" | "sister" | "son" | "daughter" | "wife" | "husband"
  | "grandmother" | "grandfather" | "grandson" | "granddaughter" | "uncle" | "aunt" | "cousin" | "other";

export const RELATIONS: readonly Relation[] = [
  "mother", "father", "brother", "sister", "son", "daughter", "wife", "husband",
  "grandmother", "grandfather", "grandson", "granddaughter", "uncle", "aunt", "cousin", "other",
];

const WORDS: Record<Relation, readonly string[]> = {
  mother: ["ماما", "امي", "أمي", "الوالدة", "يمه", "والدتي", "مامتي", "الأم", "الام"],
  father: ["بابا", "ابويا", "أبويا", "أبوي", "ابوي", "الوالد", "يبه", "والدي", "الأب", "الاب"],
  brother: ["اخويا", "أخويا", "أخوي", "اخوي"],
  sister: ["اختي", "أختي"],
  son: ["ابني", "ولدي"],
  daughter: ["بنتي"],
  wife: ["مراتي", "زوجتي", "حرمتي"],
  husband: ["جوزي", "زوجي"],
  grandmother: ["تيتا", "جدتي", "ستي"],
  grandfather: ["جدو", "جدي"],
  grandson: [],
  granddaughter: [],
  uncle: ["خالي", "عمي"],
  aunt: ["خالتي", "عمتي"],
  cousin: [],
  other: [],
};

/** كلمة القرابة (مصري + خليجي) ⇒ الصلة، بعد normalizeAr. */
export const KIN_WORDS: ReadonlyMap<string, Relation> = new Map(
  (Object.entries(WORDS) as Array<[Relation, readonly string[]]>)
    .flatMap(([rel, ws]) => ws.map((w) => [normalizeAr(w), rel] as const)),
);

export function kinRelation(word: string | null | undefined): Relation | null {
  return KIN_WORDS.get(normalizeAr(word ?? "")) ?? null;
}

const SPEAKER_KNOWN = new Set(["son", "daughter", "father", "mother", "husband", "wife"]);
const ABSOLUTE = new Set<string>(["mother", "father", "wife", "husband", "grandmother", "grandfather"]);

/**
 * صلة [memberRole] (household_role بتاعه) بالنسبة للمتكلم اللي دوره [speakerRole]. null لو مش متأكد.
 * متكلم دوره مجهول ⇒ الدور المطلق للأم/الأب/الزوجة/الزوج والجدود (زي ما كان قبل كده). متكلم معروف ⇒ بس اللي بيتستنتج.
 */
export function inferRelation(speakerRole: string | null | undefined, memberRole: string | null | undefined): Relation | null {
  const s = (speakerRole ?? "").toLowerCase();
  const m = (memberRole ?? "").toLowerCase();
  if (!m) return null;
  if (!SPEAKER_KNOWN.has(s)) return ABSOLUTE.has(m) ? (m as Relation) : null;
  const kid = s === "son" || s === "daughter";
  const parent = s === "father" || s === "mother";
  if (kid) {
    if (m === "mother" || m === "father") return m;
    if (m === "son") return "brother";
    if (m === "daughter") return "sister";
    if (m === "grandmother" || m === "grandfather") return m;
    return null;
  }
  if (parent) {
    if (m === "son" || m === "daughter") return m;
    if (s === "father" && m === "mother") return "wife";
    if (s === "mother" && m === "father") return "husband";
    return null;
  }
  if (s === "husband" && m === "wife") return "wife";
  if (s === "wife" && m === "husband") return "husband";
  return null;
}

export interface KinCandidate {
  userId: string;
  name: string;
  /** الصلة اللي المتكلم حفظها لهذا الفرد (zad_member_relations). */
  relation?: string | null;
  /** اللقب اللي بينادي بيه («أبو يوسف»). */
  label?: string | null;
  /** أسماء بديلة للفرد (من zad_household_members / zad_persons / family_members). */
  aliases?: readonly string[];
  householdRole?: string | null;
}

export type KinResolution<T extends KinCandidate = KinCandidate> =
  | { kind: "ok"; candidate: T }
  | { kind: "none" }
  | { kind: "ambiguous"; candidates: T[] };

function pick<T extends KinCandidate>(hits: T[]): KinResolution<T> | null {
  if (hits.length === 1) return { kind: "ok", candidate: hits[0] };
  if (hits.length > 1) return { kind: "ambiguous", candidates: hits };
  return null;
}

/** [hint] = اسم أو لقب أو كلمة قرابة. الاسم يغلب الصلة، والمحفوظ يغلب المستنتج، ولا تخمين. */
export function resolveKin<T extends KinCandidate>(
  hint: string | null | undefined, candidates: readonly T[], speakerRole?: string | null,
): KinResolution<T> {
  const h = normalizeAr(hint ?? "");
  if (h === "") return { kind: "none" };
  const named = pick(candidates.filter((c) =>
    normalizeAr(c.name ?? "") === h ||
    (c.label ? normalizeAr(c.label) === h : false) ||
    (c.aliases ?? []).some((a) => normalizeAr(a) === h)
  ));
  if (named) return named;
  const rel = kinRelation(h) ?? (RELATIONS.includes(h as Relation) ? (h as Relation) : null);
  if (!rel) return { kind: "none" };
  const saved = pick(candidates.filter((c) => c.relation === rel));
  if (saved) return saved;
  // اللي ليه صلة محفوظة تانية مش بيتستنتج (المتكلم قال إنه مش كده).
  const inferred = pick(candidates.filter((c) => !c.relation && inferRelation(speakerRole, c.householdRole) === rel));
  if (inferred) return inferred;
  // «مراتي»/«جوزي»: الفرد اللي دخل العيلة كـspouse (family_members.member_kind) من غير ما نعرف نوعه.
  if (rel === "wife" || rel === "husband") {
    const spouse = pick(candidates.filter((c) => !c.relation && c.householdRole === "spouse"));
    if (spouse) return spouse;
  }
  return { kind: "none" };
}

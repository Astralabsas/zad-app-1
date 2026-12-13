// 3.5 حارس الكلام عن الناس — زاد مايقولش «ولادك» أو «مراتك» لحد مالوش دول في السجل.
// سطر حقيقة واحد من اللي متحمّل أصلاً (كارت العميل + أفراد العيلة + أفراد البيت)، وقاعدة واحدة في البرومبت.
// الغياب مش دليل: السطر بيقول «مسجّل»، والقاعدة بتقول اسأل لو مش عارف.

export interface HouseholdPeople {
  kidsCount?: number | null;
  householdSize?: number | null;
  /** household_role في كارت العميل (mother/father/wife/husband…). */
  householdRole?: string | null;
  /** أدوار أفراد العيلة (family_members.role) — الفرد نفسه من ضمنهم. */
  familyRoles?: readonly string[];
  /** zad_household_members.kind (child/adult/elder/self) غير المؤرشفين. */
  memberKinds?: readonly string[];
}

export interface HouseholdFact { kids: boolean; spouse: boolean; line: string }

const SPOUSE_ROLES = new Set(["wife", "husband", "spouse"]);

export function householdFact(p: HouseholdPeople): HouseholdFact {
  const roles = (p.familyRoles ?? []).map((r) => r.toLowerCase());
  const kinds = p.memberKinds ?? [];
  const kids = (p.kidsCount ?? 0) > 0 || roles.includes("child") || kinds.includes("child");
  const adults = kinds.filter((k) => k === "adult").length;
  const spouse = SPOUSE_ROLES.has((p.householdRole ?? "").toLowerCase()) || roles.some((r) => SPOUSE_ROLES.has(r));
  const others = roles.filter((r) => r !== "child").length > 1 || adults > 0 || (p.householdSize ?? 1) > 1;
  const parts = [
    others || kids || spouse ? "البيت: فيه أكتر من فرد" : "البيت: فرد واحد",
    kids ? "فيه أطفال مسجّلين" : "مفيش أطفال مسجّلين",
    spouse ? "فيه زوج/زوجة مسجّل" : "مفيش زوج/زوجة مسجّل",
  ];
  return { kids, spouse, line: parts.join("، ") };
}

/** سطر البرومبت. */
export function householdFactRule(f: HouseholdFact | null | undefined): string {
  if (!f) return "";
  return `${f.line}. ماتفترضش أفراد مش في السجل: ماتقولش «ولادك/عيالك» ` +
    `${f.kids ? "" : "(مفيش) "}ولا «مراتك/جوزك» ${f.spouse ? "" : "(مفيش) "}إلا لو العميل نفسه قالها؛ ولو مش عارف اسأل.`;
}

const KIDS = /(?:^|[\s«"(،])(?:ال)?(?:عيال|أولاد|اولاد|ولاد)(?:ك|نا|ه|ها)?(?![ء-ي])|ولادك|عيالك|أولادك|اولادك/;
const SPOUSE = /مراتك|زوجتك|جوزك|زوجك/;

/** النص بيفترض ناس مش في البيت؟ (حارس للتستات وللنصوص الجاهزة.) */
export function assumesAbsentPeople(text: string, f: Pick<HouseholdFact, "kids" | "spouse">): boolean {
  return (!f.kids && KIDS.test(text)) || (!f.spouse && SPOUSE.test(text));
}

// v2 ١.٢ — «ابني يوسف عنده ٧ سنين» ⇒ كارت تأكيد، وبعد «أيوه» الباب (household.person_added، 20261231890000).
// الثلاثة (الاسم، الصلة، العمر أو سنة الميلاد) من كلام العميل؛ الناقص بيتسأل عليه، مابيتخمّنش.

export const HOUSEHOLD_RELATIONS: Readonly<Record<string, string>> = {
  spouse: "زوج/زوجة", son: "ابن", daughter: "بنت", father: "أب", mother: "أم",
  brother: "أخ", sister: "أخت", grandfather: "جد", grandmother: "جدة", other: "قريب",
};

const given = (v: unknown) => v !== undefined && v !== null && v !== "";

/** سبب الرفض، أو null لو المدخل كامل. */
export function householdPersonProblem(input: Record<string, unknown>, thisYear = new Date().getUTCFullYear()): string | null {
  const name = typeof input.name === "string" ? input.name.trim() : "";
  if (name.length < 1 || name.length > 40) return "name مطلوب (لحد ٤٠ حرف) زي ما العميل قاله — لو ماقالوش اسأله";
  if (!Object.hasOwn(HOUSEHOLD_RELATIONS, String(input.relation))) return "relation مطلوبة من القايمة — لو الصلة مش واضحة اسأله";
  const age = Number(input.age);
  const year = Number(input.birth_year);
  if (given(input.birth_year)) {
    return Number.isInteger(year) && year >= thisYear - 120 && year <= thisYear ? null : "birth_year مش سنة ميلاد معقولة";
  }
  if (!given(input.age)) return "العمر أو سنة الميلاد مطلوبين — اسأل العميل، ماتخمّنش";
  return Number.isInteger(age) && age >= 0 && age <= 120 ? null : "age من ٠ لـ١٢٠";
}

/** نص كارت التأكيد: كل اللي هيتكتب باين قبل ما العميل يوافق. */
export function householdPersonSummary(input: Record<string, unknown>): string {
  const relation = HOUSEHOLD_RELATIONS[String(input.relation)] ?? "قريب";
  const when = given(input.birth_year) ? `مواليد ${input.birth_year}` : `العمر ${input.age}`;
  return `أضيف لأفراد البيت: ${String(input.name ?? "").trim()} — ${relation}، ${when}`;
}

export function householdPersonPayload(input: Record<string, unknown>): Record<string, unknown> {
  return {
    name: String(input.name).trim(), relation: input.relation,
    ...(given(input.birth_year) ? { birth_year: Number(input.birth_year) } : { age: Number(input.age) }),
  };
}

// حساسية الأكل اللي العميل علّمها في «حالتي الصحية» ⇒ علامة على قايمة الشرا **عنده هو بس** (قرار المالك ٨/١٢).
// القارئ التاني الوحيد المسموح له بالجدول ده (glucose_privacy_test.ts). حساب من غير موديل، ومابيتكتبش في لوج
// ولا برومبت ولا بيتبعت لحد تاني. الطلب لازم بتوكن العميل نفسه: مفتاح السيرفر (تليجرام، الكرون، العقل) مايقراهوش.

/** أكواد الشاشة (health_context_screen.dart) ⇒ أسماء المكوّنات في مطابقة decideRestock.ts. */
export const HEALTH_CODE_LABEL: Record<string, string> = {
  milk: "ألبان", eggs: "بيض", peanuts: "فول سوداني", nuts: "مكسرات", wheat: "قمح وجلوتين",
  fish: "سمك", shellfish: "قشريات", sesame: "سمسم", soy: "صويا",
};

// deno-lint-ignore no-explicit-any
type Db = any;

/** فشل القراية بيرمي: «مفيش حساسية» غلط كانت هتمسح علامة قديمة من على التليفون. */
export async function loadOwnShoppingAllergens(db: Db, opts: { userId: string; ownRequest: boolean }): Promise<string[]> {
  if (!opts.ownRequest || !opts.userId) return [];
  const { data, error } = await db.from("zad_health_context").select("note")
    .eq("user_id", opts.userId).eq("condition", "allergy");
  if (error) throw new Error("allergy read failed");
  const picked = ((data ?? []) as Array<{ note: string | null }>).flatMap((r) => String(r.note ?? "").split(","));
  return [...new Set(picked.map((c) => HEALTH_CODE_LABEL[c.trim()]).filter((l): l is string => !!l))];
}

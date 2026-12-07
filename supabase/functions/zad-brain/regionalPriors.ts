// E33-3 (7.3): البذرة الثقافية للبداية الباردة. بتقل مع الداتا (وزنها n0 / (n0 + ملاحظات البيت))، ولما سلوك
// البيت يبقى هو الأغلب (الوزن أقل من النص) مابتتقالش خالص. البيانات من zad_regional_priors بس: مفيش صف هنا.

/** عدد ملاحظات البيت اللي عنده البذرة والسلوك الفعلي متساويين. */
export const PRIOR_N0 = 10;

export function priorWeight(observations: number): number {
  return PRIOR_N0 / (PRIOR_N0 + Math.max(0, observations));
}

export interface PriorRow {
  kind: string | null;
  key: string | null;
  data?: { when?: string[] } | null;
}

const WHEN_AR: Record<string, string> = { friday: "الجمعة", winter: "الشتا" };

/** سطرين بالكتير، أو "". */
export function regionalPriorsBlock(rows: readonly PriorRow[], observations: number): string {
  if (priorWeight(observations) < 0.5) return "";
  const names = (kind: string) =>
    rows.filter((r) => r.kind === kind && r.key).map((r) => {
      const when = (r.data?.when ?? []).map((w) => WHEN_AR[w]).filter(Boolean);
      return when.length ? `${r.key} (${when.join(" و")})` : String(r.key);
    }).slice(0, 6);
  const lines = [["سلع شائعة", names("staple")], ["أكلات شائعة", names("meal")]]
    .filter(([, list]) => list.length)
    .map(([label, list]) => `- ${label}: ${(list as string[]).join("، ")}`);
  if (!lines.length) return "";
  return "\n=== عادات شائعة في بلده (لسه مفيش داتا كفاية عن بيته) ===\n" +
    "دي مش معلومة عن البيت ده. اقترح منها بس لو محتاج اقتراح ومفيش حاجة من بياناته، وماتقولش إنها عادته ولا تسأل عنها من نفسك.\n" +
    lines.join("\n") + "\n=== نهاية القسم ===\n";
}

/** اللي بيتلزق على برومبت Groq الاحتياطي: فحص الشرا وبذرة البلد، زي البرومبت الأساسي. */
export function groqTail(parts: Readonly<Record<string, string>>): string {
  return (parts.purchase ?? "") + (parts.regional_priors ?? "");
}

// deno-lint-ignore no-explicit-any
type Sb = { from(table: string): any };

/** أي قراية تفشل = من غير بذرة. [household] = حسابات البيت (ملاحظاتهم كلها بتتعد). */
export async function loadRegionalPriorsBlock(
  sb: Sb,
  household: readonly string[],
  country: string | null | undefined,
): Promise<string> {
  const code = String(country ?? "").toUpperCase();
  if (!/^[A-Z]{2}$/.test(code) || !household.length) return "";
  try {
    const priors = await sb.from("zad_regional_priors").select("kind,key,data").eq("country", code).gt("weight", 0);
    if (priors.error || !priors.data?.length) return "";
    const [obs, spends] = await Promise.all([
      sb.from("zad_inventory_observations").select("id", { count: "exact", head: true }).in("user_id", household),
      sb.from("zad_transactions").select("id", { count: "exact", head: true }).in("user_id", household).eq("is_expense", true),
    ]);
    if (obs.error || spends.error || obs.count === null || spends.count === null) return "";
    return regionalPriorsBlock(priors.data as PriorRow[], obs.count + spends.count);
  } catch (e) {
    console.warn("regional priors skipped:", e);
    return "";
  }
}

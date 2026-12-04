// ٧٫٤ (ZAD_E50_GLUCOSE.md): الحالة اللي الفرد قالها بنفسه ⇒ تفضيل في ترتيب اقتراحات الأكل. الملف الوحيد على السيرفر
// المسموح له يقرا zad_health_context (glucose_privacy_test.ts).
//   - مفتاح مدفوع بس، ولصاحب التوكن نفسه بس (مش العقل ولا تليجرام ولا حد تاني في البيت).
//   - الموديل بياخد تفضيل أكل مختصر: ولا اسم، ولا اسم حالة، ولا تاريخ، ولا نص كتبه العميل (الحساسية من قايمة ثابتة).
//   - ترتيب مش منع: مفيش وصفة بتتشال. ولو المدفوع وقع، الاقتراحات بتيجي من غير التفضيل.
//   - مفيش استنتاج: رد الموديل بيعدّي على healthInferenceGuard من غير أي حالة «معلنة» له.
import { guardHealthInference } from "../_shared/or/healthInferenceGuard.ts";

export interface HealthRow {
  condition: string;
  note?: string | null;
}

/** أكواد الشاشة (health_context_screen.dart). أي حاجة تانية في note بتتجاهل ومابتتبعتش. */
const ALLERGENS: Record<string, string> = {
  milk: "dairy", eggs: "eggs", peanuts: "peanuts", nuts: "tree nuts", wheat: "wheat or gluten",
  fish: "fish", shellfish: "shellfish", sesame: "sesame", soy: "soy",
};

const FOOTER = "These only change which ideas come first: never forbid or refuse a food, give no medical advice, " +
  "and never mention these preferences or any reason for them.";

/** "" = مفيش حاجة تتقال. */
export function healthInstruction(rows: readonly HealthRow[]): string {
  const has = (c: string) => rows.find((r) => r.condition === c);
  const lines: string[] = [];
  if (has("diabetes")) lines.push("Put first the ideas lower in added sugar and refined starch.");
  if (has("hypertension")) lines.push("Put first the ideas lower in salt.");
  const picked = String(has("allergy")?.note ?? "").split(",").map((c) => c.trim());
  const allergens = Object.keys(ALLERGENS).filter((c) => picked.includes(c)).map((c) => ALLERGENS[c]);
  if (allergens.length) {
    lines.push(`Put first ideas without ${allergens.join(", ")}. If an idea contains one of these, name that ingredient plainly.`);
  }
  if (has("pregnancy")) lines.push("Put first thoroughly cooked ideas with pasteurised dairy, not raw fish, raw eggs or raw meat.");
  return lines.length ? `${lines.join("\n")}\n${FOOTER}\n` : "";
}

// deno-lint-ignore no-explicit-any
type Db = any;

/** فشل القراية = من غير تفضيل، ومن غير ما الاقتراحات تقف. */
export async function loadHealthInstruction(db: Db, opts: { userId: unknown; paid: boolean; ownRequest: boolean }): Promise<string> {
  if (!opts.paid || !opts.ownRequest || typeof opts.userId !== "string" || !opts.userId) return "";
  try {
    const { data, error } = await db.from("zad_health_context").select("condition,note").eq("user_id", opts.userId);
    if (error) throw new Error(error.message);
    return healthInstruction((data ?? []) as HealthRow[]);
  } catch (e) {
    console.error("[CoreIntel] health context read failed:", (e as Error).message);
    return "";
  }
}

/** بصمة قصيرة لمفتاح الكاش: التفضيل مابيتكتبش في المفتاح، وتغييره بيجيب رد جديد. */
export async function healthCacheTag(instruction: string): Promise<string> {
  if (!instruction) return "";
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(instruction));
  return "h:" + [...new Uint8Array(hash)].slice(0, 8).map((b) => b.toString(16).padStart(2, "0")).join("") + ":";
}

/**
 * [run] بالتفضيل على المدفوع بس (paidOnly)؛ مارجعش رد ⇒ نفس الطلب من غير التفضيل على المسار العادي، فاللي بيطلع
 * بره المدفوع مافيهوش أي أثر للحالة.
 */
export async function withHealth<T>(instruction: string, run: (extra: string, paidOnly: boolean) => Promise<T | null>): Promise<T | null> {
  if (instruction) {
    const result = await run(instruction, true);
    if (result !== null) return result;
  }
  return await run("", false);
}

/** نص رد الموديل: أي جملة فيها استنتاج حالة صحية بتتشال. */
export function guardHealthText(instruction: string, text: unknown): string | null {
  if (typeof text !== "string" || !text) return null;
  return instruction ? guardHealthInference(text).text : text;
}

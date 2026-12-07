// بند ٤٨: «مناسب للسحور» = تصنيف بسيط للصنف/الأكلة بالاسم والمكونات (قرار المالك)، مش ساعات نوم.
// بيستبعد التقيل والحراق والمملّح وبتاع العطش: المقلي التقيل، الفسيخ والرنجة، المخلل، الشطة والفلفل الحار.
// الأفضل: بروتين خفيف، زبادي، جبنة، فول، بيض، شوفان، فاكهة (مفيش قايمة بيضا: اللي مالوش تصنيف مناسب إلا لو فيه كلمة استبعاد).
import { normalizeAr } from "../_shared/amazonNeeds.ts";

/** كلمات كاملة (بعد normalizeAr وشيل «ال»/«وال»/«بال»). كل بند مكتوب مُطبَّع (ة⇐ه، ى⇐ي، أ/إ/آ⇐ا). */
// «مقلي» لوحدها مابتستبعدش (بيض مقلي وأومليت مناسبين). المستبعد التقيل/المقلي العميق بس.
export const SUHOOR_EXCLUDE_FRIED = ["بانيه", "كرسبي", "طعميه", "فلافل", "زلابيه", "سمبوسك", "سمبوسه", "crispy", "breaded", "tempura", "falafel", "fries", "samosa", "samosas"];
export const SUHOOR_EXCLUDE_SALTED = ["فسيخ", "رنجه", "رنجا", "مملح", "مملحه", "fesikh", "feseekh", "fesiekh", "ringa", "herring", "salted"];
export const SUHOOR_EXCLUDE_PICKLED = ["مخلل", "مخللات", "طرشي", "pickle", "pickles", "pickled"];
export const SUHOOR_EXCLUDE_SPICY = ["شطه", "حار", "حاره", "حارقه", "حراق", "سبايسي", "فلفلحار", "chili", "chilli", "shatta", "spicy", "harissa", "هريسه"];
/** عبارات من أكتر من كلمة (بتتدوّر عليها في النص المُطبَّع كله). */
export const SUHOOR_EXCLUDE_PHRASES = ["بطاطس محمره", "بطاطس مقليه", "بطاطس مقلي", "مقلي عميق", "مقليه عميق", "تحمير عميق", "deep fried", "deep-fried", "french fries", "fried potato", "fried potatoes", "فلفل حار", "فلفل اسود حار", "صوص حار", "hot sauce", "deep fried", "deep-fried", "chili sauce", "cayenne"];

const EXCLUDE_WORDS: ReadonlySet<string> = new Set(
  [...SUHOOR_EXCLUDE_FRIED, ...SUHOOR_EXCLUDE_SALTED, ...SUHOOR_EXCLUDE_PICKLED, ...SUHOOR_EXCLUDE_SPICY].map((w) => normalizeAr(w)),
);
const EXCLUDE_PHRASES = SUHOOR_EXCLUDE_PHRASES.map((p) => normalizeAr(p));

export interface SuhoorItem {
  name?: unknown;
  /** مكونات الأكلة (اختياري). */
  ingredients?: unknown;
  /** تصنيف صريح لو موجود: true/false بيغلب الكلمات. null/undefined = من غير تصنيف. */
  suhoor_suitable?: boolean | null;
}

function textsOf(item: SuhoorItem | string): string[] {
  if (typeof item === "string") return [item];
  const out: string[] = [];
  if (typeof item.name === "string") out.push(item.name);
  if (Array.isArray(item.ingredients)) for (const i of item.ingredients) if (typeof i === "string") out.push(i);
  return out;
}

function stripArticle(token: string): string {
  return token.replace(/^(وال|بال|لل|ال)(?=.{2,})/, "");
}

/** هل الصنف/الأكلة مناسب للسحور؟ صافية. تصنيف صريح (boolean) بيغلب؛ غير كده مناسب إلا لو فيه كلمة استبعاد. */
export function isSuhoorSuitable(item: SuhoorItem | string): boolean {
  if (typeof item !== "string" && typeof item.suhoor_suitable === "boolean") return item.suhoor_suitable;
  for (const raw of textsOf(item)) {
    const text = normalizeAr(raw);
    if (!text) continue;
    if (EXCLUDE_PHRASES.some((p) => text.includes(p))) return false;
    const tokens = text.split(/[^\p{L}\p{N}]+/u).filter(Boolean);
    if (tokens.some((t) => EXCLUDE_WORDS.has(t) || EXCLUDE_WORDS.has(stripArticle(t)))) return false;
  }
  return true;
}

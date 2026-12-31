// نواقص المخزون → قايمة الشراء، في الحلم الليلي (nightly_dream_reflection).
//
// الكود القديم (٢٠٢٦-٠٩-٢٧) كان بيسأل قايمة الشراء بـ.eq(item_name).maybeSingle() من غير
// is_purchased=false:
// - صنف اتشرى مرة من القايمة قبل كده فضل صفّه القديم (is_purchased=true) موجود، فالحلم
//   كان يلاقيه ويفتكره لسه على القايمة — والصنف ما يرجعش تاني أبداً لما يخلص.
// - اسم ليه أكتر من صف كان بيخلّي maybeSingle يرجّع خطأ و data=null، فبيضيف تاني.
// - الحد كان ≤1 ثابت ومتجاهل low_stock_threshold اللي العميل حاطه للصنف.
// الدالة هنا نقية: بتاخد المخزون والبنود المفتوحة وترجّع اللي يتضاف.

import { productFamilyOf } from "../_shared/productKind.ts";

export interface PantryRow {
  item_name: string | null;
  quantity: number | string | null;
  low_stock_threshold?: number | string | null;
  category?: string | null;
  restock_mode?: string | null;
}

/** نفس تطبيع الأسماء اللي بيتقارن بيه: مسافات، حروف صغيرة، ألف/تاء مربوطة/ياء. */
export function normalizeItemName(s: string): string {
  return s.trim().toLowerCase()
    .replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي")
    .replace(/\s+/g, " ");
}

// المنتج = نوع + صنف + ماركة (`_shared/productKind.ts`، نفس قاعدة التطبيق). «مخزون واحد» = نفس الـlabel.
export { productFamilyOf };

/**
 * الأصناف اللي وصلت حدها (low_stock_threshold لو محطوط، وإلا ١) ومش على القايمة كبند
 * مفتوح. كل اسم مرة واحدة حتى لو متكرر في المخزون، وكل مخزون واحد (مية بأي ماركة، رز
 * بسمتي بماركتين) مرة واحدة لما مجموعه يوصل الحد: باسم الصف لو صف واحد، وإلا باسم السلعة
 * (زي PantryGroup.name في التطبيق). سطر مفتوح من نفس السلعة بأي ماركة = على القايمة خلاص.
 */
/**
 * [occasional] = أصناف البيت اللي على فترات (zad_occasional_items، ZAD_PLAN ٣.١٠): الرنجة اللي
 * بتتشرى كل شهرين مش «ناقصة» لما تخلص، فمابتنزلش القايمة.
 */
export function lowStockToAdd(
  pantry: PantryRow[] | null | undefined,
  openShoppingNames: Array<string | null>,
  occasional: Iterable<string> = [],
  /**
   * «خلص فعلاً؟» (`_shared/restockCycle.ts`، بلاغ المالك ٦/١١): لو موجود بيحل محل «الكمية ≤ الحد». صنف لسه متشري
   * مابيتعرضش ناقص، وسلعة بأكتر من ماركة مش ناقصة لو ماركة منهم لسه متشرية.
   */
  isDue?: (row: PantryRow) => boolean,
  /** هل البيت بيعيد شرا الصنف؟ في نفس عائلة المنتج بيتجمع بـOR، بينما `due` بيفضل AND. */
  rebuys?: (row: PantryRow) => boolean,
): string[] {
  const openNames = openShoppingNames.filter((n): n is string => !!n?.trim());
  const open = new Set(openNames.map(normalizeItemName));
  const openStocks = new Set(openNames.map(productFamilyOf).filter((f) => f !== null));
  const skip = new Set([...occasional].filter((n) => !!n?.trim()).map(normalizeItemName));
  const out: string[] = [];
  const families = new Map<string, { total: number; threshold: number; due: boolean; again: boolean; name: string; rows: number }>();
  const familyOrder: string[] = [];
  for (const row of pantry ?? []) {
    const name = row.item_name?.trim();
    if (!name) continue;
    if (skip.has(normalizeItemName(name))) continue;
    const qty = Number(row.quantity);
    if (!Number.isFinite(qty) || qty < 0) continue;
    const t = Number(row.low_stock_threshold);
    const threshold = Number.isFinite(t) && t > 0 ? t : 1;
    const due = isDue ? isDue(row) : qty <= threshold;
    const again = rebuys ? rebuys(row) : true;
    const family = productFamilyOf(name);
    if (family) {
      const f = families.get(family);
      if (f) {
        f.total += qty;
        f.threshold = Math.max(f.threshold, threshold);
        f.due = f.due && due;
        f.again = f.again || again;
        f.rows += 1;
      } else {
        families.set(family, { total: qty, threshold, due, again, name, rows: 1 });
        familyOrder.push(family);
      }
      continue;
    }
    if (!due || !again) continue;
    const key = normalizeItemName(name);
    if (open.has(key)) continue;
    open.add(key);
    out.push(name);
  }
  for (const family of familyOrder) {
    const f = families.get(family)!;
    if (!f.again) continue;
    if (isDue ? !f.due : f.total > f.threshold) continue;
    if (openStocks.has(family)) continue;
    const said = f.rows === 1 ? f.name : family;
    const key = normalizeItemName(said);
    if (open.has(key)) continue;
    open.add(key);
    out.push(said);
  }
  return out;
}

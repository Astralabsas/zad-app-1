// شطب «اتشرى» بيزوّد المخزن، بنفس قاعدة التطبيق (shopping_controller._stockUp): صنف المخزن عنده منه صف بس
// (نفس الاسم الأول، وإلا نفس العيلة، والأكتر كمية)، وبكمية السطر. سطر لحاجة عمرها ما كانت في المخزن بيفضل
// سطر قايمة بس.
import { samePantryItem } from "./pantryMatch.ts";
import { productFamilyOf } from "../_shared/productKind.ts";

export interface StockRow {
  id: string;
  user_id?: string | null;
  item_name: string;
  quantity: number | null;
}

export function rowToRestock<T extends StockRow>(rows: T[], itemName: string): T | null {
  const same = rows.filter((r) => samePantryItem(r.item_name, itemName));
  const family = productFamilyOf(itemName);
  const pool = same.length > 0 ? same : family ? rows.filter((r) => productFamilyOf(r.item_name) === family) : [];
  return pool.reduce<T | null>((best, r) => !best || Number(r.quantity ?? 0) > Number(best.quantity ?? 0) ? r : best, null);
}

export function tickQuantity(lineQuantity: unknown): number {
  const q = Math.round(Number(lineQuantity));
  return Number.isFinite(q) && q >= 1 ? q : 1;
}

/** مفتاح في ctx.counts: الصنف ده الشطب زوّده خلاص في اللفة دي، فـadd_inventory_item مايزودوش تاني. */
export const tickStockedKey = (rowId: string) => `tick_stocked:${rowId}`;

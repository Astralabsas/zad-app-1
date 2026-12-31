// صنف خلص من الشات («خلّصنا الرز»، زرار «خلص» في تليجرام) = على قايمة الشرا في ساعتها، مش مستني الحلم
// بالليل. نفس قاعدة الحلم (lowStockToAdd): السلعة بكل ماركاتها، مرة واحدة، ومش اللي على فترات. «قرب يخلص»
// بيفضل للحلم (restockJudge). فشل أي قراية = مفيش إضافة، والخصم اللي حصل بيفضل.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import type { AuditScope } from "./audit.ts";
import type { ToolDeps } from "./execDeps.ts";
import { lowStockToAdd, normalizeItemName, productFamilyOf, type PantryRow } from "./lowStock.ts";

/** بيرجّع اسم السطر اللي اتضاف، أو null. */
export async function listWhatRanOut(
  sb: SupabaseClient, userId: string, scope: AuditScope, tool: string, input: unknown, itemName: string,
  add: ToolDeps["addLinesThroughDoor"],
): Promise<string | null> {
  try {
    const family = await householdFamilyId(sb, userId);
    const [pantry, open, occasional] = await Promise.all([
      sb.from("zad_inventory").select("item_name,quantity,low_stock_threshold").or(householdFilter(userId, family)).limit(500),
      sb.from("zad_shopping_list").select("item_name").or(householdFilter(userId, family)).eq("is_purchased", false).limit(200),
      sb.rpc("zad_occasional_items", { p_user: userId }),
    ]);
    if (pantry.error || open.error) return null;
    const stock = productFamilyOf(itemName);
    const rows = ((pantry.data ?? []) as PantryRow[]).filter((r) =>
      stock
        ? productFamilyOf(r.item_name ?? "") === stock
        : normalizeItemName(r.item_name ?? "") === normalizeItemName(itemName)
    );
    if (rows.length === 0 || rows.some((r) => Number(r.quantity) > 0)) return null;
    const [line] = lowStockToAdd(
      rows,
      ((open.data ?? []) as Array<{ item_name: string | null }>).map((r) => r.item_name),
      Array.isArray(occasional.data) ? (occasional.data as string[]) : [],
    );
    if (!line) return null;
    const put = await add(sb, userId, scope, tool, input, [{ item_name: line, quantity: 1, automatic: true }]);
    return put.added.length > 0 ? line : null;
  } catch (e) {
    console.warn("[ran_out] not listed:", (e as Error)?.message);
    return null;
  }
}

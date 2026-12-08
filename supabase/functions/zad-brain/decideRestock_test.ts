// ٧٫١٢ (E33-12): قرار بالرقم من المخزون والأسعار والصحة.
import { assert, assertEquals, assertRejects, assertStringIncludes } from "jsr:@std/assert@1";
import { CHAT_TOOLS } from "./index.ts";
import {
  allergensIn,
  bestOffer,
  daysToWeekend,
  type DecisionDeal,
  describeDecision,
  healthFlag,
  runningOut,
  shoppingAllergyFlags,
} from "./decideRestock.ts";
import { ENGINE_TOOLS } from "./engineGuard.ts";
import { intentToolHints } from "./specialists.ts";
import { CHILD_BLOCKED_TOOLS } from "./validators.ts";

const NOW = Date.parse("2026-12-01T12:00:00Z");
const deal = (item: string, price: number, before: number | null = null, url = "https://example.com/f"): DecisionDeal =>
  ({ store: "كارفور", item_name: item, price, price_before: before, currency: "EGP", source_kind: "page", source_url: url, found_at: "2026-11-30T08:00:00Z" });

Deno.test("the weekend starts Friday in Egypt and Saturday in Turkey", () => {
  // 2026-12-01 is a Tuesday.
  assertEquals(daysToWeekend("2026-12-01", "EG"), 3);
  assertEquals(daysToWeekend("2026-12-01", "TR"), 4);
  assertEquals(daysToWeekend("2026-12-04", "EG"), 7);
});

Deno.test("only what is forecast to run out is named; no rate is not a forecast", () => {
  const out = runningOut([
    { item_name: "رز", quantity: 1, prior_daily: 0.5, readings: [] },
    { item_name: "سكر", quantity: 20, prior_daily: 0.5, readings: [] },
    { item_name: "خضار", quantity: 0, prior_daily: null, readings: [] },
    { item_name: "شاي", quantity: 3, prior_daily: null, readings: [] },
  ], 3, NOW);
  assertEquals(out.map((r) => r.name), ["خضار", "رز"]);
});

Deno.test("a saving is stated only against a sourced, dated price", () => {
  const sourced = bestOffer("رز", [deal("رز 5 كيلو", 150, 180)], [], []);
  assertEquals(sourced?.saving, 30);
  assertStringIncludes(sourced?.basis ?? "", "اتشاف 2026-11-30");
  assertEquals(bestOffer("رز", [deal("رز 5 كيلو", 150, 180, "")], [], [])?.saving, null);
  assertEquals(bestOffer("رز", [deal("رز 5 كيلو", 150)], [], [])?.saving, null);
  const mine = bestOffer("رز", [deal("رز 5 كيلو", 150)], [
    { currency: "EGP", created_at: "2026-11-01T00:00:00Z", lines: [{ name: "رز 5 كيلو", price: 170, quantity: 1 }] },
  ], []);
  assertEquals(mine?.saving, 20);
  const text = describeDecision([{ name: "رز", daysLeft: 2 }], 3, new Map([["رز", bestOffer("رز", [deal("رز 5 كيلو", 150)], [], [])!]]), []);
  assertStringIncludes(text, "متقولش توفير");
  assert(!text.includes("يوفر"));
});

Deno.test("health is a weight with a visible reason, never a block, and names nobody", () => {
  const avoid = allergensIn(["سارة عندها حساسية من السمسم", "بيحب اللبن"]);
  assertEquals(avoid, ["سمسم"]);
  assertEquals(healthFlag("حلاوة طحينية", avoid), "سمسم");
  const only = bestOffer("حلاوة", [deal("حلاوة طحينية", 40, 60)], [], avoid);
  assert(only, "still offered");
  assertEquals(only.value, 20 * 0.9 * 0.5);
  const text = describeDecision([{ name: "حلاوة", daysLeft: 1 }], 3, new Map([["حلاوة", only]]), avoid);
  assertStringIncludes(text, "مش ممنوع");
  assert(!text.includes("سارة"));
});

// قاعدة وهمية: صفوف لكل جدول، وبتسجّل فلتر البيت.
function fakeSb(tables: Record<string, unknown[]>, failing: string[] = []) {
  const filters: string[] = [];
  const from = (table: string) => {
    const result = failing.includes(table) ? { data: null, error: { message: "down" } } : { data: tables[table] ?? [], error: null };
    const q = {
      select: () => q,
      eq: () => q,
      is: () => q,
      limit: () => q,
      or: (f: string) => {
        if (table === "zad_shopping_list") filters.push(f);
        return q;
      },
      maybeSingle: () => Promise.resolve({ data: result.data?.[0] ?? null, error: result.error }),
      then: (ok: (r: unknown) => unknown, bad?: (e: unknown) => unknown) => Promise.resolve(result).then(ok, bad),
    };
    return q;
  };
  // deno-lint-ignore no-explicit-any
  return { sb: { from } as any, filters };
}

const openLines = [{ item_name: "طحينة " }, { item_name: "رز" }, { item_name: "طحينة" }];

Deno.test("open household lines that match a recorded allergy are flagged, once each", async () => {
  const { sb, filters } = fakeSb({
    zad_memory: [{ note: "عنده حساسية من السمسم", valid_until: null }],
    family_members: [{ family_id: "f1" }],
    zad_shopping_list: openLines,
  });
  assertEquals(await shoppingAllergyFlags(sb, "u1", NOW), [{ item_name: "طحينة", allergen: "سمسم" }]);
  assertEquals(filters, ["user_id.eq.u1,family_id.eq.f1"]);
});

Deno.test("no allergy note flags nothing; a failed read is an error, not an all-clear", async () => {
  assertEquals(await shoppingAllergyFlags(fakeSb({ zad_shopping_list: openLines }).sb, "u1", NOW), []);
  const note = [{ note: "حساسية سمسم", valid_until: null }];
  for (const table of ["zad_memory", "zad_member_facts", "zad_shopping_list"]) {
    const { sb } = fakeSb({ zad_memory: note, zad_shopping_list: openLines }, [table]);
    await assertRejects(() => shoppingAllergyFlags(sb, "u1", NOW), Error, "down");
  }
});

Deno.test("the tool is wired: hinted, guarded for numbers, closed to a child", () => {
  assert(CHAT_TOOLS.some((t) => t.name === "decide_restock"));
  assert(intentToolHints("ايه هيخلص قبل الويك اند؟").includes("decide_restock"));
  assert(!intentToolHints("صباح الخير").includes("decide_restock"));
  assert(ENGINE_TOOLS.has("decide_restock"));
  assert(CHILD_BLOCKED_TOOLS.includes("decide_restock"));
});

Deno.test("allergen matcher: colour words and Gulf flour are not eggs or sesame", () => {
  const all = ["بيض", "سمسم", "قمح وجلوتين"];
  const got = (name: string) => healthFlag(name, all);
  for (const name of ["سكر أبيض", "جبنة بيضا", "جبنة بيضة", "فلفل أبيض", "eggplant"]) {
    if (got(name) !== null) throw new Error(`${name} flagged ${got(name)}`);
  }
  const want: Array<[string, string]> = [["بيض", "بيض"], ["طبق البيض", "بيض"], ["بيضة", "بيض"], ["eggs", "بيض"],
    ["طحينة", "سمسم"], ["حلاوة طحينية", "سمسم"], ["طحين", "قمح وجلوتين"], ["طحين أبيض", "قمح وجلوتين"]];
  for (const [name, flag] of want) {
    if (got(name) !== flag) throw new Error(`${name} => ${got(name)}, want ${flag}`);
  }
});

import { assertEquals } from "jsr:@std/assert@1";
import { HEALTH_CODE_LABEL, loadOwnShoppingAllergens } from "./shoppingHealthAllergy.ts";
import { healthFlag } from "./decideRestock.ts";

function fakeDb(rows: Array<{ note: string }>, seen: Array<[string, unknown]>, error: unknown = null) {
  const q = {
    select: () => q,
    eq: (k: string, v: unknown) => (seen.push([k, v]), q),
    then: (ok: (r: unknown) => unknown) => ok({ data: rows, error }),
  };
  return { from: () => q };
}

Deno.test("reads only the caller's allergy row, and only on their own token", async () => {
  const seen: Array<[string, unknown]> = [];
  const db = fakeDb([{ note: "sesame, eggs,junk" }], seen);
  assertEquals(await loadOwnShoppingAllergens(db, { userId: "u1", ownRequest: true }), ["سمسم", "بيض"]);
  assertEquals(seen, [["user_id", "u1"], ["condition", "allergy"]]);
  seen.length = 0;
  assertEquals(await loadOwnShoppingAllergens(db, { userId: "u1", ownRequest: false }), []);
  assertEquals(seen, []);
});

Deno.test("a failed read throws instead of saying there is no allergy", async () => {
  let threw = false;
  await loadOwnShoppingAllergens(fakeDb([], [], { message: "x" }), { userId: "u1", ownRequest: true }).catch(() => threw = true);
  assertEquals(threw, true);
});

Deno.test("every screen code has a matcher label that really matches a product", () => {
  const sample: Record<string, string> = {
    milk: "لبن", eggs: "بيض", peanuts: "فول سوداني", nuts: "لوز", wheat: "دقيق", fish: "تونة", shellfish: "جمبري",
    sesame: "سمسم", soy: "صويا",
  };
  for (const [code, label] of Object.entries(HEALTH_CODE_LABEL)) assertEquals(healthFlag(sample[code], [label]), label, code);
});

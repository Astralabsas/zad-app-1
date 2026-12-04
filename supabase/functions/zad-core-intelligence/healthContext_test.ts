// ٧٫٤: تفضيل مختصر من اللي الفرد قاله، للمدفوع ولصاحبه بس، من غير منع ولا استنتاج.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { guardHealthText, healthCacheTag, healthInstruction, loadHealthInstruction, withHealth } from "./healthContext.ts";

function db(rows: unknown[], reads: string[] = []) {
  return {
    from: (table: string) => ({
      select: () => ({
        eq: (_: string, id: string) => {
          reads.push(`${table}:${id}`);
          return Promise.resolve({ data: rows, error: null });
        },
      }),
    }),
  };
}

Deno.test("the instruction is minimal: no condition names, no names, no free text from the member", () => {
  const text = healthInstruction([
    { condition: "diabetes", note: "محمد عنده سكر من ٢٠١٠" },
    { condition: "hypertension" },
    { condition: "allergy", note: "peanuts,milk,Ahmed takes insulin" },
    { condition: "pregnancy" },
  ]);
  assert(!/diabet|hypertens|blood pressure|pregnan|allerg|insulin|Ahmed|محمد|2010|٢٠١٠/i.test(text), text);
  assert(text.includes("without dairy, peanuts."), text);
});

Deno.test("nothing declared, or an allergy with no known ingredient, says nothing", () => {
  assertEquals(healthInstruction([]), "");
  assertEquals(healthInstruction([{ condition: "allergy", note: "something" }]), "");
});

Deno.test("it only reorders: it never forbids and never mentions a reason", () => {
  const text = healthInstruction([{ condition: "diabetes" }]);
  assert(text.includes("never forbid or refuse a food"));
  assert(text.includes("never mention these preferences"));
});

Deno.test("read only for the paid tier and only for the caller's own account", async () => {
  const reads: string[] = [];
  const rows = [{ condition: "diabetes" }];
  assertEquals(await loadHealthInstruction(db(rows, reads), { userId: "u1", paid: false, ownRequest: true }), "");
  assertEquals(await loadHealthInstruction(db(rows, reads), { userId: "u1", paid: true, ownRequest: false }), "");
  assertEquals(reads, []);
  assert(await loadHealthInstruction(db(rows, reads), { userId: "u1", paid: true, ownRequest: true }) !== "");
  assertEquals(reads, ["zad_health_context:u1"]);
});

Deno.test("a failed read never blocks the suggestions", async () => {
  const broken = { from: () => ({ select: () => ({ eq: () => Promise.reject(new Error("down")) }) }) };
  assertEquals(await loadHealthInstruction(broken, { userId: "u1", paid: true, ownRequest: true }), "");
});

Deno.test("paid fails: the retry carries nothing about health", async () => {
  const calls: [string, boolean][] = [];
  const got = await withHealth("prefer X", (extra, paidOnly) => {
    calls.push([extra, paidOnly]);
    return Promise.resolve(paidOnly ? null : "ok");
  });
  assertEquals(got, "ok");
  assertEquals(calls, [["prefer X", true], ["", false]]);
});

Deno.test("an inferred condition in the reply is removed", () => {
  const out = guardHealthText("x", "دي أكلة خفيفة. شكلك عندك مرض السكر.");
  assertEquals(out, "دي أكلة خفيفة.");
});

Deno.test("the cache key changes with the preference and does not spell it", async () => {
  assertEquals(await healthCacheTag(""), "");
  const a = await healthCacheTag(healthInstruction([{ condition: "diabetes" }]));
  const b = await healthCacheTag(healthInstruction([{ condition: "hypertension" }]));
  assert(a !== b && a.length < 25 && !a.includes("sugar"));
});

Deno.test("the chef and the shopping suggestions use it, without logging it", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  for (const action of ["meal_suggestions", "grocery_suggestions"]) {
    const body = src.slice(src.indexOf(`case "${action}": {`)).split("\n      case \"")[0];
    assert(body.includes("loadHealthInstruction"), action);
    assert(body.includes("healthCacheTag"), action);
    assert(body.includes("paidOnly"), action);
    // agent_logs gets the prompt without the preference.
    assert(/logged\(user_id, action, "callJsonModel", \{ args: \[systemPrompt, userPrompt/.test(body), action);
  }
  // A health call never leaves the paid keys.
  assert(src.includes("const health = paidOnly || mentionsGlucose(userPrompt);"));
});

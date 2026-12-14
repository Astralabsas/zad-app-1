import { assert, assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { bundleProposal, confirmBundle, oneCardEnabled, shouldBundle } from "./oneCard.ts";

// What the model returns for «اشترينا لحمة بـ٨٥٠ ومحتاجين لبن وميعاد أحمد الأحد ٦».
const calls = [
  { tool: "log_transaction", input: { txn_kind: "expense", amount: 850, title: "لحمة" } },
  { tool: "add_shopping_item", input: { item_name: "لبن", quantity: 1 } },
  { tool: "add_appointment", input: { title: "ميعاد", for_person: "أحمد", starts_at: "2026-12-20T18:00:00+02:00" } },
];

Deno.test("flag is off by default", () => {
  assert(!oneCardEnabled(() => undefined));
  assert(oneCardEnabled(() => "1"));
  assert(!shouldBundle(false, calls.map((c) => c.tool)));
});

Deno.test("one write is not a bundle; three are", () => {
  assert(!shouldBundle(true, ["add_shopping_item", "find_appointments"]));
  assert(shouldBundle(true, calls.map((c) => c.tool)));
});

Deno.test("the acceptance sentence becomes 3 lines in one proposal, one tap runs them in order", async () => {
  const card = bundleProposal(calls.map((c) => ({ ...c, summary: c.tool })));
  assertEquals(card.tool, "bundle");
  assertEquals(card.input.items.length, 3);
  const ran: string[] = [];
  const out = await confirmBundle(card.input.items, async (t) => { ran.push(t); return "تم"; });
  assertEquals(ran, calls.map((c) => c.tool));
  assert(out.ok);
});

Deno.test("a removed line is simply not sent", async () => {
  const kept = calls.filter((c) => c.tool !== "add_shopping_item").map((c) => ({ ...c, summary: "" }));
  const ran: string[] = [];
  await confirmBundle(kept, async (t) => { ran.push(t); return "تم"; });
  assertEquals(ran, ["log_transaction", "add_appointment"]);
});

Deno.test("partial failure: the rest stay committed and the failed line is named", async () => {
  const ran: string[] = [];
  const out = await confirmBundle(calls, async (t) => {
    ran.push(t);
    if (t === "add_shopping_item") throw new Error("boom");
    if (t === "add_appointment") return "مرفوض: تعارض";
    return "تم";
  });
  assertEquals(ran.length, 3);
  assert(!out.ok);
  assertEquals(out.results.map((r) => r.ok), [true, false, false]);
  assert(out.summary.includes("من 3"));
  assert(out.summary.includes("boom") && out.summary.includes("تعارض"));
});

Deno.test("a tool outside the bundle set is refused", async () => {
  const out = await confirmBundle([{ tool: "delete_transaction", input: {} }], async () => "تم");
  assert(!out.ok);
});

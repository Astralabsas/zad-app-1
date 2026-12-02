import { assertEquals } from "jsr:@std/assert@1";
import { planBasket } from "../_shared/or/basketMilp.ts";
import type { WhereToBuy } from "../zad-brain/whereToBuy.ts";
import { basketInputFrom, basketView, brainLab } from "./brainLab.ts";

const found = (m: Record<string, Partial<WhereToBuy>>) =>
  new Map(Object.entries(m).map(([k, v]) => [k, { item: k, typical: null, stores: [], deals: [], ...v } as WhereToBuy]));

Deno.test("basket: cheapest store per item, a store deal beats the crowd price", async () => {
  const input = basketInputFrom(
    [{ name: "رز", qty: 2 }, { name: "زيت", qty: 1 }],
    found({
      "رز": { stores: [{ store: "كارفور", days: 1, price: 30 }, { store: "أولاد رجب", days: 2, price: 28 }], deals: [{ store: "كارفور", item: "رز", price: 25, before: 30, until: null }] },
      "زيت": { stores: [{ store: "كارفور", days: 1, price: 60 }, { store: "أولاد رجب", days: 1, price: 70 }] },
    }),
  );
  const view = basketView(await planBasket(input));
  assertEquals(view.total, 25 * 2 + 60);
  assertEquals(view.stores_used, ["كارفور"]);
  assertEquals(view.lines.map((l) => [l.item, l.store, l.unit_price]), [["رز", "كارفور", 25], ["زيت", "كارفور", 60]]);
});

Deno.test("basket: an item with no trusted price is unavailable, never a made-up price", async () => {
  const input = basketInputFrom(
    [{ name: "رز", qty: 1 }, { name: "زعفران", qty: 1 }],
    found({
      "رز": { stores: [{ store: "كارفور", days: 1, price: 30 }, { store: "أولاد رجب", days: 1, price: 28 }] },
      // أقل من أرضية الـ٣ بيوت: whereToBuy رجّع السعر null.
      "زعفران": { stores: [{ store: "كارفور", days: 3, price: null }] },
    }),
  );
  const view = basketView(await planBasket(input));
  assertEquals(view.unavailable, ["زعفران"]);
  assertEquals(view.total, 28);
});

Deno.test("basket: nothing priced at all gives an empty basket", async () => {
  const view = basketView(await planBasket(basketInputFrom([{ name: "رز", qty: 1 }], found({ "رز": {} }))));
  assertEquals(view.lines.length, 0);
  assertEquals(view.unavailable, ["رز"]);
});

// عميل Supabase مقلّد: rpc بيرد، والجداول بترد فاضي.
// deno-lint-ignore no-explicit-any
const fakeSb = (minor: boolean | null, rows: Record<string, unknown[]> = {}): any => ({
  rpc: (fn: string) => Promise.resolve(fn === "zad_is_minor_user" ? (minor === null ? { data: null, error: { message: "x" } } : { data: minor, error: null }) : { data: {}, error: null }),
  from: (t: string) => {
    const chain = {
      select: () => chain, eq: () => chain, gte: () => chain, or: () => chain, limit: () => chain,
      maybeSingle: () => Promise.resolve({ data: null, error: null }),
      in: () => chain, not: () => chain, gt: () => chain, order: () => chain,
      then: (ok: (v: unknown) => unknown) => ok({ data: rows[t] ?? [], error: null }),
    };
    return chain;
  },
});

Deno.test("brainLab: a minor, an unknown age and a bad kind get nothing", async () => {
  assertEquals((await brainLab(fakeSb(true), "u1", { kind: "resilience" })).body.reason, "not_allowed");
  assertEquals((await brainLab(fakeSb(null), "u1", { kind: "basket" })).status, 403);
  assertEquals((await brainLab(fakeSb(false), "u1", { kind: "x" })).status, 400);
  assertEquals((await brainLab(fakeSb(false), "u1", null)).status, 400);
});

Deno.test("brainLab: resilience with no history says so, basket with no list says so", async () => {
  assertEquals((await brainLab(fakeSb(false), "u1", { kind: "resilience", one_time_cost: 1000 })).body.empty, "no_history");
  assertEquals((await brainLab(fakeSb(false), "u1", { kind: "basket" })).body.empty, "no_list");
});

Deno.test("brainLab: resilience projects the months from the real history", async () => {
  const day = 86_400_000;
  const txns = [
    { amount: 10_000, is_expense: false, txn_kind: "income", created_at: new Date(Date.now() - 40 * day).toISOString() },
    { amount: 6_000, is_expense: true, txn_kind: "expense", created_at: new Date(Date.now() - 20 * day).toISOString() },
  ];
  const sb = fakeSb(false, { zad_transactions: txns });
  const orig = sb.rpc;
  sb.rpc = (fn: string, a: unknown) => fn === "zad_budget_state" ? Promise.resolve({ data: { balance: 5000, available: 2000, days_left: 10 }, error: null }) : orig(fn, a);
  const out = await brainLab(sb, "u1", { kind: "resilience", one_time_cost: 30_000, months: 6 });
  assertEquals(out.body.ok, true);
  assertEquals(out.body.opening_balance, 5000);
  assertEquals((out.body.months as unknown[]).length, 6);
  assertEquals(out.body.verdict, "not_affordable");
  assertEquals((out.body.this_month as { verdict: string }).verdict, "over");
});

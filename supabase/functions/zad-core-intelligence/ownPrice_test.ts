import { assertEquals } from "jsr:@std/assert@1";
import { ownEstimate } from "./ownPrice.ts";

const db = (tables: Record<string, unknown[]>) => ({
  from: (table: string) => {
    // deno-lint-ignore no-explicit-any
    const q: any = new Proxy({}, {
      get: (_, key) =>
        key === "then"
          ? (done: (v: unknown) => unknown) => done({ data: tables[table] ?? [], error: null })
          : key === "maybeSingle"
          ? () => Promise.resolve({ data: (tables[table] ?? [])[0] ?? null, error: null })
          : () => q,
    });
    return q;
  },
  // deno-lint-ignore no-explicit-any
}) as any;

const HOME = db({
  zad_users: [{ currency: "EGP" }],
  zad_purchases: [{ user_id: "u", created_at: new Date().toISOString(), transaction_id: "t", lines: [{ name: "رز", price: 320, quantity: 2 }] }],
  zad_transactions: [{ id: "t", currency: "EGP" }],
});

Deno.test("the price paid answers before the web, in the app's fields", async () => {
  const got = await ownEstimate(HOME, "u", "رز", "");
  assertEquals([got?.avg_price, got?.status, got?.currency], [160, "ok", "EGP"]);
});

Deno.test("another item or another currency goes to the web", async () => {
  assertEquals(await ownEstimate(HOME, "u", "زيت", "EGP"), null);
  assertEquals(await ownEstimate(HOME, "u", "رز", "SAR"), null);
});

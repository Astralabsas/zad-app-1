// P3.13: check_price_online end to end (execStoresPlans): فاتورة إجمالي بنك بس (من غير بنود) ⇐ ownPriceAnswer = null ⇐ webPrice بيتنده
// ببلد العميل وعملته، وبيرد بمصدره. ولو فيه بنود مسجّلة، سعره هو اللي بيترد ومفيش بحث نت. مفيش شبكة.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { execStoresPlans } from "./execStoresPlans.ts";

const OK = {
  status: "ok",
  low_price: 30,
  high_price: 34,
  currency: "EGP",
  sources: [{ title: "جهينة", url: "https://example.com/milk" }],
};

function fakeSb(purchases: unknown[], writes: Array<Record<string, unknown>>) {
  return {
    from(t: string) {
      const q: Record<string, unknown> = {};
      for (const m of ["select", "eq", "gte", "order", "limit", "in"]) {
        q[m] = () => q;
      }
      q.maybeSingle = () =>
        Promise.resolve({
          data: t === "zad_users" ? { country: "EG", currency: "EGP" } : null,
          error: null,
        });
      q.upsert = (r: Record<string, unknown>) => {
        writes.push(r);
        return Promise.resolve({ error: null });
      };
      q.then = (res: (v: unknown) => unknown) =>
        Promise.resolve({
          data: t === "zad_purchases" ? purchases : [],
          error: null,
        }).then(res);
      return q;
    },
  } as unknown as SupabaseClient;
}

async function run(purchases: unknown[], estimate: unknown) {
  const writes: Array<Record<string, unknown>> = [];
  const searches: unknown[] = [];
  const deps = {
    callCoreIntel: (_a: string, payload: unknown) => {
      searches.push(payload);
      return Promise.resolve(estimate);
    },
  } as never;
  // deno-lint-ignore no-explicit-any
  const out = await execStoresPlans(
    "check_price_online",
    fakeSb(purchases, writes),
    "u1",
    { item_name: "لبن جهينة" },
    {},
    {} as any,
    {} as any,
    deps,
  );
  return { out: String(out), searches, writes };
}

Deno.test("bank-total-only receipt (no lines): falls through to webPrice, answers with a source, and keeps it", async () => {
  const r = await run([{
    lines: [],
    created_at: new Date().toISOString(),
    transaction_id: "t1",
  }], OK);
  assertEquals(r.searches.length, 1);
  assertStringIncludes(r.out, "example.com/milk");
  assertEquals(r.writes.length, 1);
});

Deno.test("bank-total-only receipt and the search finds nothing: no number is invented", async () => {
  const r = await run([{
    lines: [],
    created_at: new Date().toISOString(),
    transaction_id: "t1",
  }], null);
  assertEquals(r.searches.length, 1);
  assertStringIncludes(r.out, "مالقيتش سعر موثوق");
  assertEquals(r.writes.length, 0);
});

Deno.test("receipt with a priced line for the item: own price wins and no web search is made", async () => {
  const lines = [{ name: "لبن جهينة", quantity: 2, price: 60, unit: "علبة" }];
  const r = await run([{
    lines,
    created_at: new Date().toISOString(),
    transaction_id: "t1",
  }], OK);
  assertEquals(r.searches.length, 0);
  assertStringIncludes(r.out, "من فواتير العميل نفسه");
});

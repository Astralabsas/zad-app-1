import { assert, assertEquals } from "jsr:@std/assert@1";
import { actorInput, aggregate, SEEDS } from "./trending.ts";

// index.ts calls Deno.serve at import; the refresh logic is exercised through a dynamic import with serve stubbed.
async function loadRefresh() {
  const orig = Deno.serve;
  // deno-lint-ignore no-explicit-any
  (Deno as any).serve = () => ({}) as never;
  try {
    return (await import("./index.ts")).refresh;
  } finally {
    // deno-lint-ignore no-explicit-any
    (Deno as any).serve = orig;
  }
}

Deno.test("aggregate: counts hashtags, drops seeds, health and junk, tags category", () => {
  const items = [
    { hashtags: [{ name: "عروض_مصر" }, { name: "فساتين" }, { name: "ملابس" }], playCount: 1000 },
    { hashtags: ["ملابس", "#Phone", "انسولين", "bad tag"], likesCount: 10 },
    null, 5, { hashtags: "x" },
  ];
  const rows = aggregate(items, "tiktok", "EG", new Date("2026-12-07T00:00:00Z"));
  const handles = rows.map((r) => r.handle);
  assertEquals(handles[0], "ملابس");
  assert(!handles.includes("عروض_مصر") && !handles.includes("انسولين") && !handles.includes("bad tag"));
  assertEquals(rows[0].category, "fashion_home");
  assertEquals(rows.find((r) => r.handle === "phone")?.category, "electronics");
  assert(rows.every((r) => r.url.startsWith("https://www.tiktok.com/tag/") && !JSON.stringify(r).includes("authorMeta")));
});

Deno.test("aggregate: empty input gives no rows, never throws", () => {
  assertEquals(aggregate([], "instagram", "SA"), []);
  assertEquals(aggregate([{}], "instagram", "SA"), []);
});

Deno.test("actor input is public seeds only with small limits", () => {
  const i = actorInput("tiktok", "SA");
  assertEquals(i.hashtags, SEEDS.SA);
  assert(Number(i.resultsPerPage) <= 30);
});

Deno.test("refresh: no-op when disabled, or without tokens, and never calls the network", async () => {
  const refresh = await loadRefresh();
  const boom = (() => { throw new Error("network"); }) as unknown as typeof fetch;
  const off = await refresh(() => undefined, null, { fetchFn: boom });
  assertEquals(off.skipped, "scrape_disabled");
  const noKeys = await refresh((n) => (n === "ZAD_TRENDING_SCRAPE" ? "1" : undefined), null, { fetchFn: boom });
  assertEquals(noKeys, { ok: true, skipped: "no_apify_keys", written: 0, errors: [] });
});

Deno.test("refresh: key exhausted stops the run without writing; empty datasets write nothing", async () => {
  const refresh = await loadRefresh();
  const env = (n: string) => (n === "ZAD_TRENDING_SCRAPE" ? "1" : n === "APIFY_API_TOKEN_1" ? "tok-1234567890" : undefined);
  let calls = 0;
  const f402 = (() => { calls++; return Promise.resolve(new Response("{}", { status: 402 })); }) as unknown as typeof fetch;
  const r = await refresh(env, null, { fetchFn: f402 });
  assertEquals(r.skipped, "key_402");
  assertEquals(calls, 1);
  const empty = (() => Promise.resolve(new Response("[]", { status: 200 }))) as unknown as typeof fetch;
  const r2 = await refresh(env, null, { fetchFn: empty });
  assertEquals(r2, { ok: true, written: 0, errors: [] });
});
